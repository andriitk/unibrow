import Foundation
import Testing
@testable import UnibrowCore

/// A made-up home folder with Claude Code's list file, transcripts and project folders.
private struct ProjectWorld {
    let home: String
    private let manager = FileManager.default

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "unibrow-projects-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        // The real path: the temporary folder is behind a link, and guarded places are compared after following links.
        let resolved = try #require(realpath(root.path(percentEncoded: false), nil))
        defer { free(resolved) }
        home = String(cString: resolved)
    }

    func clean() { try? manager.removeItem(atPath: home) }

    var config: ClaudeConfigFolder { ClaudeConfigFolder(settingsFile: URL(filePath: home + "/.claude/settings.json")) }

    /// `temporary`: none by default, as the test's own home is in a temporary folder.
    func places(temporary: [String] = [], mounts: [ProjectPlaces.Mount] = []) -> ProjectPlaces {
        ProjectPlaces(home: home, temporary: temporary, mounts: { mounts })
    }

    func load(_ configs: [ClaudeConfigFolder]? = nil, mounts: [ProjectPlaces.Mount] = []) -> [ClaudeProject] {
        RecentProjects(places: places(mounts: mounts)).load(configs: configs ?? [config])
    }

    @discardableResult
    func folder(_ name: String, git: Bool = false) throws -> String {
        let path = home + "/" + name
        try manager.createDirectory(atPath: path + (git ? "/.git" : ""), withIntermediateDirectories: true)
        return path
    }

    func write(_ text: String, to name: String) throws {
        let path = home + "/" + name
        try manager.createDirectory(
            atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: URL(filePath: path))
    }

    /// A session in `path`, `age` seconds ago, on `branch`, as Claude Code records it; `before` are its first lines.
    func session(
        _ path: String, age: TimeInterval, branch: String = "HEAD", config: String = ".claude", in folder: String? = nil,
        before: String = #"{"type":"mode"}"#
    ) throws {
        let folder = folder ?? path.replacing("/", with: "-")
        let name = "\(config)/projects/\(folder)/\(UUID().uuidString).jsonl"
        let line = try JSONSerialization.data(withJSONObject: ["type": "user", "cwd": path, "gitBranch": branch])
        try write(before + "\n" + String(decoding: line, as: UTF8.self) + "\n", to: name)
        try manager.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -age)], ofItemAtPath: home + "/" + name)
    }
}

@Suite("Recent projects")
struct RecentProjectsTests {
    private func names(_ projects: [ClaudeProject]) -> [String] {
        projects.map { ($0.path as NSString).lastPathComponent }
    }

