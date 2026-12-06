// B2 (the lead, after the reviewer's blind round 12 on the hands): a timer, alarm or reminder word is never a need for
// the Mac on the iPhone (the hands book those; what they decline is talk or an unclear ask, for her mind), and a read
// of his calendar is not the Mac's either; a write of it is. The sentences follow the round's shapes and are made up.
import Testing
@testable import AmikaCore

@Suite struct MacNeedHandsWordsTests {
    @Test(arguments: ["Set a timer on how long I can keep pretending I'm fine",
                      "Set an alarm for the day I stop feeling this tired",
                      "Turn off the alarm bells in my head",
                      "Can you remind me why I even try",
                      "Set a timer", "Set an alarm", "Remind me"])
    func timerAlarmAndReminderWordsAreNeverTheMacs(_ words: String) {
        #expect(MacNeed.of(words) == nil, "\(words)")
    }

    @Test(arguments: ["Add lunch with Dana to my calendar", "Move my dentist appointment to Friday",
                      "Cancel the meeting with Theo tomorrow", "Schedule a call with my landlord on Monday",
                      "Set a meeting with the dentist for next Tuesday afternoon",
                      "Would you put lunch with Dana on my calendar"])
    func aWriteOfHisCalendarIsTheMacs(_ words: String) {
        #expect(MacNeed.of(words) == .tools, "\(words)")
    }

    @Test(arguments: ["Check my calendar for tomorrow", "Show me my schedule", "Read me my meetings for today"])
    func aReadOfHisCalendarIsNotTheMacs(_ words: String) {
        #expect(MacNeed.of(words) == nil, "\(words)")
    }

    @Test func mailWithAReminderInItIsStillMail() {
        #expect(MacNeed.of("Forward the reminder email to Dana") == .mail)
    }
}
