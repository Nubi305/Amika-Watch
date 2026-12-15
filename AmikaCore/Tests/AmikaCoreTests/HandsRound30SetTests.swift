// Round 30 (the lead): the cancel gate (one verb list, polite tails and openers, passive), the armed-question misses
// and two-number times, on a made-up set a subagent wrote (Fixtures/hands_round30_set.json; nothing of the reviewer's).
// It is the set round 30 was built against, so these counts are not blind.
import Foundation
import Testing
@testable import AmikaCore

private let tz = TimeZone(identifier: "America/New_York")!
private let tue = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: tz)
private func b(_ id: String, _ kind: HandsBooking.Kind, _ days: Int, _ h: Int, _ m: Int = 0, name: String? = nil, text: String = "Alarm") -> HandsBooking {
    HandsBooking(id: id, kind: kind, fireAt: tue.wall(daysAhead: days, hour: h, minute: m)!.timeIntervalSince1970, text: name ?? text, name: name)
}
private struct App {
    var slot = HandsSlot(); var ledger = HandsLedger(); var now = tue.now
    init(_ items: [HandsBooking]) { for x in items { ledger.add(x, now: tue.now) } }
    mutating func say(_ said: String) -> HandsReply? {
        now = now.addingTimeInterval(6); slot.began()
        guard let (intent, text, among) = slot.turn(said, now: now) else { return nil }
        guard let r = Hands.reply(to: text, intent: intent, clock: HandsClock(now: now, timeZone: tz), ledger: ledger, id: "n\(Int(now.timeIntervalSince1970))", among: among) else { slot.forget(keep: true); return nil }
        for a in r.actions { if case .cancel(let x) = a { ledger.remove(ids: Set(x.map(\.id))) }; if case .book(let x) = a { ledger.add(x, now: now) } }
        // Round 30b (33-6): more than one waits on their yes; for the selection count, what she named is what they picked.
        ledger.remove(ids: Set(r.confirms.map(\.id)))
        if let k = r.asksWhich { slot.askedWhich(k, among: r.listed, now: now) }
        return r
    }
}
private let two: [HandsBooking] = [b("t1", .timer, 0, 14), b("t2", .timer, 0, 15), b("a1", .alarm, 1, 6), b("a2", .alarm, 2, 7),
                                   b("r1", .reminder, 1, 9, text: "call the bank"), b("r2", .reminder, 2, 10, text: "buy milk")]
private let three: [HandsBooking] = [b("gym", .alarm, 6, 6, name: "gym"), b("work", .alarm, 7, 7, 30, name: "work"), b("flight", .alarm, 1, 5, name: "flight")]

@Suite struct HandsRound30SetTests {
@Test func round30Set() throws {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/hands_round30_set", withExtension: "json"))
    let d = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    var art = 0, acted = 0, times = 0, right = 0, wrong = 0
    for o in d["article_cancel"] as! [[String: String]] {
        var app = App(two)
        let r = app.say(o["text"]!)
        let kind = HandsBooking.Kind(rawValue: o["kind"]!)!
        let cancelledAny = app.ledger.items.count < 6
        if r?.asksWhich == kind && !cancelledAny { art += 1 }
        print("ART|\(r?.asksWhich == kind && !cancelledAny)|\(o["class"]!)|\(o["text"]!)|\(r?.text.prefix(70) ?? "nil")")
    }
    for s in d["not_orders"] as! [String] {
        var app = App(two)
        let r = app.say(s)
        let acted_ = app.ledger.items.count < 6 || r?.asksWhich != nil || !(r?.confirms.isEmpty ?? true)
        if acted_ { acted += 1 }
        print("NOT|\(acted_)|\(s)|\(r?.text.prefix(60) ?? "nil")")
    }
    for o in d["times_two_numbers"] as! [[String: Any]] {
        let s = o["text"] as! String
        let r = Hands.intent(s).flatMap { Hands.reply(to: s, intent: $0, clock: tue, ledger: HandsLedger(), id: "x") }
        var ok = false
        if case .book(let x)? = r?.actions.first {
            let c = Calendar(identifier: .gregorian).dateComponents(in: tz, from: Date(timeIntervalSince1970: x.fireAt))
            ok = c.hour == o["hour"] as? Int && c.minute == o["minute"] as? Int
            // the same booking as the colon form: an hour with no am/pm is the next one, either way
            let colon = s.replacingOccurrences(of: #"(\d{1,2}) (\d{2})"#, with: "$1:$2", options: .regularExpression)
            let rc = Hands.intent(colon).flatMap { Hands.reply(to: colon, intent: $0, clock: tue, ledger: HandsLedger(), id: "x") }
            if case .book(let y)? = rc?.actions.first, y.fireAt == x.fireAt, c.minute == o["minute"] as? Int { ok = true }
        }
        if ok { times += 1 }
        print("TIME|\(ok)|\(s)|\(r?.text ?? "nil")")
    }
    for o in d["selection_answers"] as! [[String: Any]] {
        var app = App(three)
        let q = app.say("cancel my alarm")
        let s = o["text"] as! String
        let r = app.say(s)
        let gone = Set(three.map(\.id)).subtracting(app.ledger.items.map(\.id))
        let want = Set(o["pick"] as! [String])
        let res = gone.isEmpty ? "none" : (gone == want ? "right" : "WRONG")
        if res == "right" { right += 1 }; if res == "WRONG" { wrong += 1 }
        print("SEL|\(res)|armed=\(q?.asksWhich != nil)|\(s)|\(r?.text.prefix(70) ?? "nil")")
    }
    print("R30|article asks \(art)/40, non-orders acted \(acted)/40, two-number times \(times)/10, selections right \(right)/30 wrong \(wrong)")
    // Measured on this set while building round 30 (a dev set, not blind): 39, 0, 10, 22, 0.
    #expect(art >= 39)
    #expect(acted == 0)
    #expect(times == 10)
    #expect(right >= 22)
    #expect(wrong == 0)
}
}
