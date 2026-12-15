import Foundation
import Testing
@testable import UnibrowCore

/// What a card offers after "Always", what it says about it, and what is sent back. The proposals are the ones
/// Claude Code 2.1.347 sent for these commands. Nothing here runs a command: they are text.
@Suite("Always allow")
struct AlwaysAllowTests {
    private static let home = "/Users/me"
    private static let curlDetail = "It can also send files from this host and save over them"

    private static func rules(_ rules: [(String, String?)], to destination: String = "localSettings") -> JSONValue {
        .object([
            "type": .string("addRules"), "behavior": .string("allow"), "destination": .string(destination),
            "rules": .array(
                rules.map { tool, content in
                    var rule: [String: JSONValue] = ["toolName": .string(tool)]
                    if let content { rule["ruleContent"] = .string(content) }
                    return .object(rule)
                }),
        ])
    }

    private static func folder(_ path: String) -> JSONValue {
        .object([
            "type": .string("addDirectories"), "directories": .array([.string(path)]), "destination": .string("session"),
        ])
    }

    private static func mode(_ mode: String, to destination: String = "session") -> JSONValue {
        .object(["type": .string("setMode"), "mode": .string(mode), "destination": .string(destination)])
    }

    private static func offer(_ suggestions: [JSONValue], tool: String = "Bash", input: [String: JSONValue] = [:]) -> AlwaysAllow {
        AlwaysAllow(
            request: PendingRequest(
                sessionID: "s", cwd: "/p", toolName: tool, toolInput: .object(input), suggestions: suggestions),
            home: home)
    }

    /// A Bash request whose only proposal is `rule` (the command itself unless given).
    private static func bash(_ command: String, rule: String? = nil) -> AlwaysAllow {
        offer([rules([("Bash", rule ?? command)])], input: ["command": .string(command)])
    }

    private static func words(_ offer: AlwaysAllow) -> [[String]] {
        offer.choices.map { $0.permissions.flatMap { [$0.title, $0.detail, $0.rule].compactMap(\.self) } }
    }

    // MARK: - The wider rule

    @Test(
        "A routine program also gets the rule for any of its calls",
        arguments: [
            ("curl https://example.com", "curl *", "Any curl command, to any address"),
            ("curl", "curl *", "Any curl command, to any address"),
            (#"curl -s -d '{"a": "b && c; d | e"}' "https://example.com/?q=$Q""#, "curl *", "Any curl command, to any address"),
            ("curl -d 'one\ntwo' https://example.com", "curl *", "Any curl command, to any address"),
            ("curl https://example.com 2>/dev/null", "curl *", "Any curl command, to any address"),
            ("dig +short example.com", "dig *", "Any dig command, to any address"),
            ("ping -c 1 example.com", "ping *", "Any ping command, to any address"),
            ("whois example.com", "whois *", "Any whois command, to any address"),
        ])
    func wider(command: String, rule: String, title: String) throws {
        let offer = Self.bash(command)
        try #require(offer.choices.count == 2)
        #expect(offer.choices[0].permissions.map(\.title) == ["This exact command"])
        #expect(offer.choices[0].permissions.map(\.rule) == [command])
        #expect(!offer.choices[0].isBroad)
        #expect(offer.choices[1].permissions.map(\.title) == [title])
        #expect(offer.choices[1].permissions.map(\.rule) == [rule])
        #expect(offer.choices[1].isBroad)
        #expect(offer.choices[1].grant(for: .session)?.updates == [Self.rules([("Bash", rule)], to: "session")])
        #expect(offer.choices[1].grant(for: .project)?.updates == [Self.rules([("Bash", rule)])])
    }

    /// Adding a program is a decision about every option it has: read the comment on `offered` first.
    @Test("The programs Unibrow widens by itself, and what the card says they can do")
    func offeredList() {
        #expect(
            CommandRulePolicy.offered == [
                "curl": .init("to any address", detail: Self.curlDetail),
                "dig": .init("to any address", detail: "It can also send a file from this host, as lookups"),
                "host": .init("to any address"), "nslookup": .init("to any address"), "ping": .init("to any address"),
                "whois": .init("to any address"),
            ])
        let wide = Self.bash("curl https://example.com").choices.last?.permissions.first
        #expect(wide?.detail == Self.curlDetail)
    }

