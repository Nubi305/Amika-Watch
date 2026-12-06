import Foundation
import Testing
@testable import AmikaCore

// Round 30b (the lead, 33-6): after "Which one should I cancel?", an answer that picks two, or all, cancelled them on
// that turn, 6 of 6 in the blind round. One rule now, in one place (HandsTimer.cancelled): more than one is never
// cancelled on the turn that picks them; she names each and asks, and only his yes (HandsAfter.reply(confirmed:))
// cancels them. Made-up bookings and answers.

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)  // Tue 2026-12-01 13:05

private func alarm(_ id: String, _ days: Int, _ hour: Int, _ minute: Int = 0, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .alarm, fireAt: tue.wall(daysAhead: days, hour: hour, minute: minute)!.timeIntervalSince1970,
                 text: name ?? "Alarm", name: name)
}
private func timer(_ id: String, minutes: Int, name: String? = nil) -> HandsBooking {
    HandsBooking(id: id, kind: .timer, fireAt: tue.now.timeIntervalSince1970 + Double(minutes * 60), text: "Your timer is done.", name: name)
}

/// The app's two turns (PhoneHands.line): the order, then his answer to "Which one should I cancel?".
private func pick(_ items: [HandsBooking], ask: String, answer: String) -> (reply: HandsReply?, cancelled: [String]) {
    var l = HandsLedger()
    for b in items { l.add(b, now: tue.now) }
    var slot = HandsSlot()
    slot.began()
    guard let first = slot.turn(ask, now: tue.now),
          let asked = Hands.reply(to: first.text, intent: first.intent, clock: tue, ledger: l, id: "a", among: first.among),
          let kind = asked.asksWhich else { return (nil, []) }
    slot.askedWhich(kind, among: asked.listed, now: tue.now)
    slot.began()
    guard let next = slot.turn(answer, now: tue.now.addingTimeInterval(6)) else { return (nil, []) }
    let reply = Hands.reply(to: next.text, intent: next.intent, clock: tue, ledger: l, id: "b", among: next.among)
    var ids: [String] = []
    for action in reply?.actions ?? [] { if case .cancel(let b) = action { ids += b.map(\.id) } }
    return (reply, ids)
}

private let runs = [alarm("r1", 1, 6, name: "run"), alarm("r2", 2, 6, name: "run"), alarm("n9", 0, 21)]
private let three = [alarm("g", 6, 6, name: "gym"), alarm("w", 7, 7, 30, name: "work"), alarm("f", 1, 5, name: "flight")]
private let teas = [timer("p", minutes: 8, name: "pasta"), timer("t", minutes: 12, name: "tea"), timer("q", minutes: 30, name: "rice")]

@Suite("Hands round 30b: more than one picked after 'Which one' is confirmed first")
struct HandsRound30bTests {
    static let cases: [([HandsBooking], String, String, Set<String>)] = [
        (runs, "turn off the run alarm", "both", ["r1", "r2"]),
        (runs, "turn off the run alarm", "all of them", ["r1", "r2"]),
        (three, "cancel my alarm", "the first two", ["f", "g"]),  // she lists by time: flight, gym, work
        (three, "cancel my alarm", "all three", ["g", "w", "f"]),
        (three, "cancel my alarm", "the gym and the work one", ["g", "w"]),
        (teas, "cancel my timer", "pasta and tea, both", ["p", "t"]),
    ]

    /// 6 of 6: nothing cancelled on the answer turn; her line names each one she would cancel and asks.
    @Test(arguments: 0..<6) func asksFirstNamingEach(_ i: Int) {
        let (items, ask, answer, want) = Self.cases[i]
        let got = pick(items, ask: ask, answer: answer)
        let r = try! #require(got.reply, "\(ask) / \(answer)")
        #expect(got.cancelled.isEmpty, "\(answer): cancelled \(got.cancelled)")
        #expect(Set(r.confirms.map(\.id)) == want, "\(answer): \(r.text)")
        #expect(r.text.hasPrefix("Should I cancel ") && r.text.hasSuffix("Say yes to cancel them, or no to keep them."), "\(r.text)")
        for b in r.confirms { #expect(r.text.contains(HandsTimer.item(b, clock: tue)), "\(r.text) names \(b.id)") }
        // His yes cancels exactly those; his no, none.
        var after = HandsAfter()
        after.after(r, booked: [], cancelled: [], now: tue.now)
        var yes: [String] = []
        for action in after.reply(to: "yes", clock: tue)?.actions ?? [] { if case .cancel(let b) = action { yes += b.map(\.id) } }
        #expect(Set(yes) == want)
        var after2 = HandsAfter()
        after2.after(r, booked: [], cancelled: [], now: tue.now)
        #expect(after2.reply(to: "no", clock: tue)?.actions.isEmpty == true)
    }

    /// One picked still goes at once (and can be undone).
    @Test func onePickedGoesAtOnce() {
        let got = pick(three, ask: "cancel my alarm", answer: "the work one")
        #expect(got.cancelled == ["w"] && got.reply?.confirms.isEmpty == true)
    }

    /// The rule lives in one place: every cancel of more than one goes through HandsTimer.cancelled's confirm; only
    /// HandsAfter's confirmed yes calls cancelNow.
    @Test func oneRuleOnePlace() throws {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/AmikaCore")
        var callers: [String] = []
        for f in try FileManager.default.contentsOfDirectory(atPath: dir.path) where f.hasSuffix(".swift") {
            let s = try String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8)
            for line in s.split(separator: "\n") where line.contains("cancelNow(") && !line.contains("func cancelNow") {
                callers.append(f + ": " + line.trimmingCharacters(in: .whitespaces))
            }
        }
        #expect(callers.count == 2, "\(callers)")  // HandsTimer.cancelled (one only) and HandsAfter.reply(confirmed:)
        #expect(callers.contains { $0.hasPrefix("HandsAfter.swift: return HandsTimer.cancelNow(still") })
    }
}
