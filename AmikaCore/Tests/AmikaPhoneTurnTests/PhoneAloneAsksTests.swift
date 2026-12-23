import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

/// her-skills: 40 made-up asks for what the iPhone does with no Mac (evals/phone_alone, sealed before the code that
/// answers the new ones), each through the app's route (RouteMirror) with no Mac ever paired, on one fixed clock
/// (R-024): Tuesday 2026-12-01 13:05 UTC. An ask counts only when all of it is right: what was done, to what, at what
/// time; a talk line only when the hands do nothing. With PHONE_ALONE_OUT set, each verdict is written there.
@Suite struct PhoneAloneAsksTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let now = Date(timeIntervalSince1970: 1_796_130_300)

    struct Ask: Decodable {
        var id: String
        var setup: [String]?
        var turns: [String]
        var actions: [String]?
        var detail: [String: String]?
        var intent: String?
        var says: String?
        var talk: Bool?
    }

    struct Week: CalendarEventSource {
        var access: CalendarAccess { .granted }
        static func at(_ day: Int, _ hour: Int, _ minute: Int, minutes: Int, _ title: String) -> CalendarEvent {
            let midnight = 1_796_130_300.0 - 13 * 3600 - 5 * 60
            let start = Date(timeIntervalSince1970: midnight + Double(day * 86_400 + hour * 3600 + minute * 60))
            return CalendarEvent(title: title, start: start, end: start.addingTimeInterval(Double(minutes * 60)))
        }
        let all = [at(0, 18, 0, minutes: 60, "Gym"), at(1, 9, 30, minutes: 15, "Standup"), at(1, 15, 0, minutes: 60, "Dentist"),
                   at(2, 10, 0, minutes: 60, "Team sync"), at(2, 19, 0, minutes: 120, "Dinner with Priya"),
                   at(3, 12, 30, minutes: 60, "Lunch with Sam"), at(4, 11, 0, minutes: 45, "Haircut")]
        func events(from start: Date, to end: Date) -> [CalendarEvent] { all.filter { $0.ends > start && $0.start < end } }
    }

    static func run(_ ask: Ask) -> (right: Bool, saw: String) {
        var mirror = RouteMirror(paired: false)
        var t = now.addingTimeInterval(-2 * Double((ask.setup ?? []).count))
        for line in ask.setup ?? [] { _ = mirror.route(line, now: t, calendar: Week()); t = t.addingTimeInterval(2) }
        var got: [RoutedTurn] = []
        for line in ask.turns { got.append(mirror.route(line, now: t, calendar: Week())); t = t.addingTimeInterval(2) }
        let actions = got.flatMap(\.actions), details = got.flatMap(\.details)
        let line = got.first?.route.line ?? ""
        let saw = "\(got.map(\.route.path.rawValue)) intent=\(got.first?.intent?.rawValue ?? "-") actions=\(actions) details=\(details) line=\(line)"
        if ask.talk == true { return (actions.isEmpty && got.allSatisfy { $0.route.path != .hands }, saw) }
        // Anything that changes something out of the phone's own list waits for the yes: nothing on the first turn.
        if ask.turns.count > 1, got.first?.actions.isEmpty != true { return (false, saw) }
        if let want = ask.actions, actions != want { return (false, saw) }
        if let want = ask.intent, got.first?.intent?.rawValue != want || got.first?.route.path != .hands { return (false, saw) }
        if let want = ask.says, !line.lowercased().contains(want.lowercased()) { return (false, saw) }
        if let want = ask.detail, !want.allSatisfy({ k, v in details.contains { $0[k]?.lowercased() == v.lowercased() } }) { return (false, saw) }
        return (true, saw)
    }

    @Test func theAsksAreScored() throws {
        let text = try String(contentsOf: Self.root.appendingPathComponent("evals/phone_alone/asks_40.jsonl"), encoding: .utf8)
        let asks = try text.split(separator: "\n").map { try JSONDecoder().decode(Ask.self, from: Data($0.utf8)) }
        #expect(asks.count == 40)
        let results = asks.map { ($0, Self.run($0)) }
        let right = results.filter(\.1.right).count
        if let path = ProcessInfo.processInfo.environment["PHONE_ALONE_OUT"], !path.isEmpty {
            let lines = results.map { "\($0.1.right ? "right" : "WRONG") \($0.0.id) \($0.0.turns) \($0.1.saw)" } + ["\(right) of \(asks.count)"]
            try lines.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
        }
        #expect(right >= 39, "\(results.filter { !$0.1.right }.map { $0.0.id })")
        // Talk is never taken for an order, whatever the count.
        for (ask, result) in results where ask.talk == true { #expect(result.right, "\(ask.id): \(result.saw)") }
    }
}
