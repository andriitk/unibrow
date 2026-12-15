import Foundation

/// What a permission card offers besides Allow and Deny: "don't ask again", in words, for a stated time.
///
/// Claude Code sends its own proposals with a request (`permission_suggestions`). They are read here into what this
/// app understands; a proposal with anything else in it is not offered at all, so nothing is ever granted that the
/// card did not describe. For a command Claude Code proposes only the exact line (`curl https://a.com`), which is
/// asked again with the next address, so where ``CommandRulePolicy`` finds it sensible the card also offers every
/// call of that program (`curl *`).
///
/// Claude Code applies the answer itself, and its deny and ask rules still win; the app writes no settings.
public struct AlwaysAllow: Sendable, Equatable {
    /// How long a grant lasts.
    public enum Scope: Sendable, Hashable, CaseIterable {
        /// Until the Claude Code session ends; nothing is saved.
        case session
        /// Saved for the user in this project (`.claude/settings.local.json`), as the terminal's
        /// "Yes, and don't ask again" does.
        case project

        var destination: String {
            switch self {
            case .session: "session"
            case .project: "localSettings"
            }
        }
    }

    /// One thing a grant allows.
    public struct Permission: Sendable, Equatable {
        /// In words: "Any curl command, to any address".
        public let title: String
        /// What else comes with it, where the title alone would hide it.
        public let detail: String?
        /// The rule itself, whole, with invisible characters escaped: `curl *`.
        public let rule: String
        /// It covers far more than the call that asks; the card makes that visible.
        public let isBroad: Bool
    }

    /// One answer: everything in it is granted together.
    public struct Choice: Sendable, Equatable {
        public let permissions: [Permission]
        /// Never longer than Claude Code itself proposed: something it proposed for the session only is not
        /// offered for the project.
        public let scopes: [Scope]
        fileprivate let updates: [Update]

        public var isBroad: Bool { permissions.contains(where: \.isBroad) }

        /// What to send back for this choice; `nil` for a scope it does not offer.
        public func grant(for scope: Scope) -> PermissionGrant? {
            guard scopes.contains(scope) else { return nil }
            return PermissionGrant(updates: updates.map { $0.json(destination: scope.destination) })
        }
    }

    /// Claude Code's own proposal first, then the wider one. Empty: no "Always" on the card.
    public let choices: [Choice]

    /// Longest rules shown, all of a choice together. A longer one could not be read on the card before granting it.
    static let maxRuleLength = 2_000
    /// Most rules and folders in one choice. Claude Code proposes at most five rules.
    static let maxPermissions = 10

    /// - Parameter home: shown as `~` in the words, never in a rule.
    public init(request: PendingRequest, home: String) {
        let parsed = request.suggestions.map(Update.init(json:))
        let updates = parsed.compactMap(\.self)
        guard !updates.isEmpty, updates.count == parsed.count else {
            choices = []
            return
        }
        let unsandboxed = request.toolName == "Bash" && request.toolInput["dangerouslyDisableSandbox"]?.boolValue == true
        let command = request.toolName == "Bash" ? request.toolInput["command"]?.stringValue : nil
        choices = [updates, Self.widened(updates, command: command)].compactMap { updates in
            updates.flatMap { Choice(updates: $0, unsandboxed: unsandboxed, home: home) }
        }
    }

    /// The same proposal with its one exact command opened to every call of that program. The other rules stay: a
    /// `cd` before the command would be asked about again without them.
    private static func widened(_ updates: [Update], command: String?) -> [Update]? {
        // The whole line too, not only the part that needs a rule: a risky neighbour makes it no routine command.
        guard let command, RiskyCommand.recognize(in: command, cwd: "/", home: "/").isEmpty else { return nil }
        var rules: [Rule] = []
        for update in updates {
            guard case .rules(let added) = update.change else { return nil }
            rules += added
        }
        let commands = rules.filter { $0.toolName == "Bash" }
        guard commands.count == 1, let exact = commands[0].content, !exact.contains("*"),
            let program = CommandRulePolicy.widerProgram(for: exact)
        else { return nil }
        let wider = Rule(toolName: "Bash", content: program + " *")
        return updates.map { update in
            guard case .rules(let added) = update.change else { return update }
            return Update(
                change: .rules(added.map { $0.toolName == "Bash" ? wider : $0 }), isLasting: update.isLasting)
        }
    }
}

