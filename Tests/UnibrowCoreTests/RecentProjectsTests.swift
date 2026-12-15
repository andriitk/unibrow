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

    func reader(mounts: [ProjectPlaces.Mount] = []) -> RecentProjects {
        RecentProjects(home: home, places: places(mounts: mounts))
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

    func list(_ projects: [String: [String: Any]], in file: String = ".claude.json") throws {
        let data = try JSONSerialization.data(
            withJSONObject: ["projects": projects, "oauthAccount": ["name": "x"], "numStartups": 3])
        try write(String(decoding: data, as: UTF8.self), to: file)
    }

    /// A session in `path`, `age` seconds ago, on `branch` as Claude Code records it.
    func session(_ path: String, age: TimeInterval, branch: String = "HEAD", config: String = ".claude") throws {
        let name = "\(config)/projects/\(RecentProjects.encode(path))/\(UUID().uuidString).jsonl"
        try write(#"{"type":"mode"}"# + "\n" + #"{"type":"user","gitBranch":"\#(branch)"}"# + "\n", to: name)
        try manager.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -age)], ofItemAtPath: home + "/" + name)
    }
}

@Suite("Recent projects")
struct RecentProjectsTests {
    private func names(_ projects: [ClaudeProject]) -> [String] {
        projects.map { ($0.path as NSString).lastPathComponent }
    }

