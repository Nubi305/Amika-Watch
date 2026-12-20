import AmikaCore
import Foundation

/// The real-task bench's Swift harness (evals/real_tasks, docs/briefs/real-tasks.md step 1): each case through the app's
/// route (RouteMirror), with the Mac paired and with it away, on one fixed clock (R-024). RealTaskBenchTests runs it
/// with the word rules alone; MindBench's `router` with "Smarter requests" on the phone's engine (D-66002). Made-up
/// lines (D-009).
public enum RealTaskBench {
    /// Tuesday 2026-12-01 13:05 UTC, the bench's clock (evals/real_tasks/README.md).
    public static let now = Date(timeIntervalSince1970: 1_796_130_300)

    public struct Case: Decodable, Sendable {
        public init(id: String, setup: [String]?, turns: [String]) { self.id = id; self.setup = setup; self.turns = turns }
        public var id: String
        public var setup: [String]?
        public var turns: [String]
    }

    /// One turn's verdict, as score.py reads it.
    public static func verdict(_ said: String, _ got: RoutedTurn, auto: Bool, scored: Bool, clock: HandsClock) -> [String: Any] {
        var v: [String: Any] = ["routed": got.routed, "text": said, "path": got.route.path.rawValue, "actions": got.actions,
                                "details": got.details, "line": got.route.line ?? "", "auto": auto, "scored": scored,
                                "intent": got.intent?.rawValue ?? "", "need": got.need?.rawValue ?? "",
                                "gate": DeedCare.gate(said) ?? ""]
        // A read of their calendar: the span it reads (HandsCalendarAsk.read), as its day and part.
        if got.route.path == .hands, got.intent == .calendar {
            switch HandsCalendarAsk.read(SpokenForms.canon(got.handsText ?? said), clock: clock) {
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
    public static func run(_ c: Case, paired: Bool, router: ((HandsRouter.Ask) -> HandsRouter.Outcome)? = nil) -> [[String: Any]] {
        var mirror = RouteMirror(paired: paired)
        var t = now.addingTimeInterval(-2 * Double((c.setup ?? []).count))
        var out: [[String: Any]] = []
        func say(_ line: String, auto: Bool, scored: Bool) -> RoutedTurn {
            let got = mirror.route(line, now: t, router: router)
            out.append(verdict(line, got, auto: auto, scored: scored, clock: HandsClock(now: t, timeZone: TimeZone(identifier: "UTC")!)))
            t = t.addingTimeInterval(2)
            return got
        }
        for line in c.setup ?? [] {
            let got = say(line, auto: false, scored: false)
            if got.route.line?.hasPrefix("Should I cancel") == true { _ = say("yes", auto: true, scored: false) }
        }
        for (i, line) in c.turns.enumerated() {
            let got = say(line, auto: false, scored: true)
            // Only when the case ends on her question: a later turn of theirs is their own answer to it.
            guard i == c.turns.count - 1, got.route.path == .hands, got.actions.isEmpty else { continue }
            let said = got.route.line ?? ""
            if got.intent == .calendarAdd || said.hasPrefix("Should I cancel") || said.contains("Say yes") {
                _ = say("yes", auto: true, scored: true)
            }
        }
        return out
    }

    public static func cases(_ file: String) throws -> [Case] {
        let text = try String(contentsOf: URL(fileURLWithPath: file), encoding: .utf8)
        return try text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { try JSONDecoder().decode(Case.self, from: Data($0.utf8)) }
    }
}
