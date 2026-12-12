import Foundation
import Testing
@testable import UnibrowCore

@Suite("Claude Code's subagent records")
struct SubagentMetaTests {
    @Test("The record sits next to the session's transcript, also when the hook ran inside the subagent")
    func paths() {
        #expect(SubagentMeta.url(transcriptPath: "/x/projects/-p/s1.jsonl", agentID: "a1")?.path
            == "/x/projects/-p/s1/subagents/agent-a1.meta.json")
        #expect(SubagentMeta.url(transcriptPath: "/x/projects/-p/s1/subagents/agent-a0.jsonl", agentID: "a1")?.path
            == "/x/projects/-p/s1/subagents/agent-a1.meta.json")
        #expect(SubagentMeta.url(transcriptPath: "/x/s1.jsonl", agentID: "../../etc") == nil)
        #expect(SubagentMeta.url(transcriptPath: "/x/s1.jsonl", agentID: "") == nil)
        #expect(SubagentMeta.url(transcriptPath: "/x/s1.txt", agentID: "a1") == nil)
    }

    @Test("Reads the type and task; a missing, broken or oversized record gives nothing")
    func read() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ubi-meta-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appending(path: "s1/subagents"), withIntermediateDirectories: true)
        let transcript = folder.appending(path: "s1.jsonl").path
        func write(_ id: String, _ text: String) throws {
            try Data(text.utf8).write(to: folder.appending(path: "s1/subagents/agent-\(id).meta.json"))
        }
        try write("ok", #"{"agentType":"designer","description":"Notch states audit"}"#)
        try write("bad", "not json")
        try write("big", #"{"description":""# + String(repeating: "x", count: SubagentMeta.maxBytes) + #""}"#)
        let ok = SubagentMeta.read(transcriptPath: transcript, agentID: "ok")
        #expect(ok?.type == "designer" && ok?.description == "Notch states audit")
        #expect(SubagentMeta.read(transcriptPath: transcript, agentID: "bad") == nil)
        #expect(SubagentMeta.read(transcriptPath: transcript, agentID: "big") == nil)
        #expect(SubagentMeta.read(transcriptPath: transcript, agentID: "none") == nil)
    }

    @Test("What is learned of an unseen agent names its card and its row; what the hooks told stays")
    func learn() {
        var agents = RunningSubagents()
        let first = agents.learn(sessionID: "s1", agentID: "a1", type: "designer", description: "Site, round 4")
        #expect(first)
        #expect(agents.label(sessionID: "s1", agentID: "a1", agentType: "designer")?.description == "Site, round 4")
        let again = agents.learn(sessionID: "s1", agentID: "a1", type: "designer", description: "Site, round 4")
        #expect(!again)
    }
}
