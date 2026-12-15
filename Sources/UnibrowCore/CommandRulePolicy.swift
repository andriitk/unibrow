import Foundation

/// Which `Bash(program *)` rules a card may offer. Two lists, kept as data: what Unibrow adds, and what it refuses.
///
/// A trailing `*` in a Claude Code rule stands for any text, so a rule is as wide as everything the words before it
/// can be made to do, not as the command that happens to ask.
enum CommandRulePolicy {
    /// What Unibrow may offer by itself, wider than the exact command Claude Code suggested.
    ///
    /// A list of what is known to be fine, not of what is not; a short one, on purpose. A program is here only if
    /// Claude Code suggests its exact command (where it suggests `npm run *` itself, nothing is missing), and no
    /// option of it runs code, or writes or publishes something the card does not say. Checked option by option:
    /// - `curl` sends and saves any file (`-T`, `-d @file`, `-o`, `-K`). The card says so. It starts no program; a
    ///   curl built with OpenSSL engines can load one by name (`--engine`), the one thing the card leaves out.
    /// - `dig` also reads a file of lookups (`-f`). The card says so. The other lookups only take a name.
    ///
    /// Left out: `git log` and `git diff` (`--output` writes over any file), `kubectl` (`--kubeconfig` can name a
    /// program to run), `aws` (a profile can too), `npm view` (`--git` names a program), `pip list` (`--python`
    /// does), `brew info` (runs a formula's code), `wget` (`--use-askpass`), `rg` (`--pre`), `jq` (prints the
    /// environment with its secrets), `gh` (Claude Code suggests wide rules for it itself), every build tool.
    static let offered: [String: Reach] = [
        "curl": Reach("to any address", detail: "It can also send files from this host and save over them"),
        "dig": Reach("to any address", detail: "It can also send a file from this host, as lookups"),
        "host": Reach("to any address"),
        "nslookup": Reach("to any address"),
        "ping": Reach("to any address"),
        "whois": Reach("to any address"),
    ]

    /// Rules Claude Code itself suggests that take in more than the command that asked: `gh pr view 1` → `gh pr *`.
    private static let suggestedReach = [
        "git push": Reach("forced ones too"), "gh pr": Reach("merging and closing too"),
    ]

    /// How far a rule goes, where the command's name alone does not say it.
    struct Reach: Sendable, Equatable {
        /// Ends the title: "Any curl command, to any address".
        let words: String
        /// What else the rule lets happen.
        let detail: String?

        init(_ words: String, detail: String? = nil) {
            self.words = words
            self.detail = detail
        }
    }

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

    // MARK: - Offered

    /// The program of the wider rule for `command`, an exact command Claude Code suggested a rule for:
    /// `curl -s https://example.com` → `curl`. `nil` when none should be offered.
    static func widerProgram(for command: String) -> String? {
        // One simple command that this reader can follow to its end. `home` only has to be something: without it
        // `~` would hide a target from `RiskyCommand`.
        guard let only = ShellWords.parse(command, home: "/")?.first, only.separator == .end, !startsCommands(command),
            RiskyCommand.recognize(in: command, cwd: "/", home: "/").isEmpty,
            // The plain name as it is in the list: no path, quote, variable or assignment, which the rule would
            // not match, and no look-alike letter.
            let program = only.words.first, program.raw == program.text, offered[program.text] != nil
        else { return nil }
        return program.text
    }

    /// How far the rule `command *` goes, when there is more to say than its name.
    static func reach(of command: [String]) -> Reach? {
        let command = command.joined(separator: " ")
        return offered[command] ?? suggestedReach[command]
    }

    /// `$(…)` or backquotes: the line runs commands the rule's program does not name.
    private static func startsCommands(_ command: String) -> Bool {
        command.contains("$(") || command.contains("`")
    }

    // MARK: - Refused

    private static let refusedWords = refused.map { $0.split(separator: " ").map(String.init) }

    /// Whether the suggested wildcard rule `rule` would run or delete anything, or cannot be read well enough to
    /// tell. Only the words before the first `*` limit a rule.
    static func refuses(_ rule: String) -> Bool {
        guard let only = ShellWords.parse(rule, home: "/")?.first, only.separator == .end, !startsCommands(rule)
        else { return true }
        // Variables set in front do not change which program starts.
        let words = only.words.drop { !$0.raw.contains("*") && RiskyCommand.assignment($0) != nil }
        guard let star = words.firstIndex(where: { $0.raw.contains("*") }),
            words[..<star].allSatisfy(\.isLiteral)
        else { return true }
        // What is left to start with a variable (`FOO=* …`, `A+=1 …`) leaves the program after it open.
        if words.first?.raw.contains("=") == true { return true }
        var fixed = words[..<star].map(\.text)
        // `py*`: the part of the word that is fixed. With a variable in it, nothing is.
        var partial = words[star].text.prefix { $0 != "*" }
        guard !partial.contains("$"), !words[star].raw.contains("$") else { return true }
        // `/usr*`: a path that is open at its end reaches any program below it.
        if fixed.isEmpty, partial.contains("/") { return true }
        if let program = fixed.first { fixed[0] = programName(program) } else { partial = programName(String(partial))[...] }

        return refusedWords.contains { command in
            for (index, word) in command.enumerated() {
                guard index < fixed.count else {
                    // The `*` stands where this word, or an option before it, could be.
                    return word.hasPrefix(partial) || partial.hasPrefix("-") && index > 0
                }
                // `git -C /x …`: an option where the subcommand belongs, so what follows is open.
                if index > 0, fixed[index].hasPrefix("-") { return true }
                if fixed[index] != word { return false }
            }
            return true
        }
    }

    /// `/usr/bin/Python3.12` → `python`: neither the folder, the version nor (on most disks) the letter case
    /// changes which program it is.
    private static func programName(_ word: String) -> String {
        let name = word.split(separator: "/", omittingEmptySubsequences: false).last.map(String.init)?.lowercased() ?? ""
        let bare = name.prefix { !$0.isNumber }
        let isVersion = name.dropFirst(bare.count).allSatisfy { $0.isNumber || $0 == "." }
        return !bare.isEmpty && isVersion ? String(bare) : name
    }
}
