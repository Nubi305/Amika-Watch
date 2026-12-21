import Foundation
import Testing
@testable import AmikaCore

// her-skills step 2: her "What I did" log (DidLog). Fixed dates only (R-024); every line here is made up (D-009).

@Suite("What I did: her log of the skills she ran")
struct DidLogTests {
    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? c.timeZone
        return c
    }()
    // Tue 2026-12-01 13:05 UTC, the bench's clock
    static let now = Date(timeIntervalSince1970: 1_796_130_300)

    static func booking(_ kind: HandsBooking.Kind, _ name: String? = nil, text: String = "Reminder") -> HandsBooking {
        HandsBooking(id: UUID().uuidString, kind: kind, fireAt: now.timeIntervalSince1970 + 600, text: text, name: name)
    }

    @Test("every skill the rules can act with is in the registry")
    func actionsMapToRegistry() {
        let b = Self.booking(.reminder)
        let actions: [HandsReply.Action] = [
            .book(b), .book(Self.booking(.timer)), .book(Self.booking(.alarm)), .cancel([b]), .askCalendar,
            .listAdd(list: "shopping", items: ["milk"]), .listRemove(list: "shopping", items: ["milk"]),
            .listClear(list: "shopping"),
        ]
        for action in actions {
            let id = DidLog.skill(for: action, moves: false)
            #expect(id.flatMap(SkillRegistry.skill) != nil, "\(String(describing: id))")
        }
        for intent: HandsIntent in [.listReminders, .listTimers, .listAlarms, .calendar, .listRead] {
            #expect(DidLog.skill(for: intent).flatMap(SkillRegistry.skill) != nil)
        }
        // a move: the booking is the change, its cancel files nothing of its own
        #expect(DidLog.skill(for: .book(b), moves: true) == "reminder.change")
        #expect(DidLog.skill(for: .cancel([b]), moves: true) == nil)
    }

    @Test("a two-part ask files one entry per part, with the booking's short name")
    func twoParts() {
        let reply = HandsReply(text: "Okay.", actions: [.book(Self.booking(.timer, "pasta")), .book(Self.booking(.alarm, "gym"))])
        let entries = DidLog.entries(for: reply, intent: .timer, outcome: .acted, failed: false, source: .phone,
                                     turn: "t1", now: Self.now)
        #expect(entries.map(\.skill) == ["timer", "alarm"])
        #expect(entries.map(\.detail) == ["pasta", "gym"])
        #expect(entries.allSatisfy { $0.result == .done && $0.turn == "t1" })
        #expect(DidLog.line(entries[0]) == "Start a timer (pasta): Your timer is running.")
    }

    @Test("a refusal files failed; an ask files asked; nothing files nothing")
    func outcomes() {
        let reply = HandsReply(text: "x", actions: [.book(Self.booking(.reminder))])
        #expect(DidLog.entries(for: reply, intent: .reminder, outcome: .acted, failed: true, source: .phone, turn: nil,
                               now: Self.now).map(\.result) == [.failed])
        #expect(DidLog.entries(for: reply, intent: .reminder, outcome: .asked, failed: false, source: .phone, turn: nil,
                               now: Self.now).map(\.result) == [.asked])
        #expect(DidLog.entries(for: HandsReply(text: "There's no timer running."), intent: .cancelTimer, outcome: .nothing,
                               failed: false, source: .phone, turn: nil, now: Self.now).isEmpty)
        // a read with no action is filed under its read
        #expect(DidLog.entries(for: HandsReply(text: "You have 2."), intent: .listReminders, outcome: .acted, failed: false,
                               source: .watch, turn: nil, now: Self.now).map(\.skill) == ["reminder.list"])
        #expect(DidLog.entries(skill: "home", outcome: .nothing, source: .phone, turn: nil, now: Self.now).isEmpty)
        #expect(DidLog.entries(skill: "home", outcome: .acted, source: .phone, turn: nil, now: Self.now).map(\.result) == [.done])
    }

    @Test("a plan files each step it reached; a held step files nothing")
    func planEntries() {
        let steps = [SkillStep("weather"), SkillStep("reminder", ["when": "6pm"]), SkillStep("timer", ["length": "10 minutes"])]
        let done = DidLog.entries(for: steps, outcomes: [.done("ok"), .failed("no"), .notReached], source: .phone,
                                  turn: "t", now: Self.now)
        #expect(done.map(\.result) == [.done, .failed])
        let held = DidLog.entries(for: steps, outcomes: [.held(nil), .notReached, .notReached], source: .phone,
                                  turn: "t", now: Self.now)
        #expect(held.isEmpty)
    }

    @Test("a late flag removes its turn's entries, so the log keeps nothing of it")
    func lateFlag() {
        var log = DidLog()
        log.add([DidEntry(at: Self.now, skill: "reminder", result: .done, source: .phone, turn: "flagged", detail: "x"),
                 DidEntry(at: Self.now, skill: "weather", result: .done, source: .phone, turn: "other")], now: Self.now)
        let first = log.forget(turn: "flagged")
        let again = log.forget(turn: "flagged")
        #expect(first)
        #expect(!again)
        #expect(log.entries.map(\.turn) == ["other"])
    }

    @Test("kept 30 days and 500 entries at most")
    func bounds() {
        var log = DidLog()
        let old = Self.now.addingTimeInterval(-31 * 86_400)
        log.add([DidEntry(at: old, skill: "weather", result: .done, source: .phone)], now: old)
        log.add([DidEntry(at: Self.now, skill: "music", result: .done, source: .phone)], now: Self.now)
        #expect(log.entries.map(\.skill) == ["music"])
        log.add((0..<600).map { _ in DidEntry(at: Self.now, skill: "facts", result: .done, source: .phone) }, now: Self.now)
        #expect(log.entries.count == DidLog.maxEntries)
        #expect(log.entries.allSatisfy { $0.skill == "facts" })
    }

    @Test("a detail never keeps a secret, a second line, or more than 60 characters")
    func clean() {
        #expect(DidLog.clean("pasta") == "pasta")
        #expect(DidLog.clean("  ") == nil)
        #expect(DidLog.clean("Bearer abc") == nil)
        #expect(DidLog.clean("my password is hunter2") == nil)
        #expect(DidLog.clean("call AbCdEfGhIjKlMnOpQrStUv") == nil)
        #expect(DidLog.clean("one\ntwo") == "one two")
        let long = String(repeating: "a b ", count: 40)
        #expect(DidLog.clean(long)?.count == DidLog.maxDetail)
    }

    @Test("the evening recap counts what she did today and says what didn't work")
    func recap() {
        var log = DidLog()
        let yesterday = Self.now.addingTimeInterval(-86_400)
        log.add([DidEntry(at: yesterday, skill: "music", result: .done, source: .phone)], now: yesterday)
        log.add([DidEntry(at: Self.now, skill: "reminder", result: .done, source: .phone),
                 DidEntry(at: Self.now, skill: "reminder", result: .done, source: .watch),
                 DidEntry(at: Self.now, skill: "weather", result: .done, source: .phone),
                 DidEntry(at: Self.now, skill: "facts", result: .failed, source: .phone),
                 DidEntry(at: Self.now, skill: "shortcuts", result: .asked, source: .phone)], now: Self.now)
        #expect(log.recap(Self.now, calendar: Self.utc)
                == "Today I did: set a reminder ×2, weather. These didn't work: facts.")
        #expect(log.day(Self.now, calendar: Self.utc).count == 5)
        #expect(DidLog().recap(Self.now, calendar: Self.utc) == nil)
        #expect(log.recap(Self.now.addingTimeInterval(86_400), calendar: Self.utc) == nil)
    }

    @Test("the log is a private file Delete All removes")
    func privateFile() throws {
        #expect(PrivateFiles.did == DidLog.fileName)
        #expect(PrivateFiles.all.contains(DidLog.fileName))
        var log = DidLog()
        log.add([DidEntry(at: Self.now, skill: "timer", result: .done, source: .siri, turn: "t", detail: "eggs")], now: Self.now)
        let back = try JSONDecoder().decode(DidLog.self, from: JSONEncoder().encode(log))
        #expect(back == log)
    }
}
