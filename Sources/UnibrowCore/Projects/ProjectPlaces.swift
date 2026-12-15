import Darwin
import Foundation

/// Looks at a project folder without ever making macOS ask the user for access, and without waiting for a server.
///
/// macOS guards Desktop, Documents, Downloads, iCloud Drive and other volumes: an app that touches them may bring up
/// "would like to access files in your Documents folder", and a volume whose server is gone can block for minutes.
/// Opening a menu must do neither. So a path is followed one component at a time, links included, and the walk stops
/// *before* a guarded place: nothing in there is looked at, not even whether it exists.
public struct ProjectPlaces: Sendable {
    /// A mounted volume other than the startup disk.
    public struct Mount: Sendable, Equatable {
        public var path: String
        public var isLocal: Bool

        public init(path: String, isLocal: Bool) {
            self.path = path
            self.isLocal = isLocal
        }
    }

    public enum Look: Sendable, Equatable {
        case found(ClaudeProject.Kind)
        case gone
        /// In a guarded place (or not readable): not looked at.
        case notLooked
        /// On a volume that a server provides: not looked at, and asking could block.
        case notLookedOnServer
    }

    /// Folders whose contents come and go by themselves: not projects to come back to.
    public static let standardTemporary = ["/tmp", "/private/tmp", "/var", "/private/var"]

    private let home: String
    private let temporary: [String]
    /// Guarded folders of the home folder that macOS let this app read, after a click (``openedPlace(_:)``).
    private let opened: Set<String>
    private let mounts: @Sendable () -> [Mount]

    /// - Parameters:
    ///   - home: the user's home folder.
    ///   - opened: the guarded folders that may be looked at like any other, by name (`Documents`).
    public init(
        home: String, temporary: [String] = ProjectPlaces.standardTemporary, opened: Set<String> = [],
        mounts: @escaping @Sendable () -> [Mount] = { ProjectPlaces.mountedVolumes() }
    ) {
        self.home = home.count > 1 && home.hasSuffix("/") ? String(home.dropLast()) : home
        self.temporary = temporary
        self.opened = opened
        self.mounts = mounts
    }

    /// The same places, with these guarded folders open.
    public func opening(_ opened: Set<String>) -> ProjectPlaces {
        ProjectPlaces(home: home, temporary: temporary, opened: opened, mounts: mounts)
    }

    /// Whether `path` can be a project in the list at all, by its name alone. Left out: the home folder and `/` (a
    /// `claude` started in a fresh terminal, not a project), temporary folders, and Claude Code's own folders, where
    /// it also keeps the worktrees it makes (`<project>/.claude/worktrees/…`).
    public func isCandidate(_ path: String) -> Bool {
        guard path.hasPrefix("/"), path != "/", path != home, !path.contains("\0") else { return false }
        guard !temporary.contains(where: { Self.isInside(path, $0) }) else { return false }
        return !path.split(separator: "/").contains(".claude")
    }

    /// Whether the folder is there and is a repository, as far as that can be told silently.
    public func look(at path: String) -> Look {
        let mounts = mounts()
        var pending = Array(path.split(separator: "/").map(String.init).reversed())
        var resolved: [String] = []
        var links = 0
        var mode: mode_t = 0
        while let part = pending.popLast() {
            if part == "." { continue }
            if part == ".." {
                _ = resolved.popLast()
                continue
            }
            resolved.append(part)
            let current = "/" + resolved.joined(separator: "/")
            if let guarded = guardedLook(current, mounts) { return guarded }
            var status = stat()
            guard lstat(current, &status) == 0 else {
                return errno == ENOENT || errno == ENOTDIR ? .gone : .notLooked
            }
            mode = status.st_mode & S_IFMT
            guard mode == S_IFLNK else { continue }
            links += 1
            guard links <= 32, let target = Self.linkTarget(current) else { return .gone }
            if target.hasPrefix("/") { resolved = [] } else { resolved.removeLast() }
            pending += target.split(separator: "/").map(String.init).reversed()
        }
        guard mode == S_IFDIR else { return .gone }
        return .found(isInRepository(resolved) ? .repository : .folder)
    }

    /// Whether the folder is gone, for a click on it: the user asked for this one folder, so a guarded place is
    /// looked at. A server's volume still is not: the terminal then waits for it, not the app.
    public func isGone(_ path: String) -> Bool {
        switch look(at: path) {
        case .found, .notLookedOnServer: return false
        case .gone: return true
        case .notLooked:
            var status = stat()
            if stat(path, &status) == 0 { return status.st_mode & S_IFMT != S_IFDIR }
            return errno == ENOENT || errno == ENOTDIR
        }
    }