/// The permission updates one click on a card grants. Only ``AlwaysAllow`` makes them, so what is sent to Claude Code
/// is always something a card described.
public struct PermissionGrant: Sendable, Hashable {
    /// `updatedPermissions` of the hook's answer.
    public let updates: [JSONValue]

    fileprivate init(updates: [JSONValue]) { self.updates = updates }
}

// MARK: - Claude Code's proposals

extension AlwaysAllow {
    struct Rule: Sendable, Hashable {
        let toolName: String
        /// The part in brackets: `curl *`, `//etc/**`, `domain:example.com`. `nil`: the whole tool.
        let content: String?
    }

    /// One entry of `permission_suggestions`, in the kinds this app can describe.
    fileprivate struct Update: Sendable, Equatable {
        enum Change: Sendable, Equatable {
            case rules([Rule])
            case folders([String])
            case acceptEdits
        }

        let change: Change
        /// Claude Code proposed to save it, not to keep it for the session.
        let isLasting: Bool

        init(change: Change, isLasting: Bool) {
            self.change = change
            self.isLasting = isLasting
        }

        /// `nil` for anything this app cannot describe: another kind, behaviour, mode or destination, a missing
        /// or odd field, a rule too wide to offer.
        init?(json: JSONValue) {
            switch json["destination"]?.stringValue {
            case "session": isLasting = false
            case "localSettings", "projectSettings", "userSettings": isLasting = true
            default: return nil
            }
            switch json["type"]?.stringValue {
            case "addRules":
                guard json["behavior"]?.stringValue == "allow", let items = json["rules"]?.arrayValue, !items.isEmpty
                else { return nil }
                let rules = items.compactMap(Rule.init(json:))
                guard rules.count == items.count else { return nil }
                change = .rules(rules)
            case "addDirectories":
                guard let items = json["directories"]?.arrayValue, !items.isEmpty else { return nil }
                let folders = items.compactMap(\.stringValue).filter { $0.hasPrefix("/") }
                guard folders.count == items.count else { return nil }
                change = .folders(folders)
            case "setMode":
                // The other modes skip more than edits, or are no "always allow" at all.
                guard json["mode"]?.stringValue == "acceptEdits" else { return nil }
                change = .acceptEdits
            default:
                return nil
            }
        }

        /// Built from what was read, so a field this app does not know is never passed on unseen.
        func json(destination: String) -> JSONValue {
            var members: [String: JSONValue] = ["destination": .string(destination)]
            switch change {
            case .rules(let rules):
                members["type"] = .string("addRules")
                members["behavior"] = .string("allow")
                members["rules"] = .array(rules.map(\.json))
            case .folders(let folders):
                members["type"] = .string("addDirectories")
                members["directories"] = .array(folders.map(JSONValue.string))
            case .acceptEdits:
                members["type"] = .string("setMode")
                members["mode"] = .string("acceptEdits")
            }
            return .object(members)
        }
    }
}

extension AlwaysAllow.Rule {
    init?(json: JSONValue) {
        guard let toolName = json["toolName"]?.stringValue, !toolName.isEmpty,
            // Claude Code skips an allow rule with a wildcard in a built-in tool's name.
            !toolName.contains("*") || toolName.hasPrefix("mcp__")
        else { return nil }
        switch json["ruleContent"] {
        case nil, .null?: content = nil
        case .string(let text)?: content = text
        default: return nil
        }
        self.toolName = toolName
        // An allow rule for an MCP tool takes no brackets: Claude Code would match nothing with it.
        if toolName.hasPrefix("mcp__"), content != nil { return nil }
        if Self.commandTools.contains(toolName) {
            // Every command there is.
            guard let content, !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            if content.contains("*") {
                // The policy reads Bash only.
                guard toolName == "Bash", !CommandRulePolicy.refuses(Self.spaced(content)) else { return nil }
            }
        }
    }

