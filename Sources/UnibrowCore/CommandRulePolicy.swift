import Foundation

/// Which `Bash(program *)` rules a card may offer. Two lists, kept as data.
///
/// A trailing `*` in a Claude Code rule stands for any text, so a rule is as wide as everything the words before it
/// can be made to do, not as the command that happens to ask.
enum CommandRulePolicy {
    /// What Unibrow may offer by itself, wider than the exact command Claude Code suggested.
    ///
    /// A list of what is known to be fine, not of what is not: any other program gets no wider rule, because it
    /// may run whatever it is given. An entry is here only if neither its normal use nor an option made for it
    /// runs a command given on the line, and it does not delete or publish. That is why these are missing:
    /// `wget` (`--use-askpass` starts a program), `rg` (`--pre`), `awk`, `sed`, `tar`, `sort`, `make` (`--eval`),
    /// `go` (`-exec`), `cargo build` (`--config` names a wrapper), `git fetch` (`--upload-pack`), `pytest` and
    /// `npm install` (run any file or package), `gh api` and `gh pr` as a whole (merge, delete), `terraform`.
    ///
    /// `npm run`, `npm test`, `swift build` and `swift test` run the project's own code, which is what they are
    /// for; Claude Code itself suggests the same rules for them.
    ///
    /// A word is matched as it is; `*` is any one plain word and `describe-*` any word that starts so.
    static let offered: [Entry] = [
        Entry(["curl", "dig", "host", "nslookup", "ping", "whois"], reach: "to any address"),
        Entry(["jq"], reach: "on any file"),
        Entry(["tsc"]),
        Entry(["git add", "git blame", "git commit", "git diff", "git log", "git show", "git status"]),
        Entry(["npm ls", "npm outdated", "npm run", "npm test", "npm view", "pnpm run", "pnpm test", "yarn test"]),
        Entry(["swift build", "swift test", "cargo fmt", "ruff check", "ruff format"]),
        Entry(["brew info", "brew list", "brew outdated", "brew search"]),
        Entry(["pip list", "pip show", "pip3 list", "pip3 show"]),
        Entry(
            [
                "gh issue list", "gh issue status", "gh issue view", "gh pr checks", "gh pr diff", "gh pr list",
                "gh pr status", "gh pr view", "gh release list", "gh release view", "gh repo view", "gh run list",
                "gh run view", "gh run watch",
            ], reach: "in any repository"),
        Entry(
            ["kubectl describe", "kubectl explain", "kubectl get", "kubectl logs", "kubectl top"],
            reach: "on any cluster"),
        Entry(
            [
                "aws logs tail", "aws s3 ls", "aws sts get-caller-identity", "aws * describe-*", "aws * list-*",
            ], reach: "in any account"),
    ]

    /// Commands whose wildcard rule would mean "run anything" or "delete anything". Claude Code does not suggest
    /// such rules today; if one ever arrives, the card does not offer it. Also refused: a rule wide enough to
    /// contain one of these (`docker *` contains `docker run`) or that starts with the wildcard.
    static let refused: [String] = [
        // Shells and interpreters.
        "sh", "bash", "zsh", "dash", "ksh", "fish", "csh", "tcsh", "python", "node", "deno run", "deno eval",
        "ruby", "perl", "php", "lua", "tclsh", "osascript", "swift run", "java", "awk", "gawk", "source", ".",
        // Programs that run the command they are given.
        "sudo", "doas", "su", "env", "xargs", "eval", "exec", "command", "builtin", "nohup", "time", "timeout",
        "nice", "stdbuf", "setsid", "watch", "parallel", "script", "expect", "ssh", "find", "fd", "npx", "bunx", "bun x",
        "pnpx", "uvx", "pipx", "npm exec", "npm x", "pnpm dlx", "pnpm exec", "yarn dlx", "yarn exec", "uv run",
        "poetry run", "mise exec", "direnv", "devbox run", "xcrun", "git bisect", "git config",
        "git rebase", "git submodule", "docker run", "docker exec", "docker compose run", "docker compose exec",
        "docker-compose run", "docker-compose exec", "podman run", "podman exec", "kubectl exec", "kubectl run",
        "open", "launchctl", "crontab", "at",
        // Programs that delete, overwrite or change who may do what.
        "rm", "rmdir", "unlink", "shred", "srm", "dd", "truncate", "mkfs", "diskutil", "chmod", "chown", "chgrp",
        "chflags", "kill", "killall", "pkill", "shutdown", "reboot", "security", "defaults write", "defaults delete", "git clean",
        "git reset", "kubectl delete", "gh api", "gh repo delete", "aws s3 rm", "aws s3 rb", "terraform apply",
        "terraform destroy",
    ]

