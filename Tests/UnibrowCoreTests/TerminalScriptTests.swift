import Foundation
import Testing
@testable import UnibrowCore

/// The scripts are really run, as a terminal runs them (in a pseudo-terminal, by `script`), with a fake `claude` and
/// a made-up home folder.
@Suite("Terminal script")
struct TerminalScriptTests {
    private let root: URL
    private let home: URL
    private let scripts: URL
    private let projects: URL
    private let log: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "unibrow-terminal-\(UUID().uuidString)")
        home = root.appending(path: "home")
        // As in the app's own path: with a space.
        scripts = root.appending(path: "Application Support/terminal")
        projects = root.appending(path: "projects")
        log = root.appending(path: "log")
        for folder in [home, projects, root.appending(path: "tools")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try write(
            "#!/bin/sh\n{ /bin/pwd -P; echo \"arguments:$#\"; env; } > \(quoted(log))\necho > ran\nkill -INT $$\n",
            to: "tools/claude", executable: true)
    }

    private func quoted(_ url: URL) -> String { TerminalScript.quoted(url.path(percentEncoded: false)) }

    private func write(_ text: String, to name: String, executable: Bool = false) throws {
        let file = root.appending(path: name)
        try Data(text.utf8).write(to: file)
        if executable {
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path(percentEncoded: false))
        }
    }

    private var toolsOnPath: String { "export PATH=\(quoted(root.appending(path: "tools"))):\"$PATH\"\n" }

    private func project(_ name: String) throws -> String {
        let path = projects.path(percentEncoded: false) + "/" + name
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        return path
    }

    /// Runs the script for `folder` in a terminal, types `pwd` and `exit` at the prompt, and returns the screen.
    @discardableResult
    private func run(_ folder: String, shell: String, environment: [String: String] = [:]) throws -> String {
        let script = try TerminalScript.write(folder: folder, shell: shell, in: scripts)
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/script")
        process.arguments = ["-q", "/dev/null", script.path(percentEncoded: false)]
        process.currentDirectoryURL = home
        process.environment = [
            "HOME": home.path(percentEncoded: false), "PATH": "/usr/bin:/bin", "TERM": "dumb", "SHELL": shell,
            "BASH_SILENCE_DEPRECATION_WARNING": "1",
        ].merging(environment) { $1 }
        let input = Pipe(), output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let stayed = root.appending(path: "stayed")
        // Typed again until the shell has gone: a shell drops what was typed before its prompt. A script that hangs
        // must fail its test, not stop the run.
        let typed = Data("/bin/pwd -P > \(quoted(stayed)); exit\n".utf8)
        let keyboard = input.fileHandleForWriting
        Thread.detachNewThread {
            for _ in 0..<150 where process.isRunning {
                try? keyboard.write(contentsOf: typed)
                Thread.sleep(forTimeInterval: 0.2)
            }
            if process.isRunning { process.terminate() }
        }
        let screen = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        #expect(!FileManager.default.fileExists(atPath: script.path(percentEncoded: false)), "the script removed itself")
        return screen
    }

    private func physical(_ path: String) throws -> String {
        let resolved = try #require(realpath(path, nil))
        defer { free(resolved) }
        return String(cString: resolved)
    }

    private func recorded() -> String { (try? String(contentsOf: log, encoding: .utf8)) ?? "" }

    @Test(
        "Any folder name reaches claude as it is, and nothing in it runs",
        arguments: [
            "shop", "my shop", "it's", "\"quoted\"", "$(touch PWNED)", "`touch PWNED`", "a; touch PWNED", "-rf",
            "$HOME", "two\nlines\ntouch PWNED", "'; touch PWNED; '", "a & touch PWNED &", "back\\slash\\", "*", "~",
            "café 🙂 магазин", "!!", "%s%n", "# no comment", "$argv[1]", "{a,b}",
            // A quote and a combining accent are one character to Swift and two to a shell.
            "'\u{301}; touch PWNED; '\u{301}", "line\r\nend'\r\n",
        ])
    func hostileNames(_ name: String) throws {
        try write(toolsOnPath, to: "home/.zshrc")
        let folder = try project(name)
        try run(folder, shell: "/bin/zsh")
        #expect(recorded().hasPrefix(try physical(folder) + "\narguments:0\n"))
        let stayed = try String(contentsOf: root.appending(path: "stayed"), encoding: .utf8)
        #expect(stayed == (try physical(folder)) + "\n", "the shell left behind is in the folder")
        // `ran` is the fake claude's own mark; anything else was made by the name.
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder) == ["ran"])
        for place in [home, projects, root] {
            #expect(!FileManager.default.fileExists(atPath: place.appending(path: "PWNED").path(percentEncoded: false)))
        }
    }

    @Test(
        "A stock zsh: claude is on the PATH only through one of the user's startup files",
        arguments: [".zshrc", ".zprofile", ".zshenv"])
    func stockZsh(_ file: String) throws {
        let folder = try project("shop")
        let before = try run(folder, shell: "/bin/zsh")
        #expect(before.contains("command not found: claude"), "the shell itself says so")
        #expect(recorded().isEmpty)
        try write(toolsOnPath, to: "home/\(file)")
        try run(folder, shell: "/bin/zsh")
        #expect(recorded().hasPrefix(try physical(folder) + "\n"))
    }

    @Test(
        "However claude ends, the user is left in a shell that works, in the folder",
        arguments: ["exit 0", "exit 1", "kill -INT $$", "kill -TERM $$"], ["/bin/zsh", "/bin/bash"])
    func shellAfterwards(_ ending: String, _ shell: String) throws {
        try write("#!/bin/sh\n\(ending)\n", to: "tools/claude", executable: true)
        try write(toolsOnPath, to: "home/.zshrc")
        try write(toolsOnPath, to: "home/.bash_profile")
        let folder = try project("shop")
        let screen = try run(folder, shell: shell)
        let stayed = try String(contentsOf: root.appending(path: "stayed"), encoding: .utf8)
        #expect(stayed == (try physical(folder)) + "\n")
        #expect(!screen.contains("Input/output error"))
    }

    @Test("A function or an alias named claude is what runs")
    func functionsAndAliases() throws {
        let folder = try project("it's a shop")
        try write(toolsOnPath + "claude() { command claude from-function; }\n", to: "home/.zshrc")
        try run(folder, shell: "/bin/zsh")
        #expect(recorded().contains("arguments:1\n"))
        try write(toolsOnPath + "alias claude='claude from alias'\n", to: "home/.bash_profile")
        try run(folder, shell: "/bin/bash")
        #expect(recorded().contains("arguments:2\n"))
    }

    @Test("A startup file that changes the folder does not win over the project")
    func startupFileMoves() throws {
        let folder = try project("shop")
        try write(toolsOnPath + "cd /\n", to: "home/.zshrc")
        try run(folder, shell: "/bin/zsh")
        #expect(recorded().hasPrefix(try physical(folder) + "\n"))
    }

    @Test("Other shells start claude in the folder too", arguments: ["/bin/bash", "/bin/sh", "/bin/ksh", "/bin/dash", "/bin/tcsh"])
    func otherShells(_ shell: String) throws {
        let folder = try project("$(touch PWNED) it's")
        let tools = root.appending(path: "tools").path(percentEncoded: false)
        try run(folder, shell: shell, environment: ["PATH": "\(tools):/usr/bin:/bin"])
        #expect(recorded().hasPrefix(try physical(folder) + "\n"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder) == ["ran"])
        let stayed = try String(contentsOf: root.appending(path: "stayed"), encoding: .utf8)
        #expect(stayed == (try physical(folder)) + "\n")
    }

    static let fish = ["/opt/homebrew/bin/fish", "/usr/local/bin/fish"].first(where: FileManager.default.isExecutableFile)

    @Test("fish gets the folder as an argument", .enabled(if: TerminalScriptTests.fish != nil))
    func fishShell() throws {
        let folder = try project("$(touch PWNED) it's")
        let tools = root.appending(path: "tools").path(percentEncoded: false)
        try run(folder, shell: try #require(Self.fish), environment: ["PATH": "\(tools):/usr/bin:/bin"])
        #expect(recorded().hasPrefix(try physical(folder) + "\n"))
    }

    @Test("Marks of another Claude Code session are not handed on; the user's own settings are")
    func sessionMarkers() throws {
        try write(toolsOnPath, to: "home/.zshrc")
        try run(
            try project("shop"), shell: "/bin/zsh",
            environment: ["CLAUDECODE": "1", "CLAUDE_CODE_SESSION_ID": "s", "CLAUDE_CODE_USE_BEDROCK": "1"])
        #expect(recorded().contains("CLAUDE_CODE_USE_BEDROCK=1"))
        #expect(!recorded().contains("CLAUDECODE="))
        #expect(!recorded().contains("CLAUDE_CODE_SESSION_ID="))
    }

    @Test("A folder that vanished at the last moment: claude does not start anywhere else")
    func vanished() throws {
        try write(toolsOnPath, to: "home/.zshrc")
        let screen = try run(projects.path(percentEncoded: false) + "/gone", shell: "/bin/zsh")
        #expect(screen.contains("No such file or directory"))
        #expect(recorded().isEmpty)
    }

    @Test("The file is the user's alone, and one nobody ran is swept away")
    func privateAndSwept() throws {
        let script = try TerminalScript.write(folder: "/shop", shell: "/bin/zsh", in: scripts)
        let mode = { (url: URL) in
            try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.posixPermissions] as? Int
        }
        #expect(try mode(script) == 0o700)
        #expect(try mode(scripts) == 0o700)
        TerminalScript.sweep(scripts)
        #expect(try mode(script) == 0o700, "a terminal may still be starting")
        TerminalScript.sweep(scripts, now: Date(timeIntervalSinceNow: 61))
        #expect(try FileManager.default.contentsOfDirectory(atPath: scripts.path(percentEncoded: false)).isEmpty)
    }

    @Test("The account's login shell is a program that can run")
    func loginShell() {
        #expect(FileManager.default.isExecutableFile(atPath: TerminalScript.loginShell()))
    }
}