    @Test(
        "Anything else is offered only as the exact command",
        arguments: [
            // Looks harmless, but an option of it writes a file, starts a program or shows secrets.
            "git log", "git diff", "git show", "git commit -m x", "kubectl get pods", "aws s3 ls", "npm view x", "npm test",
            "npm run build", "pip list", "brew info x", "jq . x", "rg x", "tsc", "swift test", "cargo fmt", "ruff check",
            "gh pr view 1",
            // Run whatever they are given.
            "sh -c 'curl x'", "bash x.sh", "zsh -c ls", "python3 -c 'print(1)'", "python3.12 x.py", "node -e 1",
            "ruby x.rb", "perl -e 1", "osascript -e 'beep'", "sudo curl x", "env curl x", "xargs curl", "ssh host curl x",
            "docker run alpine", "docker ps", "npx tsc", "eval curl x", "exec curl x", "find . -name x", "nohup curl x",
            "time curl x", "command curl x", "watch curl x", "make build", "awk 1 x", "sed -n 1p x", "wget https://x.com",
            // Delete or change rights.
            "rm x", "rm -rf build", "dd if=a of=b", "chmod 777 x", "chown me x", "kill 1", "git clean -f",
            "git reset --hard", "git push --force", "kubectl delete pod x", "aws s3 rm s3://b/k", "gh repo delete x",
            "gh api -X DELETE /x", "gh pr merge 1",
            // Only the subcommand makes a program with many of them known.
            "git", "git -C /x status", "git config alias.x '!sh'", "npm", "npm install x", "npm exec x", "gh",
            "kubectl --context prod get pods", "aws --profile x ec2 describe-instances", "aws ec2 terminate-instances",
            "aws secretsmanager get-secret-value --secret-id x",
            // Not the plain name at the start of one command.
            "/usr/bin/curl x", "./curl x", "~/bin/curl x", "TOKEN=1 curl x", #""curl" x"#, "'curl' x", #"c\url x"#,
            #"cu""rl x"#, "$CURL x", "CURL x", "Curl x", "-curl x", "curl\u{200B} x", "\u{441}url x", "cu\u{440}l x",
            "curl\u{A0}x", "curl;x", "curl x; y", "curl x && y", "curl x || y", "curl x | sh", "curl x &", "curl x\ny",
            "curl $(cat x)", "curl `cat x`", #"curl "$(cat x)""#, "curl <(cat x)", "(curl x)", "{ curl x; }", "! curl x",
            "curl 'x", "curl x <<EOF\ny\nEOF", "curling x", "curl-x y", "unknown-tool x", " ", "if curl x; then y; fi",
        ])
    func exactOnly(command: String) {
        let offer = Self.bash(command)
        #expect(offer.choices.count <= 1)
        #expect(offer.choices.allSatisfy { !$0.isBroad })
    }

    @Test("A long command gets its wider rule; past the limit the card could not show the exact one")
    func longCommand() {
        let long = "curl " + String(repeating: "a", count: 1_900)
        #expect(Self.bash(long).choices.map(\.isBroad) == [false, true])
        let tooLong = "curl " + String(repeating: "a", count: 2_000)
        #expect(Self.words(Self.bash(tooLong)) == [["Any curl command, to any address", Self.curlDetail, "curl *"]])
        #expect(Self.bash("curl " + String(repeating: "a", count: 25_000)).choices.isEmpty)
    }

