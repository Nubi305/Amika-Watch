import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/her-sense.md part 1, review-69 round 3. Fixtures/hands_memory_told.json: what they said (an hour apart, the
// newest an hour ago; the clock is Wednesday 2027-03-03, 12:00 UTC), what they ask, what her line holds and what it never
// holds. `held`: the quarter that was scored only once the rules were done. Every line and name is made up.

private struct Told: Decodable, CustomStringConvertible {
    var rule: Int, said: [String], ask: String, want: [String], never: [String], held: Bool
    var description: String { "\(said) / \(ask)" }
}

private let noon = Date(timeIntervalSince1970: 1_804_075_200)
private let clock = HandsClock(now: noon, timeZone: TimeZone(identifier: "UTC")!)

private struct NoAccess: CalendarEventSource {
    var access: CalendarAccess { .denied }
    func events(from start: Date, to end: Date) -> [CalendarEvent] { [] }
}

private func memory(_ said: [String], every: Double = 3600) throws -> MemoryStore {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-told-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let s = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { noon.timeIntervalSince1970 }, zone: clock.timeZone)
    for (i, text) in said.enumerated() {
        let at = noon.timeIntervalSince1970 - every * Double(said.count - i)
        _ = try s.addTurn(turnId: "t\(i)", userText: text, replyText: "Okay.", replyRaw: "Okay.", at: at)
        _ = try s.learnFrom(text, at: at, turnId: "t\(i)")
    }
    return s
}

/// Her line. An ask the hands leave to her model ("When is my driving test?": they take appointments, meetings and days)
/// is put to the memory rule itself, which knows no such limit.
private func line(_ said: [String], _ ask: String, every: Double = 3600) throws -> String {
    guard let intent = Hands.intent(ask) else { return HandsMemory.of(try memory(said, every: every))?.calendarAnswer(ask, clock: clock) ?? "" }
    return Hands.reply(to: ask, intent: intent, clock: clock, ledger: HandsLedger(), calendar: NoAccess(), id: "s", memory: HandsMemory.of(try memory(said, every: every)))?.text ?? ""
}

@Suite("her-sense, review-69 round 3: what she says from memory is what they told her")
struct HandsMemoryToldTests {
    private func cases() throws -> [Told] {
        let url = try #require(Bundle.module.url(forResource: "hands_memory_told", withExtension: "json", subdirectory: "Fixtures"))
        return try JSONDecoder().decode([Told].self, from: Data(contentsOf: url))
    }

    /// `quiet`: how many of these she may leave unanswered; what she must not say is never allowed.
    private func score(held: Bool, quiet: Int = 0) throws {
        let all = try cases().filter { $0.held == held }
        var bad = 0, silent = 0
        for t in all {
            let got = try line(t.said, t.ask)
            let ok = t.want.allSatisfy(got.contains) && !t.never.contains(where: got.contains)
            if !ok { bad += 1 }
            if !ok, !got.contains("told me"), !got.contains("You said") { silent += 1; print("SILENT \(t)"); continue }
            #expect(ok, "rule \(t.rule): \(t) -> \(got)")
        }
        print("MEASURE her-sense told held=\(held) right=\(all.count - bad) of=\(all.count) silent=\(silent) asksTheHandsTake=\(all.count { Hands.intent($0.ask) != nil })")
        #expect(silent <= quiet)
    }

    @Test func theLinesTheRulesWereWrittenOn() throws { try score(held: false) }
    /// First scores, before anything was changed for them: 24 of 25 (the miss was silence), then 25 of 26 of a second lot
    /// written after more rules (the miss is in docs/KNOWN_ISSUES.md; it is not here). None stated a thing that is not so.
    @Test func theQuarterHeldOut() throws { try score(held: true) }
}

@Suite("her-sense, review-69: two guards of the lines she sends first")
struct SpeaksFirstGuardTests {
    /// A capital first word that no plain word explains may be a name nobody knows: no thing is cut from it.
    @Test func aCapitalFirstWordThatMayBeANameGivesNoThing() {
        for row in ["Quillon exam friday", "Marvale interview tomorrow", "Ostrey recital on saturday"] {
            #expect(SpeaksFirstOpening.cutOut(row, dated: true) == nil, "\(row)")
        }
        for row in ["quillon exam friday", "Dentist friday", "Piano recital on saturday"] {
            #expect(SpeaksFirstOpening.cutOut(row, dated: true) != nil, "\(row)")
        }
    }

    /// A course is named only when its kind is an everyday one; a sentencing never is.
    @Test func onlyAnEverydayCourseIsNamed() {
        #expect(SpeaksFirstOpening.reading("I have a pottery course")?.thing == "pottery course")
        for row in ["I have a parenting course", "I have a sobriety course", "I have a sentencing"] {
            #expect(SpeaksFirstOpening.reading(row)?.thing ?? "" == "", "\(row)")
        }
    }

    /// What they told her says by itself that they will not do it, or that it is over: nothing is sent about it.
    @Test func aRowThatSaysItIsOverEndsItself() {
        func ends(_ text: String) -> Bool {
            SpeaksFirstOpening.ends(SpeaksFirstSource(key: "life:x", text: text, eventOn: "2027-03-05", at: noon.timeIntervalSince1970), later: [])
        }
        for text in ["I pulled out of the choir recital on Friday.", "I'm skipping the exam on Friday.", "The recital on Friday, I gave up on it."] { #expect(ends(text), "\(text)") }
        for text in ["I finished the poster for Friday.", "I handed in the essay due on Friday."] { #expect(ends(text), "\(text)") }
        #expect(!ends("I have a choir recital on Friday."))
    }
}