    @Test("A fresh install of the app lists the projects at once: one list file, no hook seen")
    func freshInstall() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("code/shop", git: true)
        let notes = try world.folder("notes")
        let website = world.home + "/Documents/website"
        try world.list([shop: [:], notes: [:], website: [:], world.home: [:]])
        try world.session(shop, age: 300, branch: "main")
        try world.session(notes, age: 20)
        try world.session(website, age: 100, branch: "feature/menu")
        let projects = await world.reader().load(configs: [world.config])
        #expect(names(projects) == ["notes", "website", "shop"], "the newest first, without the home folder")
        #expect(projects.map(\.kind) == [.folder, .repository, .repository])
    }

    @Test("No list file, an empty one, and a list without projects give no projects")
    func nothingThere() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let reader = world.reader()
        #expect(await reader.load(configs: [world.config]).isEmpty)
        for text in ["", "{}", #"{"projects":null}"#, #"{"projects":{}}"#, #"{"projects":[1]}"#] {
            try world.write(text, to: ".claude.json")
            #expect(await reader.load(configs: [world.config]).isEmpty, "\(text)")
        }
    }

    @Test("A list caught half-written keeps what was read before")
    func halfWritten() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("shop"), website = try world.folder("website")
        let reader = world.reader()
        try world.list([shop: [:]])
        #expect(await names(reader.load(configs: [world.config])) == ["shop"])
        try world.write(#"{"projects":{"/Users/me/sh"#, to: ".claude.json")
        #expect(await names(reader.load(configs: [world.config])) == ["shop"])
        try world.list([website: [:]])
        #expect(await names(reader.load(configs: [world.config])) == ["website"])
    }

    @Test("Without a transcript the recorded start decides the order; entries of an unknown shape still count")
    func orderWithoutTranscripts() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let old = try world.folder("old"), new = try world.folder("new"), odd = try world.folder("odd")
        try world.list([
            old: ["lastStartTime": 1_700_000_000_000], new: ["lastStartTime": 1_800_000_000_000],
            odd: ["lastStartTime": "yesterday"],
        ])
        let projects = await world.reader().load(configs: [world.config])
        #expect(names(projects) == ["new", "old", "odd"])
        #expect(projects.first?.lastUsed == Date(timeIntervalSince1970: 1_800_000_000))
    }

    @Test("Every project is listed; folders that are gone are not")
    func goneAndComplete() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        var listed: [String: [String: Any]] = [:]
        for index in 0..<60 {
            let path = try world.folder("app\(index)")
            listed[path] = [:]
            try world.session(path, age: Double(1000 + index))
            let missing = world.home + "/missing\(index)"
            listed[missing] = [:]
            try world.session(missing, age: Double(index))
        }
        try world.write("text", to: "file")
        listed[world.home + "/file"] = ["lastStartTime": 4_000_000_000_000]
        try world.list(listed)
        let projects = await world.reader().load(configs: [world.config])
        #expect(names(projects) == (0..<60).map { "app\($0)" })
    }

    @Test("Guarded places are never looked at: a project there is listed on Claude Code's word")
    func guarded() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        // Nothing of these exists, and a look would say so.
        let shop = world.home + "/Documents/shop", notes = world.home + "/Desktop/notes"
        let stale = world.home + "/Documents/stale", volume = world.home + "/disk/photos"
        // A link from an open place into a guarded one.
        try FileManager.default.createSymbolicLink(
            atPath: world.home + "/work", withDestinationPath: world.home + "/documents")
        let linked = world.home + "/work/website"
        try world.list([shop: [:], notes: [:], stale: ["lastStartTime": 1_700_000_000_000], volume: [:], linked: [:]])
        try world.session(shop, age: 1, branch: "main")
        try world.session(notes, age: 2)
        try world.session(volume, age: 3, branch: "main")
        try world.session(linked, age: 4, branch: "main")
        let projects = await world.reader(mounts: [.init(path: world.home + "/disk", isLocal: false)])
            .load(configs: [world.config])
        #expect(names(projects) == ["shop", "notes", "photos", "website", "stale"])
        #expect(projects.map(\.kind) == [.repository, .folder, .repository, .repository, .folder])
    }

    @Test("A second config folder adds its projects; a history both share is counted once")
    func severalConfigs() async throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        let shop = try world.folder("shop"), website = try world.folder("website")
        try world.list([shop: [:]])
        try world.list([shop: [:], website: [:]], in: ".claude-other/.claude.json")
        try world.session(shop, age: 50)
        try world.session(website, age: 10)
        try FileManager.default.createSymbolicLink(
            atPath: world.home + "/.claude-other/projects", withDestinationPath: world.home + "/.claude/projects")
        let other = try #require(
            ClaudeConfigFolder(transcriptPath: world.home + "/.claude-other/projects/-x/session.jsonl"))
        let projects = await world.reader().load(configs: [world.config, other])
        #expect(names(projects) == ["website", "shop"])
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

    @Test("Claude Code's folder name: one dash per UTF-16 unit that is no ASCII letter or digit")
    func encoding() {
        #expect(RecentProjects.encode("/Users/me/my.app") == "-Users-me-my-app")
        #expect(RecentProjects.encode("/a/é🙂b") == "-a----b")
    }

    @Test("A message that mentions the branch field is not taken for it")
    func branchInText() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        try world.write(#"{"text":"say \"gitBranch\":\"main\"","gitBranch":"HEAD"}"#, to: "a.jsonl")
        try world.write(#"{"gitBranch":""}"#, to: "b.jsonl")
        try world.write(#"{"gitBranch":"main"}"#, to: "c.jsonl")
        let found = ["a", "b", "c"].map { RecentProjects.recordsBranch(URL(filePath: "\(world.home)/\($0).jsonl")) }
        #expect(found == [false, false, true])
    }
}

@Suite("Where a project may be")
struct ProjectPlacesTests {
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
        "A repository whose remotes are all on another service does not get GitHub's mark",
        arguments: [
            ("", true), ("[remote \"origin\"]\n\turl = git@github.com:me/shop.git\n", true),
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

    @Test("Only a click opens a guarded folder, and only the one it is in; Library and servers never")
    func openedPlaces() throws {
        let world = try ProjectWorld()
        defer { world.clean() }
        for name in ["Documents/shop", "Desktop/notes", "Library/x", "code"] { try world.folder(name) }
        let places = world.places(mounts: [.init(path: "/Volumes/Server", isLocal: false)])
        #expect(places.openedPlace(world.home + "/Documents/shop") == "Documents")
        for path in ["/Library/x", "/code", "/Documents/missing"] { #expect(places.openedPlace(world.home + path) == nil) }
        #expect(places.openedPlace("/Volumes/Server/shop") == nil)
        let opened = places.opening(["Documents"])
        #expect(opened.look(at: world.home + "/Documents/shop") == .found(.folder))
        #expect(opened.look(at: world.home + "/Documents/missing") == .gone)
        #expect(opened.look(at: world.home + "/Desktop/notes") == .notLooked)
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
