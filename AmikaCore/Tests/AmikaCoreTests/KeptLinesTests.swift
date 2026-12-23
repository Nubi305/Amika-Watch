import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/awake-2.md step 4: her lines written ahead. Fixed clock (R-024); made-up events and addresses.

private let zone = TimeZone(identifier: "America/New_York")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
private let now = at("2026-12-03T09:00:00-05:00")
private func choir(_ iso: String = "2026-12-03T15:00:00-05:00", address: String? = "4 Pretend Ln", title: String = "choir") -> CalendarEvent {
    CalendarEvent(title: title, start: at(iso), location: address)
}
private func nudge(_ e: CalendarEvent, note: LeaveAway.Note? = nil) -> LeaveNudge {
    var n = LeaveNudge(key: LeaveTime.key(e), title: e.title, address: e.location ?? "", start: e.start,
                       fireAt: e.start.addingTimeInterval(-35 * 60), rechecked: false)
    n.note = note
    return n
}

@Suite("Her lines written ahead are posted only while their facts hold")
struct KeptLinesTests {
    private func written(_ e: CalendarEvent = choir()) -> KeptLines {
        var k = KeptLines()
        #expect(k.writeLeave(events: [e], now: now, timeZone: zone, care: false) == 1)
        return k
    }
    private let later = now.addingTimeInterval(5 * 3600)

    @Test func aWakePostsTheKeptLineAndItSaysWhatThePlainOneSays() throws {
        var k = written()
        let bodyGot = k.leaveBody(nudge(choir()), timeZone: zone, hideWords: false, sore: .none, care: false, now: later)
        let body = try #require(bodyGot)
        #expect(body.kept)
        #expect(body.body.contains("eave in 10") && body.body.contains("choir") && body.body.contains("by 3"))
        #expect(body.body != LeaveAway.line(nudge(choir()), timeZone: zone))
    }

    @Test func everyFormSaysTheTenMinutesThePlaceAndTheTimeAndNoOtherNumber() {
        for form in KeptLines.leaveForms {
            let text = String(format: form, "\"choir\"", "3")
            #expect(text.contains("eave in 10") && text.contains("\"choir\"") && text.contains("by 3"))
            #expect(text.filter(\.isNumber) == "103", "another number in: \(form)")
        }
    }

    @Test func aMovedEventDropsTheLineAndThePlainOneIsUsed() throws {
        var k = written()
        let moved = choir("2026-12-03T16:00:00-05:00")
        // the same title at another time is another key: no line was written for it
        let otherGot = k.leaveBody(nudge(moved), timeZone: zone, hideWords: false, sore: .none, care: false, now: later)
        let other = try #require(otherGot)
        #expect(!other.kept && other.body == LeaveAway.line(nudge(moved), timeZone: zone))
    }

    @Test func aChangedAddressDropsTheLine() throws {
        var k = written()
        let elsewhere = choir(address: "9 Invented Rd")
        let bodyGot = k.leaveBody(nudge(elsewhere), timeZone: zone, hideWords: false, sore: .none, care: false, now: later)
        let body = try #require(bodyGot)
        #expect(!body.kept && body.body == LeaveAway.line(nudge(elsewhere), timeZone: zone))
        #expect(k.line(.leave, LeaveTime.key(elsewhere)) == nil, "a dropped line is gone, not kept for later")
    }

    @Test func aPlaceThatIsOldOrStoodInByHomeIsAChangedFact() throws {
        for note in [LeaveAway.Note.old, .home] {
            var k = written()
            var n = nudge(choir(), note: note)
            n.fromAt = now
            let bodyGot = k.leaveBody(n, timeZone: zone, hideWords: false, sore: .none, care: false, now: later)
            let body = try #require(bodyGot)
            #expect(!body.kept && body.body == LeaveAway.line(n, timeZone: zone))
            #expect(k.lines.isEmpty)
        }
    }

    @Test func nothingIsWrittenOrPostedInACareEpisode() {
        var k = KeptLines()
        #expect(k.writeLeave(events: [choir()], now: now, timeZone: zone, care: true) == 0 && k.lines.isEmpty)
        k = written()
        #expect(k.leaveBody(nudge(choir()), timeZone: zone, hideWords: false, sore: .none, care: true, now: later) == nil)
        // the flagged turn empties the file: after the episode, nothing written before it is said
        k.careBegan()
        #expect(k.lines.isEmpty)
        #expect(k.choose(.leave, key: LeaveTime.key(choir()), facts: "x", mustSay: [], care: true, now: later) == .nothing)
    }

    @Test func aLineOlderThanTwoDaysOrFromTheFutureIsDropped() {
        var k = written()
        let key = LeaveTime.key(choir())
        let facts = KeptLines.leaveFacts(key: key, address: "4 Pretend Ln", start: choir().start, timeZone: zone)
        var old = k
        #expect(old.choose(.leave, key: key, facts: facts, mustSay: [], care: false, now: now.addingTimeInterval(KeptLines.lasts + 1)) == .template(.old))
        #expect(k.choose(.leave, key: key, facts: facts, mustSay: [], care: false, now: now.addingTimeInterval(-3600)) == .template(.old))
    }

    @Test func hiddenWordsUseThePlainLineAndKeepHers() throws {
        var k = written()
        let bodyGot = k.leaveBody(nudge(choir()), timeZone: zone, hideWords: true, sore: .none, care: false, now: later)
        let body = try #require(bodyGot)
        #expect(!body.kept && body.body == LeaveAway.line(nudge(choir()), timeZone: zone, hideWords: true))
        #expect(k.lines.count == 1)
    }

