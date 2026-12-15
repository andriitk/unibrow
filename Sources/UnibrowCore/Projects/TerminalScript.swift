import Darwin
public import Foundation

/// The `.command` file that opens a terminal with Claude Code in one folder, as if the user had typed `cd <folder>`
/// and `claude`.
///
/// A folder's name is untrusted text that ends up in a shell script. It appears in the script once, as one
/// single-quoted word for `/bin/sh`; from there it travels as a variable and as a positional argument, never as
/// text a shell reads again. The user's own shell runs a fixed command.
public enum TerminalScript {
    /// What a running Claude Code session hands to its children. A terminal app started from inside a session passes
    /// them on, and `claude` would then take itself for a part of that session and keep no history. Settings that a
    /// user may export (`CLAUDE_CONFIG_DIR`, `CLAUDE_CODE_USE_…`) are not touched.
    static let sessionMarkers = [
        "CLAUDECODE", "CLAUDE_CODE_CHILD_SESSION", "CLAUDE_CODE_CHILD_NOTES_DIR", "CLAUDE_CODE_ENTRYPOINT",
        "CLAUDE_CODE_EXECPATH", "CLAUDE_CODE_MESSAGING_SOCKET", "CLAUDE_CODE_MESSAGING_TOKEN",
        "CLAUDE_CODE_SESSION_ATTENDED", "CLAUDE_CODE_SESSION_ID", "CLAUDE_PID",
    ]

    /// The script for `folder`, an absolute path, and the user's login `shell`.
    ///
    /// The shell runs twice. First as an interactive login shell that does `cd` and `claude`, so the user's profile
    /// is loaded and a function or alias named `claude` is the one that runs. Then, whatever way Claude ended, as
    /// the shell the user goes on in. `trap :` keeps this script alive through Ctrl-C; unlike an ignored signal, it
    /// is not passed on to `claude`.
    ///
    /// `+m` (no job control) for the first shell: with job control the shell takes the terminal for a process
    /// group of its own, and zsh then becomes `claude` instead of waiting for it, so nobody gives the terminal
    /// back and the second shell ends at once with an input/output error.
    public static func text(folder: String, shell: String) -> String {
        let run: String
        var stay = #"exec "$shell" -l -i"#
        switch (shell as NSString).lastPathComponent {
        case "zsh", "bash":
            run = #""$shell" -l -i +m -c 'builtin cd -- "$1" && claude' "$shell" "$folder""#
        case "sh", "dash":
            run = #""$shell" -l -i +m -c 'command cd -- "$1" && claude' "$shell" "$folder""#
        case "ksh":
            // An interactive ksh keeps the terminal from the shell after it, `+m` or not.
            run = #""$shell" -l -c claude"#
        case "fish":
            run = #""$shell" -l -i -c 'builtin cd -- $argv[1]; and claude' "$folder""#
        default:
            // No option is common to every other shell (tcsh takes `-l` only alone): plain `-c`, already in place.
            run = #""$shell" -c claude"#
            stay = #"exec "$shell""#
        }
        return """
            #!/bin/sh
            # Made by Unibrow to open Claude Code in a project. Removes itself.
            rm -f -- "$0"
            unset \(sessionMarkers.joined(separator: " "))
            folder=\(quoted(folder))
            shell=\(quoted(shell))
            cd -- "$folder" || exit 1
            trap : INT
            \(run)
            trap - INT
            \(stay)

            """
    }

    /// `word` as one word of a POSIX shell: between single quotes nothing has a meaning but the quote itself.
    /// By scalar, not by `Character`: a quote with a combining accent is one character to Swift, which `replacing`
    /// would pass over, and a quote followed by other bytes to the shell.
    static func quoted(_ word: String) -> String {
        var result = String.UnicodeScalarView("'".unicodeScalars)
        for scalar in word.unicodeScalars {
            if scalar == "'" { result.append(contentsOf: "'\\''".unicodeScalars) } else { result.append(scalar) }
        }
        result.append("'")
        return String(result)
    }

    /// Writes the script into `directory`, which only the user can open, under a new random name.
    public static func write(folder: String, shell: String, in directory: URL) throws -> URL {
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let place = directory.path(percentEncoded: false)
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: place)
        let file = directory.appending(path: "\(UUID().uuidString).command")
        // `O_EXCL`: never through a file or a link that is already there.
        let descriptor = open(file.path(percentEncoded: false), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o700)
        guard descriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        do {
            try handle.write(contentsOf: Data(text(folder: folder, shell: shell).utf8))
            try handle.close()
        } catch {
            try? manager.removeItem(at: file)
            throw error
        }
        return file
    }

    /// Deletes scripts no terminal ran (a script that runs deletes itself). One younger than a minute may still be
    /// on its way to a terminal that is starting.
    public static func sweep(_ directory: URL, now: Date = Date()) {
        let files = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.contentModificationDateKey])
        for file in files ?? [] where file.pathExtension == "command" {
            let written = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if now.timeIntervalSince(written ?? .distantPast) > 60 { try? FileManager.default.removeItem(at: file) }
        }
    }

    /// The user's login shell from the account database, as a new terminal window uses; zsh, the system's default,
    /// when the account names none that can run.
    public static func loginShell() -> String {
        var entry = passwd()
        var result: UnsafeMutablePointer<passwd>?
        var buffer = [CChar](repeating: 0, count: 16 * 1024)
        let shell = buffer.withUnsafeMutableBufferPointer { space -> String? in
            guard getpwuid_r(getuid(), &entry, space.baseAddress, space.count, &result) == 0, result != nil,
                  let name = entry.pw_shell
            else { return nil }
            return String(cString: name)
        }
        guard let shell, shell.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: shell) else {
            return "/bin/zsh"
        }
        return shell
    }
}
