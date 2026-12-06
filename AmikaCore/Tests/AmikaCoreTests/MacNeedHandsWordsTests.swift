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

    /// The reviewer's blind set on c3ed22e2 (round 14, held out, not opened here): a line of talk that begins with
    /// setting an alarm among evening worries, and the turn-off of a named alarm, went to the Mac before B2.
    /// These are made-up lines of the same two shapes.
    @Test(arguments: ["Setting an alarm for six again and lying here wondering if any of it matters",
                      "Set my alarm, then I'll probably just lie awake worrying about the rent and Mom's tests",
                      "Set an alarm for 6 and tell me tomorrow won't be as bad as today",
                      "Turn off my gym alarm", "Turn off the alarm called school run",
                      "Switch off my 6:30 wake-up alarm", "Cancel my medication reminder",
                      // phone-hands round 5: what neither the hands nor the Mac can do (no Clock-app API) stays her mind's
                      "Turn off the alarm in the Clock app", "Stop the alarm that's ringing", "Snooze my alarm",
                      "Pause the timer", "Resume my timer", "Add five minutes to the timer",
                      "Make my 7am alarm repeat every weekday"])
    func anAlarmAmongWorriesAndANamedAlarmOffAreNeverTheMacs(_ words: String) {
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
