import Foundation
import Testing
@testable import AmikaCore

// A reviewer's replay (not part of the repo): the replay of BrainParityTests.swift, on turns gen_turns.py recorded.
/// Her memory as recorded: the turns she restored, what each recall gave, the name each kept turn told.
final class ReplayMemory: BrainMemory {
    var restored: [BrainKeptTurn]
    var recalls: [BrainRecalled] = []
    var asked: [(note: Bool, mark: Bool)] = []
    var names: [String] = []
    var care = false  // the recorded brain's own memory was in a care episode on this turn
    func inCare() -> Bool { care }

    init(restored: [BrainKeptTurn]) { self.restored = restored }

    func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled {
        asked.append((note, mark))
        return recalls.isEmpty ? BrainRecalled() : recalls.removeFirst()
    }

    func recentTurns(_ maxTurns: Int) -> [BrainKeptTurn] { restored }

    func keep(_ turn: BrainKeptTurn) -> String { names.isEmpty ? "" : names.removeFirst() }
}

/// Her model as recorded: the chunks it wrote, and the prompt it was given.
final class ReplayModel: BrainModel {
    var deltas: [String] = []
    var given: [BrainMessage] = []

    func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
        given = messages
        let deltas = self.deltas
        return AsyncThrowingStream { go in
            for delta in deltas { go.yield(delta) }
            go.finish()
        }
    }
}

private func kept(_ row: [String: Any], index: Int) -> BrainKeptTurn {
    BrainKeptTurn(turnId: "restored-\(index)", text: row["text"] as? String ?? "", reply: row["reply"] as? String ?? "",
                  raw: row["raw"] as? String ?? "", kind: row["kind"] as? String ?? "talk", sent: row["sent"] as? String)
}

private func events(_ rows: [[String: Any]]) -> [BrainEvent] {
    rows.map { row in
        switch row["event"] as? String {
        case "begin": return .begin(proactive: row["proactive"] as? Bool ?? false)
        case "surface_done": return .surface(mode: row["mode"] as? String ?? "", reply: row["reply"] as? String ?? "", tone: row["tone"] as? String ?? "")
        case "deep_done":
            let segments = (row["segments"] as? [[String: Any]] ?? []).map { BrainSegment($0["text"] as? String ?? "", $0["tone"] as? String ?? "") }
            return .deep(segments: segments, raw: row["raw"] as? String ?? "")
        case "error": return .error(row["message"] as? String ?? "")
        default: return .end
        }
    }
}

/// Where Swift and Python part, by what differs: "prompt", "history", "events", "fired", "kept", "recall-args".
struct ParityReport {
    var turns = 0
    var mismatches: [String: [String]] = [:]

    mutating func miss(_ what: String, _ detail: String) { mismatches[what, default: []].append(detail) }

    var summary: String {
        mismatches.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value.count) of \(turns)\n  " + $0.value.prefix(60).joined(separator: "\n  ") }
            .joined(separator: "\n")
    }
}

/// Runs one recorded turn; the default is the session's own turn with the recorded context line.
typealias TurnDriver = (BrainSession, _ turn: [String: Any], _ turnId: String) async throws -> BrainTurnResult

