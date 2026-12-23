import Foundation
import Testing
@testable import AmikaCore

// awake-2 step 6 (ruling D-27852): a reminder that comes due with the app open is said in Chat, with its own words,
// and its banner shows them by default. Fixed clock (R-024); made-up reminders.

private let ny = TimeZone(identifier: "America/New_York")!
private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }
private let due = at("2026-12-03T11:20:00-05:00")
private func reminder(_ text: String, id: String = "r1", kind: HandsBooking.Kind = .reminder) -> HandsBooking {
    HandsBooking(id: id, kind: kind, fireAt: due.timeIntervalSince1970, text: text)
}

@Suite("A reminder that comes due is said in Chat with its own words (D-27852)")
struct ReminderSaidTests {
    @Test func herLineIsTheTimeAndTheirWords() {
        // the person's own case: "Remind me in two minutes that this is a test."
        #expect(ReminderSaid.line(text: "this is a test", fireAt: due, timeZone: ny) == "It's 11:20. This is a test.")
        #expect(ReminderSaid.line(text: "call my mom", fireAt: due, timeZone: ny) == "It's 11:20. Time to call your mom.")
        #expect(ReminderSaid.line(text: "the made-up meeting", fireAt: due, timeZone: ny) == "It's 11:20. The made-up meeting.")
        #expect(ReminderSaid.line(text: "  ", fireAt: due, timeZone: ny) == "It's 11:20. Here's your reminder.")
        #expect(ReminderSaid.line(text: "take out the bins.", fireAt: at("2026-12-03T12:00:00-05:00"), timeZone: ny)
                == "It's noon. Time to take out the bins.")
        // never the placeholder iOS shows for a hidden preview
        #expect(!ReminderSaid.line(text: "this is a test", fireAt: due, timeZone: ny).contains(HerReminder.hiddenPreviewsPlaceholder))
    }

    @Test func sheSaysAReminderThatHasComeDueAndNotAnOldOneOrATimer() {
        let r = reminder("this is a test")
        #expect(ReminderSaid.says(r, now: due))
        #expect(ReminderSaid.says(r, now: due.addingTimeInterval(-3)), "the banner may show a moment early")
        #expect(!ReminderSaid.says(r, now: due.addingTimeInterval(-60)), "not before its time")
        #expect(ReminderSaid.says(r, now: due.addingTimeInterval(3 * 3600)), "a tap some hours on still opens her on it")
        #expect(!ReminderSaid.says(r, now: due.addingTimeInterval(ReminderSaid.fresh)))
        #expect(!ReminderSaid.says(reminder("pasta", kind: .timer), now: due))
        #expect(!ReminderSaid.says(reminder("wake up", kind: .alarm), now: due))
    }

    @Test func theNotificationAndTheTapFindTheirReminderOnce() {
        let r = reminder("this is a test")
        let other = reminder("water the fern", id: "r2")
        let ledger = HandsLedger(items: [other, r, reminder("pasta", id: "t1", kind: .timer)])
        #expect(ReminderSaid.booking(notification: r.notificationId, in: ledger, now: due) == r)
        #expect(ReminderSaid.booking(item: NeedsYouList.reminderId(r), in: ledger, now: due) == r)
        // a follow-up's id, a timer's, anything else: nothing is said
        #expect(ReminderSaid.booking(notification: r.notificationId + "-again-1", in: ledger, now: due) == nil)
        #expect(ReminderSaid.booking(notification: "amika-first-morning", in: ledger, now: due) == nil)
        #expect(ReminderSaid.booking(item: "reminder:nope:1", in: ledger, now: due) == nil)
        // one Chat line for each ring of each reminder
        #expect(ReminderSaid.chatId(r) != ReminderSaid.chatId(other) && ReminderSaid.chatId(r).hasPrefix(ReminderSaid.prefix))
        var moved = r
        moved.fireAt += 600
        #expect(ReminderSaid.chatId(moved) != ReminderSaid.chatId(r))
    }

    @Test func theBannerShowsTheWordsUnlessTheySwitchedThemOff() {
        #expect(!HerReminder.hidesWords(setting: nil, iosShowsPreviews: false, keepOffAll: false))
        #expect(!HerReminder.hidesWords(setting: nil, iosShowsPreviews: nil, keepOffAll: false))
        #expect(HerReminder.hidesWords(setting: HerReminder.hideWords, iosShowsPreviews: true, keepOffAll: false))
        #expect(HerReminder.hidesWords(setting: nil, iosShowsPreviews: true, keepOffAll: true))
        // the banner's body with the default: their words, not "something"
        let body = HerReminder.line(id: "r1", text: "this is a test", fireAt: due, timeZone: ny, style: .init(hideWords: false))
        #expect(body.contains("this is a test") && !body.contains("something"))
    }
}

// The app's files are not built on Linux: the glue is read from its source.
@Suite("A reminder said in Chat, in the app (D-27852)")
struct ReminderSaidSourceTests {
    private func file(_ path: String) throws -> String {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func aRingWithTheAppOpenAndATapBothSayIt() throws {
        let notes = try file("AmikaPhone/Services/Notifications.swift")
        #expect(notes.contains("PhoneReminderSaid.rang(identifier: identifier, model: me.model) { me.speech.speak($0) }"))
        let opened = try #require(notes.range(of: "PhoneHands.shared.reminderOpened(item: item)"))
        let said = try #require(notes.range(of: "PhoneReminderSaid.opened(item: item, model: model)"))
        let tab = try #require(notes.range(of: "AppNavigator.shared.tab = .chat", range: said.upperBound..<notes.endIndex))
        #expect(opened.lowerBound < said.lowerBound && notes.distance(from: said.upperBound, to: tab.lowerBound) < 200)
    }

    @Test func itIsSaidOnceNotInADeleteAllAndNeverByHerModel() throws {
        let glue = try file("AmikaPhone/Interaction/PhoneReminderSaid.swift")
        #expect(glue.contains("guard !model.chat.contains(where: { $0.turnId == id }) else { return }"))
        #expect(glue.contains("!PhoneIntentDoor.deleting, ReminderSaid.says(booking, now: now)"))
        #expect(glue.contains("model.addHerRungLines([(id: id, text: line, at: at)])"))
        // aloud only with her voice on, and not in a care episode
        #expect(glue.contains("if let speak, model.settings.phoneVoice, !SpeaksFirstPhone.careEpisode(at: Date()) { speak(line) }"))
        for word in ["PhoneHerMind", "respond(", "generate(", "UserDefaults"] {
            #expect(!glue.contains(word), "the reminder's line needs no mind of hers and keeps nothing: \(word)")
        }
    }

    @Test func theUITestHookIsDebugOnly() throws {
        let glue = try file("AmikaPhone/Interaction/PhoneReminderSaid.swift")
        let hook = try #require(glue.range(of: "static func uiTestDue"))
        let debug = try #require(glue.range(of: "#if DEBUG"))
        #expect(debug.lowerBound < hook.lowerBound)
        #expect((try file("AmikaPhoneUITests/ReminderSaidUITests.swift")).contains("-AmikaUITestReminderDue"))
    }
}