    /// Rules Claude Code itself suggests that take in more than the command that asked: `gh pr view 1` → `gh pr *`.
    static let suggestedReach = ["git push": "forced ones too", "gh pr": "merging and closing too"]

    struct Entry: Sendable {
        let commands: [[String]]
        /// How far a wider rule goes, in words: "to any address".
        let reach: String?

        init(_ commands: [String], reach: String? = nil) {
            self.commands = commands.map { $0.split(separator: " ").map(String.init) }
            self.reach = reach
        }
    }

    // MARK: - Offered

    /// The words before the `*` of the wider rule for `command`, an exact command Claude Code suggested a rule
    /// for: `curl -s https://example.com` → `curl`. `nil` when none should be offered.
    static func widerCommand(for command: String) -> [String]? {
        // One simple command that this reader can follow to its end. `home` only has to be something: without it
        // `~` would hide a target from `RiskyCommand`.
        guard let commands = ShellWords.parse(command, home: "/"), commands.count == 1, let only = commands.first,
            only.separator == .end, !startsCommands(command),
            RiskyCommand.recognize(in: command, cwd: "/", home: "/").isEmpty
        else { return nil }
        // A quoted, escaped or computed name is not the plain name the rule would have to match.
        let words = only.words.prefix { $0.isLiteral && $0.raw == $0.text && isPlain($0.text) }.map(\.text)
        guard let length = entry(for: words)?.length else { return nil }
        return Array(words.prefix(length))
    }

    /// How far a rule for `command` goes, where the command's name alone does not say it: "to any address".
    static func reach(of command: [String]) -> String? {
        suggestedReach[command.joined(separator: " ")] ?? entry(for: command)?.entry.reach
    }

    private static func entry(for words: [String]) -> (entry: Entry, length: Int)? {
        for entry in offered {
            for command in entry.commands
            where words.count >= command.count && zip(command, words).allSatisfy(matches) {
                return (entry, command.count)
            }
        }
        return nil
    }

    private static func matches(_ pattern: String, _ word: String) -> Bool {
        guard pattern.hasSuffix("*") else { return pattern == word }
        return !word.hasPrefix("-") && word.hasPrefix(pattern.dropLast())
    }

    /// `$(…)` or backquotes: the line runs commands the rule's program does not name.
    private static func startsCommands(_ command: String) -> Bool {
        command.contains("$(") || command.contains("`")
    }

    /// ASCII letters, digits and `-._`, starting with a letter or a digit: no path, assignment, option, look-alike.
    private static func isPlain(_ word: String) -> Bool {
        guard let first = word.unicodeScalars.first, first.isASCII, first.properties.isAlphabetic || first.isDigit
        else { return false }
        return word.utf8.count <= 40
            && word.unicodeScalars.allSatisfy {
                $0.isASCII && ($0.properties.isAlphabetic || $0.isDigit || "-._".unicodeScalars.contains($0))
            }
    }

    // MARK: - Refused

    /// Whether a suggested rule whose text before its first `*` is `prefix` would run or delete anything.
    static func refuses(wildcardAfter prefix: String) -> Bool {
        // Quotes, backslashes and letter case do not change which program starts (macOS disks ignore case), and
        // neither does its folder, its version or a variable set in front of it.
        let plain = prefix.filter { !"\"'\\".contains($0) }.lowercased()
        var words = plain.split(whereSeparator: \.isWhitespace).map(String.init)
        while let first = words.first, first.contains("=") { words.removeFirst() }
        guard var program = words.first else { return true }
        program = program.split(separator: "/").last.map(String.init) ?? program
        let unversioned = program.prefix { !$0.isNumber }
        if !unversioned.isEmpty, program.dropFirst(unversioned.count).allSatisfy({ $0.isNumber || $0 == "." }) {
            program = String(unversioned)
        }
        words[0] = program
        // "git " and "git" differ: `git*` also covers `gitk`, `py*` covers python.
        let isWholeWord = plain.last?.isWhitespace == true
        let text = words.joined(separator: " ") + (isWholeWord ? " " : "")
        return refused.contains { command in
            let command = command + " "
            return command.hasPrefix(text) || (text + (isWholeWord ? "" : " ")).hasPrefix(command)
        }
    }
}

extension Unicode.Scalar {
    fileprivate var isDigit: Bool { ("0"..."9").contains(self) }
}