    @Test("The sessions name the projects, wherever they are, the newest first; no hook was seen")
    func freshInstall() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("code/shop", git: true)
        let notes = try world.folder("notes")
        try world.folder("never-used", git: true)
        try world.session(shop, age: 300, branch: "main")
        try world.session(shop, age: 900, branch: "main")
        try world.session(notes, age: 20)
        try world.session(world.home + "/Documents/website", age: 100, branch: "feature/menu")
        try world.session(world.home, age: 1)
        let projects = world.load()
        #expect(names(projects) == ["notes", "website", "shop"], "the newest first, without the home folder")
        #expect(projects.map(\.kind) == [.folder, .repository, .repository])
    }

    @Test("No history, an empty folder, and transcripts that name no folder give no projects")
    func nothingThere() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        #expect(world.load().isEmpty)
        try world.folder(".claude/projects/-empty")
        for (index, text) in ["", "{}", "not json\n", #"{"cwd":7}"# + "\n", #"{"cwd":"relative"}"# + "\n"].enumerated() {
            try world.write(text, to: ".claude/projects/-odd\(index)/a.jsonl")
        }
        // A subagent's own transcript is no session.
        try world.write(#"{"cwd":"/Users/x/y"}"# + "\n", to: ".claude/projects/-deep/s/subagents/agent-1.jsonl")
        #expect(world.load().isEmpty)
    }

    @Test("The folder is found behind a long first line, and in an older session when the newest names none")
    func lateFolder() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("shop"), notes = try world.folder("notes")
        let long = #"{"type":"attachment","text":""# + String(repeating: "x", count: 200_000) + #""}"#
        try world.session(shop, age: 10, before: long)
        try world.session(notes, age: 50)
        try world.write(#"{"type":"mode"}"# + "\n", to: ".claude/projects/\(notes.replacing("/", with: "-"))/new.jsonl")
        #expect(names(world.load()) == ["notes", "shop"], "dated by the newest transcript")
    }

    @Test("A folder listed twice by its sessions is one project, dated by the newest")
    func samePlace() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("shop"), notes = try world.folder("notes")
        try world.session(shop, age: 500, in: "-a")
        try world.session(shop, age: 10, in: "-b")
        try world.session(notes, age: 100)
        #expect(names(world.load()) == ["shop", "notes"])
    }

    @Test("Every project is listed; folders that are gone are not")
    func goneAndComplete() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        for index in 0..<60 {
            try world.session(try world.folder("app\(index)"), age: Double(1000 + index))
            try world.session(world.home + "/missing\(index)", age: Double(index))
        }
        try world.write("text", to: "file")
        try world.session(world.home + "/file", age: 1)
        #expect(names(world.load()) == (0..<60).map { "app\($0)" })
    }

    @Test("Guarded places are never looked at: a project there is listed on its session's word")
    func guarded() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        // Nothing of these exists, and a look would say so.
        let shop = world.home + "/Documents/shop", notes = world.home + "/Desktop/notes"
        let volume = world.home + "/disk/photos"
        // A link from an open place into a guarded one.
        try FileManager.default.createSymbolicLink(
            atPath: world.home + "/work", withDestinationPath: world.home + "/documents")
        try world.session(shop, age: 1, branch: "main")
        try world.session(notes, age: 2)
        try world.session(volume, age: 3, branch: "main")
        try world.session(world.home + "/work/website", age: 4, branch: "main")
        let projects = world.load(mounts: [.init(path: world.home + "/disk", isLocal: false)])
        #expect(names(projects) == ["shop", "notes", "photos", "website"])
        #expect(projects.map(\.kind) == [.repository, .folder, .repository, .repository])
    }

    @Test("A second config folder adds its projects; a history both share is read once")
    func severalConfigs() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("shop"), website = try world.folder("website")
        try world.session(shop, age: 100)
        try world.session(website, age: 10, config: ".claude-work")
        try world.folder(".claude-linked")
        try FileManager.default.createSymbolicLink(
            atPath: world.home + "/.claude-linked/projects", withDestinationPath: world.home + "/.claude/projects")
        let configs = [".claude", ".claude-work", ".claude-linked"].map {
            ClaudeConfigFolder(settingsFile: URL(filePath: world.home + "/\($0)/settings.json"))
        }
        #expect(names(world.load(configs)) == ["website", "shop"])
    }

    @Test("Only a transcript's own shape names a config folder")
    func configFromTranscript() {
        #expect(ClaudeConfigFolder(transcriptPath: "/Users/me/.claude/projects/-a/s.jsonl")?.path == "/Users/me/.claude")
        for path in [
            "/Users/me/.claude/projects/-a/s/subagents/agent.jsonl", "/projects/-a/s.jsonl", "projects/-a/s.jsonl",
            "/Users/me/../x/projects/-a/s.jsonl", "/Users/me/.claude/projects/-a/s.txt", "",
        ] {
            #expect(ClaudeConfigFolder(transcriptPath: path) == nil, "\(path)")
        }
    }

    @Test("Home, temporary folders and Claude Code's own folders are no projects")
    func candidates() {
        let places = ProjectPlaces(home: "/Users/me/", mounts: { [] })
        #expect(places.isCandidate("/Users/me/shop"))
        #expect(places.isCandidate("/Users/me/.dotfiles"))
        #expect(places.isCandidate("/Volumes/Disk/shop"))
        for path in [
            "/", "/Users/me", "/tmp/x", "/private/tmp/x", "/private/var/folders/a/b", "/var/folders/a",
            "/Users/me/shop/.claude/worktrees/fix", "/Users/me/.claude", "shop", "", "/Users/me/a\0b",
        ] {
            #expect(!places.isCandidate(path), "\(path)")
        }
    }

    @Test("A repository is known by .git, a folder or a file, here or above, but not by the home folder's own")
    func repositories() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        try world.folder("", git: true)
        try world.folder("shop/server", git: false)
        try world.folder("shop", git: true)
        try world.folder("worktree")
        try world.write("gitdir: /elsewhere", to: "worktree/.git")
        try world.folder("notes")
        let places = world.places()
        #expect(places.look(at: world.home + "/shop") == .found(.repository))
        #expect(places.look(at: world.home + "/shop/server") == .found(.repository))
        #expect(places.look(at: world.home + "/worktree") == .found(.repository))
        #expect(places.look(at: world.home + "/notes") == .found(.folder))
        #expect(places.look(at: world.home + "/nothing") == .gone)
        #expect(places.look(at: world.home + "/worktree/.git") == .gone, "a file is no project")
    }

    @Test(
        "Only a repository with a remote on GitHub gets its mark; one kept on this host alone does not",
        arguments: [
            ("", false), ("[core]\n\tbare = false\n", false), ("[remote \"origin\"]\n\turl = git@github.com:me/shop.git\n", true),
            ("[remote \"origin\"]\n\turl = git@github.com-work:me/shop.git\n", true),
            ("[remote \"a\"]\n\turl = https://gitlab.com/me/shop.git\n", false),
            ("[remote \"a\"]\n\turl = https://gitlab.com/x.git\n[remote \"b\"]\n\turl = https://github.com/x.git\n", true),
        ])
    func otherServices(config: String, isMarked: Bool) throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("shop", git: true)
        try world.write(config, to: "shop/.git/config")
        #expect(world.places().look(at: shop) == .found(isMarked ? .repository : .folder))
    }

    @Test("A .git or a config that is a link is not followed: it may lead into a guarded folder")
    func linkedGit() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        // Following either link would find GitLab and take the mark away.
        try world.write("[remote \"a\"]\n\turl = https://gitlab.com/me/x.git\n", to: "Documents/git/config")
        try world.folder("shop")
        try world.folder("site", git: true)
        let manager = FileManager.default
        try manager.createSymbolicLink(
            atPath: world.home + "/shop/.git", withDestinationPath: world.home + "/Documents/git")
        try manager.createSymbolicLink(
            atPath: world.home + "/site/.git/config", withDestinationPath: world.home + "/Documents/git/config")
        for name in ["shop", "site"] {
            #expect(world.places().look(at: world.home + "/" + name) == .found(.repository), "\(name)")
        }
    }

    @Test("Guarded places answer without a look, whatever the case of the letters; links that loop end")
    func guardedPlaces() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let places = world.places(mounts: [
            .init(path: "/Volumes/Server", isLocal: false), .init(path: "/Volumes/Stick", isLocal: true),
        ])
        for name in ["Documents/a", "documents/a", "Desktop", "Downloads/a", "Library/Mobile Documents/a"] {
            #expect(places.look(at: world.home + "/" + name) == .notLooked, "\(name)")
        }
        #expect(places.look(at: "/System/Volumes/Data" + world.home + "/Documents/a") == .notLooked)
        #expect(places.look(at: world.home + "/Documentation") == .gone, "only the whole name is guarded")
        #expect(places.look(at: "/Volumes/Stick/a") == .notLooked)
        #expect(places.look(at: "/Volumes/Server/a") == .notLookedOnServer)
        try FileManager.default.createSymbolicLink(
            atPath: world.home + "/loop", withDestinationPath: world.home + "/loop")
        #expect(places.look(at: world.home + "/loop") == .gone)
    }

    @Test("A click looks in a guarded folder, and still never at a server")
    func clicks() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        try world.folder("Documents/shop")
        let places = world.places(mounts: [.init(path: "/Volumes/Server", isLocal: false)])
        #expect(!places.isGone(world.home + "/Documents/shop"))
        #expect(places.isGone(world.home + "/Documents/website"))
        #expect(!places.isGone("/Volumes/Server/shop"))
        #expect(places.isGone("/Volumes/Server-not-mounted/shop"))
    }

    @Test("The system's volumes are listed without the startup disk")
    func volumes() {
        let paths = ProjectPlaces.mountedVolumes().map(\.path)
        #expect(paths.contains("/dev"))
        #expect(!paths.contains("/"))
    }
}

@Suite("Project titles")
struct ProjectTitleTests {
    @Test("Folders of the same name are told apart by as much of the parent as it takes")
    func duplicates() {
        let titles = ClaudeProject.titles(
            for: [
                "/Users/me/shop", "/Users/me/work/shop", "/Users/me/a/clients/api", "/Users/me/b/clients/api",
                "/Users/me/website",
            ], home: "/Users/me")
        #expect(titles == ["shop — ~", "shop — work", "api — a/clients", "api — b/clients", "website"])
    }

    @Test("A name cannot break the line, hide or run on")
    func untrustedNames() {
        let titles = ClaudeProject.titles(
            for: ["/a/two\nlines", "/a/x\u{202E}cod", "/a/" + String(repeating: "n", count: 200), "/a/café 🙂"],
            home: "/Users/me")
        #expect(titles[0] == "two\\nlines")
        #expect(titles[1] == "x\\u{202E}cod")
        #expect(titles[2].count <= ClaudeProject.maxTitle && titles[2].contains("…"))
        #expect(titles[3] == "café 🙂")
    }
}
