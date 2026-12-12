import Foundation
import Testing
@testable import AmikaCore

// Round 30, bug 29-a (the lead's blind round): a time said as two numbers with a space ("3 45") was booked on the hour,
// and her line said the hour. Now it is read as hour and minutes; where the minutes cannot be read ("10 9"), she says
// so and books nothing. The lines are made up here.
@Suite struct HandsRound30TimeTests {
    let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)

    func reply(_ s: String) -> HandsReply? {
        Hands.intent(s).flatMap { Hands.reply(to: s, intent: $0, clock: clock, ledger: HandsLedger(), id: "x") }
    }

    @Test(arguments: [("set an alarm for 3 45", "3:45pm"), ("set an alarm for 6 30 am", "6:30am"), ("wake me up at 7 15", "7:15am"),
                      ("remind me at 4 30 to call mom", "4:30pm"), ("remind me at 4 30 pm to stretch", "4:30pm"),
                      ("set an alarm for seven 15", "7:15pm"), ("set an alarm for 6 05", "6:05pm"),
                      ("set an alarm for 6 30 tomorrow", "6:30am"), ("set an alarm for 12 30 pm", "12:30pm"),
                      ("remind me at 9 15 tomorrow to run", "9:15am")])
    func twoNumbersAreHourAndMinutes(_ said: String, _ time: String) throws {
        let r = try #require(reply(said))
        #expect(r.text.contains(time), "\(said): \(r.text)")
        guard case .book(let b)? = r.actions.first else { Issue.record("\(said): nothing booked"); return }
        let minute = Calendar(identifier: .gregorian).dateComponents(in: clock.timeZone, from: Date(timeIntervalSince1970: b.fireAt)).minute
        #expect(minute == Int(time.split(separator: ":")[1].prefix(2)), "\(said)")
    }

    @Test(arguments: ["set an alarm for 10 9", "remind me at 6 75 to eat", "wake me up at 7 5"])
    func unreadableMinutesBookNothing(_ said: String) throws {
        let r = try #require(reply(said))
        #expect(r.actions.isEmpty)
        #expect(r.text == HandsLine.unreadableMinutes)
    }

    @Test func aLengthIsNotATime() {
        #expect(!HandsReminder.unreadableMinutes("set a timer for 2 5 minutes"))
        #expect(!HandsReminder.unreadableMinutes("remind me at 5 to call mom"))
        #expect(!HandsReminder.unreadableMinutes("set an alarm for 3:45"))
    }
}
