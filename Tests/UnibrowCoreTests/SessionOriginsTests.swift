import Foundation
import Testing
@testable import UnibrowCore

@Suite("Session start folders")
struct SessionOriginsTests {
    private static func payload(_ session: String, cwd: String?, transcript: String? = nil) -> HookPayload {
        var object: [String: JSONValue] = ["session_id": .string(session)]
        if let cwd { object["cwd"] = .string(cwd) }
        if let transcript { object["transcript_path"] = .string(transcript) }
        return HookPayload(raw: .object(object))
    }

    @Test("The first folder seen names the session; a later cd does not")
    func firstFolderWins() {
        var origins = SessionOrigins()
        origins.handle(.userPromptSubmit, payload: Self.payload("s1", cwd: "/Users/me/Jarvis"))
        origins.handle(.stop, payload: Self.payload("s1", cwd: "/Users/me/Jarvis/memory"))
        #expect(origins.folder(sessionID: "s1") == "/Users/me/Jarvis")
        origins.handle(.stop, payload: Self.payload("s2", cwd: nil))
        #expect(origins.folder(sessionID: "s2") == nil)
    }

    @Test("Seen only after the cd, the transcript's project folder still finds where it started")
    func transcriptFindsTheStart() {
        var origins = SessionOrigins()
        origins.handle(.stop, payload: Self.payload(
            "s1", cwd: "/Users/me/Jarvis/memory",
            transcript: "/Users/me/.claude/projects/-Users-me-Jarvis/s1.jsonl"))
        #expect(origins.folder(sessionID: "s1") == "/Users/me/Jarvis")
        // Dots and dashes in names become dashes too.
        #expect(SessionOrigins.encode("/Users/me/my.app/a-b") == "-Users-me-my-app-a-b")
        // A transcript for no ancestor: the folder seen.
        origins.handle(.stop, payload: Self.payload(
            "s2", cwd: "/Users/me/other", transcript: "/Users/me/.claude/projects/-elsewhere/s2.jsonl"))
        #expect(origins.folder(sessionID: "s2") == "/Users/me/other")
    }

    @Test("A session's folder goes with SessionEnd, and only so many sessions are kept")
    func bounded() {
        var origins = SessionOrigins()
        origins.handle(.stop, payload: Self.payload("s1", cwd: "/a"))
        origins.handle(.sessionEnd, payload: Self.payload("s1", cwd: "/a"))
        #expect(origins.folder(sessionID: "s1") == nil)
        for index in 0...SessionOrigins.maxSessions {
            origins.handle(.stop, payload: Self.payload("s\(index)", cwd: "/p\(index)"))
        }
        #expect(origins.folder(sessionID: "s0") == nil)
        #expect(origins.folder(sessionID: "s1") == "/p1")
        #expect(origins.folder(sessionID: "s\(SessionOrigins.maxSessions)") == "/p\(SessionOrigins.maxSessions)")
    }

    @Test("Every card's project name is the start folder's, else the cwd's")
    func projectNames() {
        var notice = FinishedSession(sessionID: "s", cwd: "/Users/me/Jarvis/memory")
        #expect(notice.projectName == "memory")
        notice.startFolder = "/Users/me/Jarvis"
        #expect(notice.projectName == "Jarvis")
        var alert = SessionAlert(sessionID: "s", cwd: "/Users/me/Jarvis/memory", kind: .needsInput(title: nil, message: "Hi"))
        alert.startFolder = "/Users/me/Jarvis"
        #expect(alert.projectName == "Jarvis")
        var request = PendingRequest(sessionID: "s", cwd: "/Users/me/Jarvis/memory", toolName: "Bash", toolInput: .object([:]))
        request.startFolder = "/Users/me/Jarvis"
        #expect(request.projectName == "Jarvis")
    }
}
