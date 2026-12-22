import Foundation
import Testing
@testable import AmikaCore

// Round 30b (the lead, 33-6): after "Which one should I cancel?", an answer that picks two, or all, cancelled them on
// that turn, 6 of 6 in the blind round. One rule now, in one place (HandsTimer.cancelled): more than one is never
// cancelled on the turn that picks them; she names each and asks, and only their yes (HandsAfter.reply(confirmed:))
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

/// The app's two turns (PhoneHands.line): the order, then their answer to "Which one should I cancel?".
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
        // Their yes cancels exactly those; their no, none.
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

    // 33-9: PhoneHands.act tried the bookings in order and stopped at the first refused one; her line said nothing set.

    /// One booking refused alone keeps its own line, word for word.
    @Test func oneRefusedAloneKeepsItsLine() {
        let a = alarm("a", 1, 7)
        #expect(HandsLine.acted([(a, .refused)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: nil, clock: tue) == HandsLine.notBooked)
        #expect(HandsLine.acted([(a, .unconfirmed)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: nil, clock: tue) == HandsLine.notConfirmed)
        #expect(HandsLine.acted([(a, .notAllowed)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: HandsLine.alarmNotAllowed, clock: tue) == HandsLine.alarmNotAllowed)
        #expect(HandsLine.acted([(a, .booked)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: nil, clock: tue) == nil)
        #expect(HandsLine.acted([], cancelRefused: [], cancelledToo: 2, ifNotAllowed: nil, clock: tue) == nil)
    }

    /// Several: she names which are set and which are not, and why.
    @Test func severalSayWhichCameBack() {
        let a = alarm("a", 1, 7), b = alarm("b", 2, 8), c = alarm("c", 3, 9, name: "gym")
        let line = HandsLine.acted([(a, .booked), (b, .refused), (c, .booked)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: nil, clock: tue)
        #expect(line == "I set 2: tomorrow at 7am; gym on Friday at 9am. I couldn't set this one: on Thursday at 8am: your iPhone didn't take it, so it isn't set. Please try again.")
        let none = HandsLine.acted([(a, .unconfirmed), (b, .unconfirmed)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: nil, clock: tue)
        #expect(none == "I couldn't set these 2: tomorrow at 7am; on Thursday at 8am: your iPhone didn't confirm them in time, so they aren't set. Please try again.")
        let mixed = HandsLine.acted([(a, .notAllowed), (b, .booked)], cancelRefused: [c], cancelledToo: 1, ifNotAllowed: nil, clock: tue)
        #expect(mixed?.hasPrefix("I set one: on Thursday at 8am. I couldn't set this one: tomorrow at 7am: alarms are off for Amika.") == true, "\(mixed ?? "")")
        #expect(mixed?.hasSuffix(HandsLine.notCancelled([c], cancelledToo: 1)) == true)
    }

    /// The app tries each: no return inside act's loop.
    @Test func actTriesEach() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let s = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        let start = try #require(s.range(of: "private func act(_ reply: HandsReply) async -> (failed: String?, answered: HandsErrandResult?) {"))
        let end = try #require(s.range(of: "let failed = HandsLine.acted(tried, cancelRefused: refusedCancels, cancelledToo: cancelledNow.count,", range: start.upperBound..<s.endIndex))
        let body = s[start.upperBound..<end.lowerBound]
        #expect(!body.contains("return "), "\(body)")
        #expect(body.contains("tried.append((booking, result))"))
    }

    /// 33-8: the Undo button's undo is filed in her brain as a spoken one is (brain.file(PhoneTurn(...))).
    @Test func theButtonsUndoIsFiled() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let s = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(s.range(of: "func undoHands(undoing turnId: String? = nil) async {"))
        let end = try #require(s.range(of: "\n    }\n", range: start.upperBound..<s.endIndex))
        let body = String(s[start.upperBound..<end.lowerBound])
        #expect(body.contains("PhoneBrain.shared.file(PhoneTurn(turnId: id, sessionId: TurnOrigin.phoneSessionId(turnId: id), user: HandsAfter.buttonSaid, amika: said,"))
        // Round 30b (the lead): with the turn door, the undo carries the undone turn's id (".undo") on its line and as filed.
        #expect(body.contains("let id = turnId.map { \"\\($0).undo\" } ?? UUID().uuidString"))
        #expect(body.contains("chat.append(ChatLine(fromAmika: true, text: said, at: Date(), mode: .lite, turnId: id))"))
        let views = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Views/PhoneViews.swift"), encoding: .utf8)
        #expect(views.contains("HandsUndoButton(model: model, line: line.text, turnId: line.turnId)"))
        // The door reads the hands' outcome for its turn; every hands line gets the turn's id.
        #expect(s.contains("let hands = kind == .hands ? PhoneHands.shared.outcome(turnId: id) : nil"))
        #expect(s.contains("return line.map { ($0, kind, hands) }"))
        #expect(s.components(separatedBy: "PhoneHands.shared.line(for:").count - 1 == 4)
        for call in ["screened: await turnVerdict(id, text), turnId: id) {", "screened: screened, turnId: id) else { return false }", "screened: screened, turnId: id) {", "screened: verdict, turnId: id)"] {
            #expect(s.contains(call), "\(call)")
        }
        #expect(s.contains("brain.file(PhoneTurn(turnId: id, sessionId: sessionId, user: heard, amika: relay.careReplaced ? line.text : PhoneHands.shared.history(turnId: id) ?? filed,"))  // the spoken path, the same call (filed: ShareInbox.filedReply on a turn with shared data)
        let button = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Views/HandsUndoButton.swift"), encoding: .utf8)
        #expect(button.contains("Button(\"\(HandsAfter.buttonSaid)\")") || button.contains("Button(\"Undo\")"))
        #expect(button.contains("Task { await model.undoHands(undoing: turnId) }"))
        #expect(HandsAfter.buttonSaid == "Undo")
    }

    /// 33-7 (data loss): Delete All dropped wipe()'s line, and PhonePrivateFiles.deleteAll() then removed the ledger
    /// file that wipe() had saved with the alarms iOS refused to cancel. Now, in this order: wipe() names them, the
    /// files go, keepRefused() saves the ledger again, and the line reaches what Delete All shows. (Agreed with
    /// phone-turn: no stored property in PhoneModel's extension; wipeThisPhone returns the line.)
    @Test func theLedgerSurvivesDeleteAllWhenACancelWasRefused() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(model.range(of: "private func wipeThisPhone() async -> String? {"))
        let body = model[start.upperBound...]
        let wiped = try #require(body.range(of: "let handsKept = PhoneHands.shared.wipe()"))
        let files = try #require(body.range(of: "PhonePrivateFiles.deleteAll()"))
        let kept = try #require(body.range(of: "PhoneHands.shared.keepRefused()"))
        let end = try #require(body.range(of: "\n    }\n"))
        #expect(wiped.lowerBound < files.lowerBound && files.upperBound < kept.lowerBound && kept.upperBound < end.lowerBound)
        #expect(body[..<end.upperBound].hasSuffix("return handsKept\n    }\n"))  // its last line
        // Nothing after keepRefused removes the hands' file again.
        let rest = body[kept.upperBound..<end.lowerBound]
        #expect(!rest.contains("PhonePrivateFiles.deleteAll()") && !rest.contains("PrivateFiles.hands"))
        #expect(!rest.contains("HandsLedger.storageKey"))
        // The line is shown with Delete All's outcome.
        #expect(model.contains("handsKept = await wipeThisPhone()"))
        #expect(model.contains("if let handsKept { outcome.line += \" \" + handsKept }"))
        let hands = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(hands.contains("func keepRefused() { if !ledger.items.isEmpty { save() } }"))
        // needs-you: fired reminders stay in the ledger 7 days, so the file goes only when nothing at all is left.
        #expect(hands.contains("PhonePrivateFiles.write(PrivateFiles.hands, ledger.isEmpty ? nil : try? JSONEncoder().encode(ledger))"))
        // No stored property in the extension (phone-turn's TurnDoorTests rule).
        #expect(!model.contains("private var handsKept"))
    }

    /// The domain sweep does not take the kept ledger: it is a private file, not a UserDefaults key.
    @Test func theKeptLedgerIsAPrivateFile() {
        #expect(PrivateFiles.hands != HandsLedger.storageKey)
    }

    // 33-1 to 33-4: times and false acts, on made-up lines (mine, none of the reviewer's).

    /// What one line books on its own: "kind Day HH:mm" for each booking.
    static func books(_ said: String) -> [String] {
        let f = DateFormatter(); f.timeZone = tz; f.dateFormat = "EEE HH:mm"; f.locale = Locale(identifier: "en_US_POSIX")
        var slot = HandsSlot(); slot.began()
        guard let t = slot.turn(said, now: tue.now),
              let r = Hands.reply(to: t.text, intent: t.intent, clock: tue, ledger: HandsLedger(), id: "x", among: t.among) else { return [] }
        var out: [String] = []
        for a in r.actions { if case .book(let b) = a { out.append("\(b.kind.rawValue) \(f.string(from: Date(timeIntervalSince1970: b.fireAt)))") } }
        return out
    }

    @Test(arguments: [
        // 33-1: "<h> oh <m>" with a part of the day
        ("remind me at 4 oh 5 in the afternoon to water the basil", "reminder Tue 16:05"),
        ("set an alarm for 8 oh 2 in the evening", "alarm Tue 20:02"),
        ("wake me at 6 oh 9 in the morning", "alarm Wed 06:09"),
        ("set an alarm for nine oh four tonight", "alarm Tue 21:04"),
        // 33-2: am/pm joined to the minutes
        ("set an alarm for 8 20pm", "alarm Tue 20:20"),
        ("remind me at 5 40pm to feed the cat", "reminder Tue 17:40"),
        ("set an alarm for 7 10am", "alarm Wed 07:10"),
        // 33-3: a part of the day with the day, after or before the time
        ("remind me at quarter past 2 on saturday afternoon to call the garage", "reminder Sat 14:15"),
        ("set an alarm for half past 7 on sunday evening", "alarm Sun 19:30"),
        ("remind me at 4:20 on thursday afternoon to book the vet", "reminder Thu 16:20"),
        ("set an alarm for 8 friday evening", "alarm Fri 20:00"),
        ("remind me on wednesday afternoon at 2:45 to send the form", "reminder Wed 14:45"),
        ("set an alarm for 6 on saturday morning", "alarm Sat 06:00"),
    ])
    func timesBookRight(_ c: (String, String)) {
        #expect(Self.books(c.0) == [c.1], "\(c.0)")
    }

    /// 33-1: "oh" before ten or more is not minutes: she asks, nothing is set.
    /// 37-C: 12 on a day's night is midnight going into the next day or noon: she asks back and sets nothing.
    @Test(arguments: [
        ("set an alarm for 12 on thursday night", "Did you mean midnight going into Friday, or noon on Thursday?"),
        ("remind me at 12 on saturday night to lock the shed", "Did you mean midnight going into Sunday, or noon on Saturday?"),
        ("wake me up sunday night at 12", "Did you mean midnight going into Monday, or noon on Sunday?"),
        ("remind me at twelve tomorrow night to take the bins out", "Did you mean midnight going into the day after tomorrow, or noon tomorrow?"),
        ("set an alarm for 12:40 on monday night", "Did you mean 12:40 am going into Tuesday, or 12:40 pm on Monday?"),
    ])
    func twelveAtNightAsksBack(said: String, asks: String) {
        #expect(Self.books(said).isEmpty)
        #expect(HandsReminder.twelveAtNightAsk(said)?.hasPrefix(asks) == true)
    }

    /// 37-C: with am or pm, or another hour, or another part of the day, it books as before.
    @Test(arguments: [
        ("set an alarm for 12am on saturday", "alarm Sat 00:00"),
        ("set an alarm for 12pm on friday", "alarm Fri 12:00"),
        ("remind me at 11 on friday night to text Priya", "reminder Fri 23:00"),
        ("set an alarm for 12 on friday afternoon", "alarm Fri 12:00"),
    ])
    func notTwelveAtNightStillBooks(said: String, booked: String) {
        #expect(HandsReminder.twelveAtNightAsk(said) == nil)
        #expect(Self.books(said) == [booked])
    }

    @Test func ohBeforeTenOrMoreAsks() {
        #expect(Self.books("wake me at 6 oh 20 in the morning").isEmpty)
        #expect(HandsReminder.unreadableMinutes("wake me at 6 oh 20 in the morning"))
        #expect(!HandsReminder.unreadableMinutes("wake me at 6 oh 2 in the morning"))
    }

    /// 33-4: a report about someone of theirs, or an order they take back at its end, books nothing.
    @Test(arguments: [
        "my brother set an alarm for 6 and slept through it",
        "my mum set a reminder at 2 to ring me and then forgot",
        "my flatmate set a timer for 15 minutes and burnt the rice",
        "our neighbour set an alarm for 5 yesterday",
        "set a timer for 12 minutes oh actually don't bother",
        "remind me at 3 to call the dentist actually no forget it",
        "set an alarm for 6:30, scratch that",
        "set a timer for 4 minutes wait never mind",
        "set an alarm for 9 no don't",
        "remind me at 7 to stretch, on second thought don't bother",
    ])
    func notAnOrderBooksNothing(_ said: String) {
        #expect(Self.books(said).isEmpty, "\(said)")
        #expect(Hands.intent(said) == nil, "\(said)")
    }

    /// ... while what only looks like it still books.
    @Test(arguments: [
        ("remind me at 4 to tell him to forget it", "reminder Tue 16:00"),
        ("remind me at 5 to pack, don't forget", "reminder Tue 17:00"),
        ("set an alarm for my dad at 8", "alarm Tue 20:00"),
        ("please set a timer for my daughter for 20 minutes", "timer Tue 13:25"),
        ("set my alarm for 7", "alarm Tue 19:00"),
    ])
    func stillOrders(_ c: (String, String)) {
        #expect(Self.books(c.0) == [c.1], "\(c.0)")
    }
}