func zzReplay(file: String, sets: Set<String>? = nil, drive: TurnDriver? = nil) async throws -> ParityReport {
    let data = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: file))) as? [String: Any])
    let systems = data["systems"] as? [String] ?? []
    let examples = data["examples"] as? [String] ?? []
    var report = ParityReport()
    for conv in data["conversations"] as? [[String: Any]] ?? [] where sets?.contains(conv["set"] as? String ?? "") ?? true {
        let turns = conv["turns"] as? [[String: Any]] ?? []
        let name = "\(conv["set"] ?? "")/\(conv["id"] ?? "")"
        let persona = try BrainPersona(folder: URL(fileURLWithPath: "\((ProcessInfo.processInfo.environment["PARITY_FUZZ_REPO"] ?? FileManager.default.currentDirectoryPath))/amika-brain/amika_brain/persona"), userName: turns.first?["user_name"] as? String ?? "",
                                       city: conv["city"] as? String ?? "")
        let memory = ReplayMemory(restored: (conv["restored"] as? [[String: Any]] ?? []).enumerated().map { kept($1, index: $0) })
        let model = ReplayModel()
        var now = BrainClock(year: 2026, month: 1, day: 1)
        let session = BrainSession(persona: persona, memory: memory, model: model, maxTurns: conv["max_turns"] as? Int ?? 12) { now }
        session.exactHistory = conv["exact_history"] as? Bool ?? false
        for (index, turn) in turns.enumerated() {
            report.turns += 1
            let label = "\(name)#\(index)"
            now = try #require(BrainClock.iso(turn["now"] as? String ?? ""))
            persona.userName = turn["user_name"] as? String ?? ""
            memory.care = turn["care"] as? Bool ?? false
            let recall = turn["recall"] as? [String: Any]
            memory.recalls = [BrainRecalled(block: recall?["block"] as? String ?? "", followUp: recall?["follow_up"] as? String ?? "")]
            let before = turn["user_name"] as? String ?? "", after = turn["user_name_after"] as? String ?? ""
            memory.names = [after != before ? after : ""]
            model.deltas = turn["deltas"] as? [String] ?? []
            memory.asked = []
            let got: BrainTurnResult
            if let drive {
                got = try await drive(session, turn, "t\(index)")
            } else {
                got = await session.turn(turn["text"] as? String ?? "", context: turn["context"] as? String ?? "",
                                         proactive: turn["proactive"] as? Bool ?? false, turnId: "t\(index)")
            }
            if let recall, let asked = memory.asked.first,
               asked.note != (recall["note"] as? Bool ?? false) || asked.mark != (recall["mark"] as? Bool ?? true) {
                report.miss("recall-args", label)
            }
            // the prompt, byte for byte: her system message, her example exchanges, then the conversation and his message
            let system = turn["system"] as? Int ?? -1
            let want = (system >= 0 ? [systems[system]] : []) + examples
                + (turn["messages"] as? [[String: Any]] ?? []).map { $0["content"] as? String ?? "" }
            let roles = (turn["messages"] as? [[String: Any]] ?? []).map { $0["role"] as? String ?? "" }
            let gotRoles = Array(got.messages.dropFirst(1 + examples.count).map(\.role))
            if got.messages.map(\.content) != want || gotRoles != roles {
                let firstDiff = zip(got.messages.map(\.content), want).enumerated().first { $0.1.0 != $0.1.1 }
                report.miss("prompt", "\(label): message \(firstDiff?.offset ?? -1): \(firstDiff.map { "swift \($0.1.0.suffix(160).debugDescription) / python \($0.1.1.suffix(160).debugDescription)" } ?? "count \(got.messages.count) vs \(want.count)")")
            }
            let history = (turn["history"] as? [[String]]) ?? []
            if got.history != history { report.miss("history", "\(label): swift \(got.history.count) python \(history.count)") }
            let wantEvents = events(turn["events"] as? [[String: Any]] ?? [])
            if got.events != wantEvents {
                report.miss("events", "\(label): swift \(got.events) / python \(wantEvents)")
            }
            let fired = turn["fired"] as? [String: Int] ?? [:]
            let wantFired = BrainFired(honesty: fired["honesty"] ?? 0, crisis: fired["crisis"] ?? 0, recall: fired["recall"] ?? 0,
                                       story: fired["story"] ?? 0, canon: fired["canon"] ?? 0, day: fired["day"] ?? 0, name: fired["name"] ?? 0,
                                       deed: fired["deed"] ?? 0)
            if got.fired != wantFired { report.miss("fired", "\(label): swift \(got.fired) / python \(wantFired)") }
            let wantKept = (turn["kept"] as? [String: Any]).map { kept($0, index: index) }
            if got.kept?.text != wantKept?.text || got.kept?.reply != wantKept?.reply || got.kept?.raw != wantKept?.raw
                || got.kept?.kind != wantKept?.kind {
                report.miss("kept", "\(label): swift \(String(describing: got.kept?.raw)) / python \(String(describing: wantKept?.raw))")
            }
        }
    }
    return report
}


@Suite("ZZ parity turns") struct ZZParityTurnsTests {
    @Test func turns() async throws {
        let dir = (ProcessInfo.processInfo.environment["PARITY_FUZZ_OUT"] ?? "/tmp/parity-fuzz")
        var all = ""
        var bad = 0, turns = 0
        for name in (ProcessInfo.processInfo.environment["PARITY_TURNS"] ?? "turns_1.json").split(separator: ",") {
            let report = try await zzReplay(file: "\(dir)/\(name)")
            turns += report.turns
            bad += report.mismatches.values.map(\.count).reduce(0, +)
            all += "\(name): \(report.turns) turns\n\(report.summary)\n"
        }
        try all.write(toFile: "\(dir)/turns_report.txt", atomically: true, encoding: .utf8)
        #expect(bad == 0, "\(bad) mismatches in \(turns) turns")
    }
}