    /// Tools whose rules are commands.
    static let commandTools: Set<String> = ["Bash", "PowerShell", "Monitor"]

    /// `npm run:*` is another spelling of `npm run *`.
    static func spaced(_ content: String) -> String {
        content.hasSuffix(":*") ? content.dropLast(2) + " *" : content
    }

    var json: JSONValue {
        var members: [String: JSONValue] = ["toolName": .string(toolName)]
        if let content { members["ruleContent"] = .string(content) }
        return .object(members)
    }
}

// MARK: - In words

extension AlwaysAllow.Choice {
    fileprivate init?(updates: [AlwaysAllow.Update], unsandboxed: Bool, home: String) {
        var commands: [AlwaysAllow.Permission] = []
        var others: [AlwaysAllow.Permission] = []
        for update in updates {
            switch update.change {
            case .rules(let rules):
                for rule in rules {
                    let permission = AlwaysAllow.Permission(rule, unsandboxed: unsandboxed, home: home)
                    if rule.toolName == "Bash" { commands.append(permission) } else { others.append(permission) }
                }
            case .folders(let folders):
                others += folders.map { AlwaysAllow.Permission(folder: $0, home: home) }
            case .acceptEdits:
                others.append(.acceptEdits)
            }
        }
        // The command is what the user is looking at; then what reaches furthest.
        permissions = commands + others.filter(\.isBroad) + others.filter { !$0.isBroad }
        guard permissions.count <= AlwaysAllow.maxPermissions,
            permissions.reduce(0, { $0 + $1.rule.count }) <= AlwaysAllow.maxRuleLength
        else { return nil }
        scopes = updates.allSatisfy(\.isLasting) ? [.session, .project] : [.session]
        self.updates = updates
    }
}

extension AlwaysAllow.Permission {
    fileprivate static let acceptEdits = AlwaysAllow.Permission(
        title: "Accept all edits",
        detail: "In the project and added folders, also with mkdir, touch, cp, mv, sed, rm and rmdir",
        rule: "acceptEdits", isBroad: true)

    fileprivate init(folder: String, home: String) {
        self.init(
            title: "Use this folder like the project’s own",
            detail: "Claude reads everything in it without asking",
            rule: Self.escaped(folder), isBroad: folder == "/" || folder == home)
    }

    fileprivate init(_ rule: AlwaysAllow.Rule, unsandboxed: Bool, home: String) {
        let tool = Self.oneLine(rule.toolName)
        let written = Self.escaped(rule.content.map { "\(rule.toolName)(\($0))" } ?? rule.toolName)
        switch (rule.toolName, rule.content) {
        case ("Bash", let content?):
            let (title, detail) = Self.command(content)
            let details = [detail, unsandboxed ? "Also outside the sandbox, where this one runs" : nil].compactMap(\.self)
            self.init(
                title: title, detail: details.isEmpty ? nil : details.joined(separator: ". "),
                rule: Self.escaped(content), isBroad: content.contains("*"))
        case ("PowerShell", _?), ("Monitor", _?):
            self.init(title: "This exact command", detail: nil, rule: written, isBroad: false)
        case ("Read", let path?):
            let (title, isBroad) = Self.files("Read", path, home: home)
            self.init(title: title, detail: nil, rule: written, isBroad: isBroad)
        case ("Edit", let path?):
            let (title, isBroad) = Self.files("Change", path, home: home)
            self.init(title: title, detail: nil, rule: written, isBroad: isBroad)
        case ("WebFetch", let content?) where content.hasPrefix("domain:") && content != "domain:*":
            let domain = Self.oneLine(String(content.dropFirst("domain:".count)))
            self.init(title: "Fetch any page on \(domain)", detail: nil, rule: written, isBroad: domain.contains("*"))
        case ("WebFetch", nil), ("WebFetch", "domain:*"?):
            self.init(title: "Fetch any page, on any site", detail: nil, rule: written, isBroad: true)
        case ("WebSearch", nil):
            self.init(title: "Any web search", detail: nil, rule: written, isBroad: false)
        case ("Read", nil):
            self.init(title: "Read any file, in any folder", detail: nil, rule: written, isBroad: true)
        case ("Edit", nil), ("Write", nil), ("MultiEdit", nil), ("NotebookEdit", nil):
            self.init(title: "Change any file, in any folder", detail: nil, rule: written, isBroad: true)
        case (_, nil):
            if let mcp = ToolSummary.parseMCP(rule.toolName) {
                let server = Self.oneLine(mcp.server)
                let all = mcp.tool.contains("*")
                self.init(
                    title: all ? "Tools of the MCP server \(server)" : "Any call of \(server) · \(Self.oneLine(mcp.tool))",
                    detail: nil, rule: written, isBroad: all)
            } else if rule.toolName.hasPrefix("mcp__") {
                self.init(
                    title: "Every tool of the MCP server \(Self.oneLine(String(rule.toolName.dropFirst(5))))",
                    detail: nil, rule: written, isBroad: true)
            } else {
                self.init(title: "Any use of \(tool)", detail: nil, rule: written, isBroad: true)
            }
        case (_, let content?):
            self.init(
                title: "Any use of \(tool) that fits this rule", detail: nil, rule: written,
                isBroad: content.contains("*"))
        }
    }