    @Test("A risky neighbour in the line, two commands or a rule with a wildcard: no wider rule")
    func noWiderRule() {
        #expect(Self.bash("curl x.com && rm -r ~/build", rule: "curl x.com").choices.count == 1)
        let two = Self.offer(
            [Self.rules([("Bash", "curl a"), ("Bash", "jq b")])], input: ["command": .string("curl a | jq b")])
        #expect(Self.words(two) == [["This exact command", "curl a", "This exact command", "jq b"]])
        let pattern = Self.bash("curl -s 'https://example.com/*'")
        #expect(Self.words(pattern) == [["Any command that fits this pattern", "curl -s 'https://example.com/*'"]])
        #expect(pattern.choices.first?.isBroad == true)
    }

    @Test("A pipe or a cd is Claude Code's to split: its other rules stay with the wider one")
    func compound() throws {
        let piped = Self.bash("curl -s https://example.com | head -5", rule: "curl -s https://example.com")
        #expect(piped.choices.last?.permissions.map(\.rule) == ["curl *"])

        let suggestion = Self.rules([("Read", "//private/tmp/**"), ("Bash", "curl -s https://example.com -o x.html")])
        let offer = Self.offer(
            [suggestion], input: ["command": .string("cd /tmp && curl -s https://example.com -o x.html")])
        #expect(
            Self.words(offer) == [
                [
                    "This exact command", "curl -s https://example.com -o x.html", "Read every file in /private/tmp",
                    "Read(//private/tmp/**)",
                ],
                ["Any curl command, to any address", Self.curlDetail, "curl *", "Read every file in /private/tmp", "Read(//private/tmp/**)"],
            ])
        #expect(offer.choices.first?.grant(for: .project)?.updates == [suggestion])
        #expect(
            offer.choices.last?.grant(for: .project)?.updates
                == [Self.rules([("Read", "//private/tmp/**"), ("Bash", "curl *")])])
    }

    // MARK: - Claude Code's own proposals, in words

    private static let wordings: [(String, String?, String, String, Bool)] = [
        ("Bash", "npm run *", "Any npm run command", "npm run *", true),
        ("Bash", "npm run:*", "Any npm run command", "npm run:*", true),
        ("Bash", "git push *", "Any git push command, forced ones too", "git push *", true),
        ("Bash", "gh pr *", "Any gh pr command, merging and closing too", "gh pr *", true),
        ("Bash", "ls *.txt", "Any command that fits this pattern", "ls *.txt", true),
        ("Bash", "a b c d *", "Any command that fits this pattern", "a b c d *", true),
        ("Bash", "x\r\u{202E}y", "This exact command", "x\\r\\u{202E}y", false),
        ("Read", "//private/etc/**", "Read every file in /private/etc", "Read(//private/etc/**)", false),
        ("Read", "//Users/me/notes/**", "Read every file in ~/notes", "Read(//Users/me/notes/**)", false),
        ("Read", "//Users/me/**", "Read every file in ~", "Read(//Users/me/**)", true),
        ("Read", "//**", "Read every file in /", "Read(//**)", true),
        ("Read", "/src/**", "Read every file in src of the project", "Read(/src/**)", false),
        ("Read", "//etc/*.conf", "Read files that match this pattern", "Read(//etc/*.conf)", true),
        ("Edit", "//etc/hosts", "Change /etc/hosts", "Edit(//etc/hosts)", false),
        ("Edit", nil, "Change any file, in any folder", "Edit", true),
        ("WebFetch", "domain:example.com", "Fetch any page on example.com", "WebFetch(domain:example.com)", false),
        ("WebFetch", "domain:*", "Fetch any page, on any site", "WebFetch(domain:*)", true),
        ("WebFetch", nil, "Fetch any page, on any site", "WebFetch", true),
        ("WebSearch", nil, "Any web search", "WebSearch", false),
        ("mcp__github__create_issue", nil, "Any call of github · create_issue", "mcp__github__create_issue", false),
        ("mcp__github__*", nil, "Tools of the MCP server github", "mcp__github__*", true),
        ("Skill", "commit", "Any use of Skill that fits this rule", "Skill(commit)", false),
        ("Skill", "commit *", "Any use of Skill that fits this rule", "Skill(commit *)", true),
        ("Monitor", "tail -f x.log", "This exact command", "Monitor(tail -f x.log)", false),
        ("PowerShell", "Get-Date", "This exact command", "PowerShell(Get-Date)", false),
    ]

    @Test("Every rule is said in words, next to the rule itself")
    func wording() throws {
        for (tool, content, title, rule, isBroad) in Self.wordings {
            let suggestion = Self.rules([(tool, content)])
            let offer = Self.offer([suggestion], tool: tool)
            let choice = try #require(offer.choices.first, "\(rule)")
            #expect(offer.choices.count == 1, "\(rule)")
            #expect(choice.permissions == [.init(title: title, detail: nil, rule: rule, isBroad: isBroad)])
            #expect(choice.scopes == [.session, .project])
            #expect(choice.grant(for: .project)?.updates == [suggestion])
        }
    }

    @Test("touch: Claude Code proposes to accept all edits, and the card says so")
    func acceptEdits() throws {
        let suggestions = [Self.folder("/Users/me/shop"), Self.mode("acceptEdits")]
        let offer = Self.offer(suggestions, input: ["command": .string("touch a.txt")])
        #expect(
            Self.words(offer) == [
                [
                    "Accept all edits",
                    "In the project and added folders, also with mkdir, touch, cp, mv, sed, rm and rmdir",
                    "acceptEdits", "Use this folder like the project’s own",
                    "Claude reads everything in it without asking", "/Users/me/shop",
                ]
            ])
        let choice = try #require(offer.choices.first)
        #expect(choice.isBroad)
        #expect(choice.scopes == [.session] && choice.grant(for: .project) == nil)
        #expect(choice.grant(for: .session)?.updates == suggestions)
    }

    @Test("A command that leaves the sandbox: the card says the rule does too")
    func outsideSandbox() {
        let offer = Self.offer(
            [Self.rules([("Bash", "curl a")])],
            input: ["command": .string("curl a"), "dangerouslyDisableSandbox": .bool(true)])
        let detail = "Also outside the sandbox, where this one runs"
        #expect(offer.choices.map { $0.permissions.map(\.detail) } == [[detail], ["\(Self.curlDetail). \(detail)"]])
    }

    // MARK: - For how long

    @Test("Never longer than Claude Code proposed, and never for every project")
    func scopes() throws {
        let session = Self.offer([Self.rules([("Bash", "curl a")], to: "session")], input: ["command": .string("curl a")])
        #expect(session.choices.map(\.scopes) == [[.session], [.session]])
        #expect(session.choices.allSatisfy { $0.grant(for: .project) == nil })
        for destination in ["userSettings", "projectSettings"] {
            let offer = Self.offer([Self.rules([("WebSearch", nil)], to: destination)], tool: "WebSearch")
            #expect(offer.choices.first?.grant(for: .project)?.updates == [Self.rules([("WebSearch", nil)])])
        }
    }

    // MARK: - Not offered

    @Test("What the app cannot describe is not offered, nor anything proposed together with it")
    func unknown() {
        let good = Self.rules([("Bash", "curl a")])
        let odd: [JSONValue] = [
            .null, .string("x"), .object([:]), .object(["type": .string("addRules")]),
            .object(["type": .string("grantEverything"), "destination": .string("session")]),
            Self.rules([]), Self.rules([("Bash", "ls")], to: "everywhere"), Self.rules([("", nil)]),
            Self.rules([("*", nil)]), Self.rules([("B*", nil)]), Self.rules([("mcp__a__b", "x")]),
            .object([
                "type": .string("addRules"), "behavior": .string("deny"), "destination": .string("session"),
                "rules": .array([.object(["toolName": .string("WebSearch")])]),
            ]),
            .object([
                "type": .string("addRules"), "behavior": .string("allow"), "destination": .string("session"),
                "rules": .array([.object(["toolName": .string("Bash"), "ruleContent": .number(1)])]),
            ]),
            Self.mode("bypassPermissions"), Self.mode("auto"), Self.mode("dontAsk"), Self.mode("default"), Self.mode("new"),
            .object(["type": .string("addDirectories"), "directories": .array([]), "destination": .string("session")]),
            Self.folder("relative"),
        ]
        for suggestion in odd {
            #expect(Self.offer([suggestion]).choices.isEmpty, "\(suggestion)")
            #expect(Self.offer([good, suggestion], input: ["command": .string("curl a")]).choices.isEmpty, "\(suggestion)")
        }
        #expect(Self.offer([]).choices.isEmpty)
        #expect(Self.offer(Array(repeating: good, count: 11)).choices.isEmpty)
    }

    @Test("A field the app does not know is not passed on")
    func unknownField() throws {
        var suggestion = try #require(Self.rules([("WebSearch", nil)]).objectValue)
        suggestion["alsoEverything"] = .bool(true)
        let grant = Self.offer([.object(suggestion)], tool: "WebSearch").choices.first?.grant(for: .project)
        #expect(grant?.updates == [Self.rules([("WebSearch", nil)])])
    }

    @Test(
        "A wildcard rule that would run or delete anything is not offered even when it is proposed",
        arguments: [
            nil, "", "*", " *", "* --version", "bash *", "bash:*", "bash -c *", "BASH *", "/bin/sh *", "python3 *",
            "python3.12 -c *", "py*", "node *", "sudo *", "sudo apt *", "FOO=1 rm *", "rm *.o", "rm -r *", #""rm" *"#,
            #"r\m *"#, "xargs *", "env *", "npx *", "ssh *", "docker *", "docker run *", "docker exec web *", "git *",
            "g*", "gh *", "npm *", "kubectl *", "aws *", "git reset *", "git clean *", "gh api *", "find *", "chmod *",
            "eval  *",
            // The program behind a variable, a quote or a folder.
            #"FOO="a b" python *"#, #"A=1 B='x y' bash -c *"#, "/usr/bin/*", "./*", "python3.*", "$X *", "$X/y*", "a$X *",
            "FOO=*", "FOO=* npm test", "FOO=a*", "A+=1 bash *", "/usr*", "/opt/homebrew*", "./scripts*",
            // Not one command that can be read.
            "curl x * && y", "curl x; *", "curl 'x *", "curl $(x) *", "curl `x` *", "(curl *)", "curl x *\ny",
            // An option where the subcommand belongs: what follows can be any of them.
            "git -C /x *", "git -*", "docker --context x *", "docker --context x ps *", "docker compose -f x *",
            "npm --prefix x *", "kubectl --kubeconfig x *", "aws --profile x *", "aws s3 *", "gh repo *",
        ])
    func refused(rule: String?) {
        #expect(Self.offer([Self.rules([("Bash", rule)])]).choices.isEmpty)
    }

    @Test(
        "Rules the terminal offers for ordinary work are not refused",
        arguments: [
            "git push *", "gh pr *", "swift test *", "cargo test *", "docker ps *", "make build *", "pytest *",
            "./gradlew build *", "ls *.txt", "git log --oneline *", "docker compose ps *", "NODE_ENV=test npm run *",
            "swift test --filter 'Foo*'", "npm run:*",
        ])
    func notRefused(rule: String) {
        #expect(Self.offer([Self.rules([("Bash", rule)])]).choices.count == 1)
    }

    @Test("The list of offered programs holds none the other list refuses")
    func listsAgree() {
        for program in CommandRulePolicy.offered.keys { #expect(!CommandRulePolicy.refuses(program + " *"), "\(program)") }
    }

    @Test("Only Bash patterns are understood: a wildcard for another command tool is not offered")
    func otherCommandTools() {
        for tool in ["PowerShell", "Monitor"] {
            for rule in [nil, "*", "Get-ChildItem *", "tail:*", "ls *.txt"] {
                #expect(Self.offer([Self.rules([(tool, rule)])], tool: tool).choices.isEmpty, "\(tool) \(rule ?? "")")
            }
        }
    }
}