    @Test func noLineIsWrittenWithoutAnAddressOrForAnAllDayOrFarEvent() {
        var k = KeptLines()
        let far = choir("2026-12-06T15:00:00-05:00")
        #expect(k.writeLeave(events: [choir(address: nil), choir(address: "  "), far], now: now, timeZone: zone, care: false) == 0)
    }

    @Test func theFileStaysSmall() {
        var k = KeptLines()
        for i in 0..<200 {
            k.keep(KeptLine(kind: .leave, key: "k\(i)", text: "t", facts: "f", writtenAt: now), now: now)
        }
        #expect(k.lines.count == KeptLines.limit && k.lines.last?.key == "k199")
    }

    @Test func aCheckInLineCountsTheRunAndIsDroppedWhenTheRunBroke() throws {
        var k = KeptLines()
        let template = "Time for stretching. Tap Done when it's done."
        k.writeCheckIn(habit: "h1", name: "stretching", day: "2026-12-04", streak: 1, template: template, now: now, care: false)
        #expect(k.lines.isEmpty, "a run of one day is not a run")
        k.writeCheckIn(habit: "h1", name: "stretching", day: "2026-12-04", streak: 4, template: template, now: now, care: false)
        var same = k
        let heldGot = same.checkInBody(habit: "h1", name: "stretching", day: "2026-12-04", streak: 4, template: template, care: false, now: later)
        let held = try #require(heldGot)
        #expect(held.kept && held.body.hasPrefix(template) && held.body.contains("5 days"))
        let brokeGot = k.checkInBody(habit: "h1", name: "stretching", day: "2026-12-04", streak: 0, template: template, care: false, now: later)
        let broke = try #require(brokeGot)
        #expect(!broke.kept && broke.body == template && k.lines.isEmpty)
        #expect(same.checkInBody(habit: "h1", name: "stretching", day: "2026-12-04", streak: 4, template: template, care: true, now: later) == nil)
    }
}

// The app's files are not built on Linux: what the glue must and must not do is read from its source.
@Suite("Kept lines in the app: written in front and at night, read at a wake, never her model")
struct KeptLinesSourceTests {
    private func file(_ path: String) throws -> String {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
    }
    /// What would load her mind: the names the app's files use for her model and its turn.
    private static let mind = ["PhoneHerMind.shared.respond", "PhoneBrain", "LlamaRunner", "generate(", "HeartRelay", ".warm("]

    @Test func aWakeReadsTheKeptLineAndNeverAsksHerModel() throws {
        let leave = try file("AmikaPhone/Services/PhoneLeaveTime.swift")
        #expect(leave.contains("lines.leaveBody(nudge, timeZone: .current, hideWords: hide, sore: sore, care: care, now: now)"))
        #expect(leave.contains("if lines != linesBefore { PhoneKeptLines.kept = lines }"))
        let store = try file("AmikaPhone/Services/PhoneKeptLines.swift")
        for word in Self.mind {
            #expect(!leave.contains(word), "the leave planner must not load her mind: \(word)")
            #expect(!store.contains(word), "the kept-lines store must not load her mind: \(word)")
        }
        #expect(store.contains("PrivateFiles.keptLines") && !store.contains("UserDefaults"))
        #expect(store.contains("guard !PhoneIntentDoor.deleting else { return }"))
    }

    @Test func theGuardOnHerMindBites() {
        let bad = "let text = await PhoneHerMind.shared.respond(to: prompt)"
        #expect(Self.mind.contains { bad.contains($0) })
    }

    @Test func theyAreWrittenInFrontAndByTheNightlyTask() throws {
        let app = try file("AmikaPhone/AmikaPhoneApp.swift")
        let front = try #require(app.range(of: "await PhoneLeaveTime.writeAhead(settings: model.settings)"))
        let plan = try #require(app.range(of: "await PhoneLeaveTime.refresh(settings: model.settings)\n"))
        #expect(front.lowerBound < plan.lowerBound, "written before the opening's plan, so the plan can post them")
        let night = try file("AmikaPhone/Services/MemoryNightTask.swift")
        let tomorrow = try #require(night.range(of: "await PhoneTomorrow.night()"))
        let write = try #require(night.range(of: "await PhoneLeaveTime.writeAhead(settings: settings)"))
        let finish = try #require(night.range(of: "finish(done)", range: write.upperBound..<night.endIndex))
        #expect(tomorrow.lowerBound < write.lowerBound && write.lowerBound < finish.lowerBound)
    }

    @Test func theHourlyWakeDoesNotWriteThem() throws {
        let app = try file("AmikaPhone/AmikaPhoneApp.swift")
        let from = try #require(app.range(of: ".backgroundTask(.appRefresh(HourlyClipRenderer.refreshIdentifier)) {"))
        let rest = app[from.upperBound...]
        let end = try #require(rest.range(of: "\n        }\n"))
        #expect(!rest[..<end.lowerBound].contains("writeAhead"))
        #expect(!(try file("AmikaPhone/Services/PhoneMoveWakes.swift")).contains("writeAhead"))
    }

    @Test func aFlaggedTurnEmptiesThem() throws {
        let hands = try file("AmikaPhone/Services/PhoneHands.swift")
        let leave = try #require(hands.range(of: "PhoneLeaveTime.careBegan()"))
        let lines = try #require(hands.range(of: "PhoneKeptLines.careBegan()"))
        #expect(hands.distance(from: leave.upperBound, to: lines.lowerBound) < 200, "beside the leave nudges' withdrawal")
        #expect(PrivateFiles.all.contains(PrivateFiles.keptLines), "Delete All removes the file with the folder")
    }
}