    /// `curl *` → "Any curl command, to any address", and what else that lets happen.
    private static func command(_ content: String) -> (title: String, detail: String?) {
        guard content.contains("*") else { return ("This exact command", nil) }
        let content = AlwaysAllow.Rule.spaced(content)
        let words = content.dropLast(2).split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let isPlain = words.allSatisfy { word in
            !word.isEmpty
                && word.unicodeScalars.allSatisfy {
                    $0.isASCII && ($0.properties.isAlphabetic || "0123456789-._/+:@".unicodeScalars.contains($0))
                }
        }
        // Past three words "any … command" no longer reads; the pattern itself says it better.
        guard content.hasSuffix(" *"), isPlain, words.count <= 3 else {
            return ("Any command that fits this pattern", nil)
        }
        let reach = CommandRulePolicy.reach(of: words)
        return ("Any \(words.joined(separator: " ")) command" + (reach.map { ", \($0.words)" } ?? ""), reach?.detail)
    }

    /// `Read(//private/tmp/**)` → "Read every file in /private/tmp". The four forms a path takes are in Claude
    /// Code's permissions reference: `//` is the disk's root, `/` and no slash are the project's.
    private static func files(_ verb: String, _ pattern: String, home: String) -> (title: String, isBroad: Bool) {
        let isGlob = { (text: Substring) in text.contains { "*?[!".contains($0) } }
        var path = pattern[...]
        let isFolder = path.hasSuffix("/**")
        if isFolder { path = path.dropLast(3) }
        guard !isGlob(path) else { return ("\(verb) files that match this pattern", true) }
        let place: String
        if path.hasPrefix("//") || path == "/" && isFolder {
            place = path == "/" ? "/" : shown(String(path.dropFirst()), home: home)
        } else if path.hasPrefix("~") {
            place = oneLine(String(path))
        } else {
            let inside = path.drop { $0 == "/" }
            place = inside.isEmpty || inside == "." ? "the project" : "\(oneLine(String(inside))) of the project"
        }
        guard isFolder else { return ("\(verb) \(place)", false) }
        return ("\(verb) every file in \(place)", place == "/" || place == "~")
    }

    private static func shown(_ path: String, home: String) -> String {
        guard !home.isEmpty, home != "/", path == home || path.hasPrefix(home + "/") else { return oneLine(path) }
        return "~" + oneLine(String(path.dropFirst(home.count)))
    }

    private static func escaped(_ text: String) -> String { ToolSummary.escaped(text).text }

    /// Text from the request inside a title: a line break in it could pass for the card's own words.
    private static func oneLine(_ text: String) -> String {
        escaped(text).replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\t", with: "\\t")
    }
}
