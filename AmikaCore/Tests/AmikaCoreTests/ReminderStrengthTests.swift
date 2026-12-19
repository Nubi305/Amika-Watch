import Foundation
import Testing
@testable import AmikaCore

// Reminder strength (research idea #3). Made-up reminders; fixed clocks.

@Suite("reminders that land: strength")
struct ReminderStrengthTests {
    let ny = newYork()

    @Test func plainWordsAreGentle() {
        #expect(ReminderStrength.read("call Sam") == (.gentle, "call Sam"))
    }

    @Test func theirWordsPickTheStrengthAndLeaveTheThing() {
        #expect(ReminderStrength.read("call Sam and keep reminding me until I do it") == (.persistent, "call Sam"))
        #expect(ReminderStrength.read("take the made-up pills, nag me") == (.persistent, "take the made-up pills"))
        #expect(ReminderStrength.read("leave for the airport, make it an alarm") == (.urgent, "leave for the airport"))
        #expect(ReminderStrength.read("move the car even if I'm on silent") == (.urgent, "move the car"))
        #expect(ReminderStrength.read("the made-up meeting with a countdown") == (.firm, "the made-up meeting"))
    }

    @Test func urgentIsNeverChosenForThem() {
        for plain in ["wake up the dog", "the alarm company called", "ring Sam", "check the alarm panel"] {
            #expect(ReminderStrength.read(plain).strength == .gentle, "\(plain)")
        }
    }

    @Test func persistentComesBackWithinBoundsAndIsCapped() {
        let t0 = at(2027, 4, 1, 9, 0, ny).timeIntervalSince1970
        let times = ReminderStrength.followUps(fireAt: t0)
        #expect(times.count == ReminderStrength.maxFollowUps)
        #expect(times.first == t0 + 600 && times.last == t0 + 3600)
        #expect(ReminderStrength.followUps(fireAt: t0, every: 60).first == t0 + 300)
        #expect(ReminderStrength.followUps(fireAt: t0, every: 7200).first == t0 + 1800)
        #expect(ReminderStrength.every(in: "keep reminding me every 15 minutes") == 900)
        #expect(ReminderStrength.every(in: "keep reminding me every 1 minutes") == 300)
        #expect(ReminderStrength.followUpIds("amika-reminder-b1", cap: 2) == ["amika-reminder-b1-again1", "amika-reminder-b1-again2"])
    }

    @Test func aFirmCountdownStartsBeforeItIsDueWithinReach() {
        let now = at(2027, 4, 1, 9, 0, ny)
        #expect(ReminderStrength.countdownStart(fireAt: at(2027, 4, 1, 12, 0, ny), now: now) == at(2027, 4, 1, 11, 45, ny))
        #expect(ReminderStrength.countdownStart(fireAt: at(2027, 4, 1, 9, 10, ny), now: now) == now)
        #expect(ReminderStrength.countdownStart(fireAt: at(2027, 4, 1, 18, 0, ny), now: now) == nil)  // past 8 h
        #expect(ReminderStrength.countdownStart(fireAt: at(2027, 4, 1, 8, 0, ny), now: now) == nil)
    }

    @Test func sheSaysHowItWillLand() {
        #expect(ReminderStrength.gentle.confirmation == nil)
        #expect(ReminderStrength.persistent.confirmation == "I'll keep reminding you until you mark it done.")
    }
}

@Suite("reminders that land: from their words to the booking")
struct ReminderStrengthBookingTests {
    let ny = newYork()

    func reply(_ said: String) -> HandsReply? {
        let clock = HandsClock(now: at(2027, 4, 1, 9, 0, newYork()), timeZone: newYork().timeZone)
        guard let intent = Hands.intent(said) else { return nil }
        return Hands.reply(to: said, intent: intent, clock: clock, ledger: HandsLedger(), id: "b1")
    }

    func booking(_ r: HandsReply?) -> HandsBooking? {
        r?.actions.compactMap { if case .book(let b) = $0 { b } else { nil } }.first
    }

    @Test func aPersistentReminderIsBookedWithItsWordsAndSaysSo() throws {
        let r = reply("remind me at 5pm to call the made-up plumber and keep reminding me until I do it")
        let b = try #require(booking(r))
        #expect(b.strength == .persistent)
        #expect(b.text == "call the made-up plumber")
        #expect(r?.text.hasSuffix("I'll keep reminding you until you mark it done.") == true)
    }

    @Test func aPlainReminderIsAsBefore() throws {
        let b = try #require(booking(reply("remind me at 5pm to call the made-up plumber")))
        #expect(b.strength == nil && b.every == nil)
    }

    @Test func anOlderLedgerReadsAndAStrengthSurvivesASnooze() throws {
        let old = #"{"id":"b1","kind":"reminder","fireAt":100,"text":"x"}"#
        let b = try JSONDecoder().decode(HandsBooking.self, from: Data(old.utf8))
        #expect(b.strength == nil)
        let urgent = HandsBooking(id: "b2", kind: .reminder, fireAt: 100, text: "y", strength: .urgent)
        let now = at(2027, 4, 1, 9, 0, ny)
        let again = NeedsYouList.rebooked(source: "b2", at: now.timeIntervalSince1970 + 600, fired: [urgent], now: now)
        #expect(again?.strength == .urgent)
        #expect(HandsBooking(id: "b3", kind: .reminder, fireAt: 1, text: "z", strength: .gentle).strength == nil)
    }
}

@Suite("reminders that land: a booking's strength")
struct ReminderStrengthRingsTests {
    let fire: TimeInterval = 1_806_000_000  // a fixed made-up time (R-024)

    func note(_ b: HandsBooking) -> ReminderNotification {
        ReminderNotification(identifier: b.notificationId, fireDate: Date(timeIntervalSince1970: b.fireAt),
                             title: "Amika", body: "Water the made-up fern.")
    }

    @Test func urgentRemindersAndAlarmsRingGentleOnesDoNot() {
        #expect(HandsBooking(id: "a", kind: .reminder, fireAt: fire, text: "x", strength: .urgent).rings)
        #expect(HandsBooking(id: "b", kind: .alarm, fireAt: fire, text: "x").rings)
        #expect(!HandsBooking(id: "c", kind: .reminder, fireAt: fire, text: "x").rings)
        #expect(!HandsBooking(id: "d", kind: .reminder, fireAt: fire, text: "x", strength: .persistent).rings)
    }

    @Test func persistentFollowUpsAreCappedSpacedAndUnderTheirOwnIds() {
        let b = HandsBooking(id: "p", kind: .reminder, fireAt: fire, text: "x", strength: .persistent, every: 20 * 60)
        let again = b.followUps(of: note(b))
        #expect(again.count == ReminderStrength.maxFollowUps)
        #expect(again.first?.fireDate == Date(timeIntervalSince1970: fire + 1200))
        #expect(again.last?.fireDate == Date(timeIntervalSince1970: fire + 1200 * Double(ReminderStrength.maxFollowUps)))
        #expect(again.map(\.identifier) == b.followUpIds)
        #expect(Set(b.allNotificationIds).count == 2 + 2 * ReminderStrength.maxFollowUps)  // each under either id
        #expect(again.allSatisfy { $0.body.hasPrefix("Still waiting: ") })
    }

    @Test func otherStrengthsHaveNoFollowUps() {
        for s in [ReminderStrength.gentle, .firm, .urgent] {
            let b = HandsBooking(id: "g", kind: .reminder, fireAt: fire, text: "x", strength: s)
            #expect(b.followUps(of: note(b)).isEmpty)
            #expect(b.allNotificationIds == [b.notificationId, b.rewriteNotificationId])
        }
    }
}
