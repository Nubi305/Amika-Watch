import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

/// The real-task bench's Swift port (evals/real_tasks, docs/briefs/real-tasks.md step 1): each case through the app's
/// route (RouteMirror: MacNeed.of, TurnAnswerer, Hands.reply), with the Mac paired and with it away, on one fixed
/// clock (R-024). With REAL_TASKS_OUT set, every case's verdicts are written there for evals/real_tasks/score.py;
/// without it, only the smoke test below runs. Made-up lines (D-009).
@Suite struct RealTaskBenchTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    /// Tuesday 2026-12-01 13:05 UTC, the bench's clock (evals/real_tasks/README.md).
    static let now = Date(timeIntervalSince1970: 1_796_130_300)

    struct Case: Decodable {
        var id: String
        var setup: [String]?
        var turns: [String]
    }

    /// One turn's verdict, as score.py reads it.
    static func verdict(_ said: String, _ got: RoutedTurn, auto: Bool, scored: Bool, clock: HandsClock) -> [String: Any] {
        var v: [String: Any] = ["text": said, "path": got.route.path.rawValue, "actions": got.actions,
                                "details": got.details, "line": got.route.line ?? "", "auto": auto, "scored": scored,
                                "intent": got.intent?.rawValue ?? "", "need": got.need?.rawValue ?? "",
                                "gate": DeedCare.gate(said) ?? ""]
        // A read of their calendar: the span it reads (HandsCalendarAsk.read), as its day and part.
        if got.route.path == .hands, got.intent == .calendar {
            // ask-right step 5: the span is read from the order the hands read it as (Hands.said), as Hands.made does:
            // "what does my day look like" is read as today's, and the words as said name no day.
            switch HandsCalendarAsk.read(SpokenForms.canon(Hands.said(SpokenForms.oneSpace(got.handsText ?? said)).text), clock: clock) {
            case .scope(let s)?:
                let cal = Calendar(identifier: .gregorian)
                var utc = cal
                utc.timeZone = TimeZone(identifier: "UTC")!
                let day = utc.dateComponents([.day], from: utc.startOfDay(for: clock.now), to: utc.startOfDay(for: s.start)).day ?? 0
                let hours = s.end.timeIntervalSince(s.start) / 3600
                let hour = utc.component(.hour, from: s.start), minute = utc.component(.minute, from: s.start)
                v["calendar"] = ["day": String(day), "label": s.label, "free": String(s.free),
                                 "hour": hours <= 1.01 ? String(format: "%02d:%02d", hour, minute) : "",
                                 "part": ["morning", "afternoon", "evening", "tonight"].first { s.label.contains($0) }.map { $0 == "tonight" ? "evening" : $0 } ?? ""]
            case .unclear?: v["calendar"] = ["unclear": "true"]
            case nil: v["calendar"] = ["day": "", "label": "next 24 hours"]
            }
        }
        return v
    }

    /// A case's turns on a fresh route: setup turns first (not scored), 2 s apart. She asks a read-back before a
    /// calendar add, and a confirm before cancelling several or clearing a list: when a case ends on that question,
    /// the bench says "yes" (marked auto), as the person would, so what she would do is seen.
    /// `names` (ask-right): per scored turn, the action her mind named for it ("" for none), as HandsMoreWays reads it.
    static func run(_ c: Case, paired: Bool, names: [String] = []) -> [[String: Any]] {
        var mirror = RouteMirror(paired: paired)
        var t = now.addingTimeInterval(-2 * Double((c.setup ?? []).count))
        var out: [[String: Any]] = []
        func say(_ line: String, auto: Bool, scored: Bool, named: HandsIntent? = nil) -> RoutedTurn {
            let got = mirror.route(line, now: t, named: named)
            out.append(verdict(line, got, auto: auto, scored: scored, clock: HandsClock(now: t, timeZone: TimeZone(identifier: "UTC")!)))
            t = t.addingTimeInterval(2)
            return got
        }
        for line in c.setup ?? [] {
            let got = say(line, auto: false, scored: false)
            if got.route.line?.hasPrefix("Should I cancel") == true { _ = say("yes", auto: true, scored: false) }
        }
        for (i, line) in c.turns.enumerated() {
            let got = say(line, auto: false, scored: true, named: i < names.count ? HandsIntent(rawValue: names[i]) : nil)
            // Only when the case ends on her question: a later turn of theirs is their own answer to it.
            guard i == c.turns.count - 1, got.route.path == .hands, got.actions.isEmpty else { continue }
            let said = got.route.line ?? ""
            if got.intent == .calendarAdd || said.hasPrefix("Should I cancel") || said.contains("Say yes") {
                _ = say("yes", auto: true, scored: true)
            }
        }
        return out
    }

    static func cases(_ file: String) throws -> [Case] {
        let text = try String(contentsOf: root.appendingPathComponent("evals/real_tasks/\(file)"), encoding: .utf8)
        return try text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { try JSONDecoder().decode(Case.self, from: Data($0.utf8)) }
    }

    @Test func writesTheVerdictsWhenAsked() throws {
        guard let path = ProcessInfo.processInfo.environment["REAL_TASKS_OUT"], !path.isEmpty else { return }
        let sets = (ProcessInfo.processInfo.environment["REAL_TASKS_SETS"] ?? "cases_dev.jsonl").split(separator: ",").map(String.init)
        // REAL_TASKS_NAMES (ask-right): a JSON file, case id -> the action named per turn ("" for none).
        let names = try ProcessInfo.processInfo.environment["REAL_TASKS_NAMES"].map {
            try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: URL(fileURLWithPath: $0)))
        } ?? [:]
        var all: [String: Any] = [:]
        for file in sets {
            for c in try Self.cases(file) {
                let named = names[c.id] ?? []
                all[c.id] = ["unpaired": Self.run(c, paired: false, names: named), "paired": Self.run(c, paired: true, names: named)]
            }
        }
        let data = try JSONSerialization.data(withJSONObject: all, options: [.sortedKeys])
        try data.write(to: URL(fileURLWithPath: path))
    }

    /// ask-right: the question her mind would be asked for each turn of each case (HandsMoreWays.ask; null where no
    /// action has a cue word: no call), written for evals/ask_right/run_name.py, which asks her model.
    @Test func writesTheAsksWhenAsked() throws {
        guard let path = ProcessInfo.processInfo.environment["ASK_RIGHT_ASKS"], !path.isEmpty else { return }
        let sets = (ProcessInfo.processInfo.environment["REAL_TASKS_SETS"] ?? "cases_dev.jsonl").split(separator: ",").map(String.init)
        var all: [String: Any] = [:]
        for file in sets {
            for c in try Self.cases(file) {
                all[c.id] = c.turns.map { turn -> Any in
                    guard let ask = HandsMoreWays.ask(turn) else { return NSNull() }
                    return ["messages": ask.messages.map { ["role": $0.role, "content": $0.content] },
                            "grammar": ask.sampling.grammar ?? "", "max_tokens": ask.sampling.maxTokens,
                            "among": ask.among.map(\.rawValue)] as [String: Any]
                }
            }
        }
        try JSONSerialization.data(withJSONObject: all, options: [.sortedKeys]).write(to: URL(fileURLWithPath: path))
    }

    /// The harness itself, on made-up lines: an alarm's follow-up books it, and a talk line books nothing.
    @Test func theHarnessReadsAFollowUpAndTalk() {
        let alarm = Self.run(Case(id: "s1", setup: [], turns: ["set an alarm", "for 7am"]), paired: false)
        let booked = alarm.flatMap { $0["details"] as? [[String: String]] ?? [] }.compactMap { $0["at"] }
        #expect(booked == ["2026-12-02 07:00"], "\(alarm)")
        let talk = Self.run(Case(id: "s2", setup: nil, turns: ["my alarm didn't go off this morning"]), paired: false)
        #expect(talk.allSatisfy { ($0["actions"] as? [String])?.isEmpty == true }, "\(talk)")
    }
}