    /// The guarded folder `path` is in, if macOS lets this app read there. Asks macOS, which may ask the user, so only
    /// after a click on that project: from then on the list knows which folders there exist and which are
    /// repositories. `Library` is never opened: a cloud folder can make a look wait for a download.
    public func openedPlace(_ path: String) -> String? {
        guard look(at: path) == .notLooked,
              let name = Self.guardedNames.first(where: { $0 != "Library" && Self.isInside(path, home + "/" + $0) }),
              let folder = opendir(path)
        else { return nil }
        closedir(folder)
        return name
    }

    /// `.git` here or in a folder above, a file (worktree, submodule) as good as a folder. The search stops below
    /// the home folder: a home kept in git for its dotfiles does not make every folder in it a repository.
    private func isInRepository(_ folder: [String]) -> Bool {
        var folder = folder
        while !folder.isEmpty {
            let current = "/" + folder.joined(separator: "/")
            if Self.same(current, home) { return false }
            var status = stat()
            if lstat(current + "/.git", &status) == 0 {
                // A `.git` that is a link is not followed: it may lead into a guarded place.
                guard status.st_mode & S_IFMT == S_IFDIR else { return true }
                return !Self.isKeptElsewhere(current + "/.git/config")
            }
            folder.removeLast()
        }
        return false
    }

    /// Whether the repository's remotes are all on another service than GitHub: the list marks a repository with
    /// GitHub's sign. No remote, or a file that cannot be read (a worktree has none here), says nothing against it.
    private static func isKeptElsewhere(_ config: String) -> Bool {
        var status = stat()
        // `SF_DATALESS`: the file is in the cloud only, and reading it would wait for the download. Links are not
        // followed, and what was checked is what is read.
        let file = open(config, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard file >= 0 else { return false }
        let handle = FileHandle(fileDescriptor: file, closeOnDealloc: true)
        guard fstat(file, &status) == 0, status.st_mode & S_IFMT == S_IFREG,
              status.st_flags & UInt32(SF_DATALESS) == 0, let data = try? handle.read(upToCount: 256 * 1024)
        else { return false }
        let text = String(decoding: data, as: UTF8.self)
        let remotes = text.split(whereSeparator: \.isNewline).compactMap { line -> Substring? in
            let parts = line.split(separator: "=", maxSplits: 1)
            return parts.count == 2 && parts[0].trimmingCharacters(in: .whitespaces) == "url" ? parts[1] : nil
        }
        // Also `git@github.com-work:…` (an SSH alias) and a company's own `github.example.com`.
        return !remotes.isEmpty && !remotes.contains { $0.lowercased().contains("github") }
    }

    /// Names in the home folder behind a macOS permission. `Library` holds iCloud Drive, cloud storage and other
    /// apps' data.
    private static let guardedNames = [
        "Desktop", "Documents", "Downloads", "Library", "Movies", "Music", "Pictures",
    ]

    private func guardedLook(_ path: String, _ mounts: [Mount]) -> Look? {
        // The startup disk's data volume, by its other name.
        let data = "/System/Volumes/Data"
        let path = path.hasPrefix(data + "/") ? String(path.dropFirst(data.count)) : path
        if let mount = mounts.first(where: { Self.isInside(path, $0.path) || Self.isInside(data + path, $0.path) }) {
            return mount.isLocal ? .notLooked : .notLookedOnServer
        }
        return Self.guardedNames.contains { !opened.contains($0) && Self.isInside(path, home + "/" + $0) }
            ? .notLooked : nil
    }

    private static func same(_ a: String, _ b: String) -> Bool { a.lowercased() == b.lowercased() }

    /// `path` is `folder` or in it. Letter case is ignored, as the startup disk does.
    private static func isInside(_ path: String, _ folder: String) -> Bool {
        let path = path.lowercased(), folder = folder.lowercased()
        return path == folder || path.hasPrefix(folder + "/")
    }

    private static func linkTarget(_ path: String) -> String? {
        var buffer = [UInt8](repeating: 0, count: Int(PATH_MAX))
        let count = buffer.withUnsafeMutableBytes { raw in
            raw.baseAddress.map { readlink(path, $0.assumingMemoryBound(to: CChar.self), raw.count) } ?? -1
        }
        return count > 0 ? String(decoding: buffer.prefix(count), as: UTF8.self) : nil
    }

    /// The system's table of mounted volumes, without the startup disk. `MNT_NOWAIT`: what the kernel knows, no
    /// server is asked.
    public static func mountedVolumes() -> [Mount] {
        let expected = getfsstat(nil, 0, MNT_NOWAIT)
        guard expected > 0 else { return [] }
        var table = Array(repeating: statfs(), count: Int(expected) + 8)
        let count = getfsstat(&table, Int32(table.count * MemoryLayout<statfs>.stride), MNT_NOWAIT)
        guard count > 0 else { return [] }
        return table.prefix(Int(count)).compactMap { entry in
            let path = withUnsafeBytes(of: entry.f_mntonname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            guard path != "/", path != "/System/Volumes/Data" else { return nil }
            return Mount(path: path, isLocal: entry.f_flags & UInt32(MNT_LOCAL) != 0)
        }
    }
}
