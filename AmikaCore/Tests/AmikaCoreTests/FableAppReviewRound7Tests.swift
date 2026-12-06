// Review docs/reviews/fable-app.md, round 7 (fable-review-app), copied from claude/v15-fable-review-app 65a2e1c.
// Copy into AmikaCore/Tests/AmikaCoreTests/ to run. Made-up words only.
import Testing
@testable import AmikaCore

@Suite struct FableAppReviewRound7Tests {
    // The 4-word window from the other side: requests for the Mac's tools that 2537017 read as the Mac's and
    // d1bc04f reads as talk, because the ordinary-talk word ("meeting", "email", "appointment") comes more than
    // four words after the request phrase. With the Mac there, the request never reaches it: her mind on the iPhone
    // answers a request it has no tools for.
    @Test(arguments: [
        "Send a short note to my manager saying I will miss the meeting",
        "Did I get anything from the bank in my email",
        "Find my notes from the last time I talked to the doctor about the appointment",
    ])
    func aRequestWithItsThingLateIsStillTheMacs(words: String) {
        #expect(MacNeed.of(words) != nil, "no longer read as a request for the Mac")
    }

    // B2 (the lead, after the reviewer's blind round 12 on the hands): a read of his calendar is the iPhone's hands'
    // or talk, never the Mac's; only a write (add, move, cancel, schedule…) is. These two were the Mac's in round 7.
    @Test(arguments: [
        "Can you check if I have a free hour before my 3 o'clock meeting",
        "Do I have to bring anything to the meeting on my calendar tomorrow",
    ])
    func aReadOfHisCalendarIsNotTheMacs(words: String) {
        #expect(MacNeed.of(words) == nil)
        print("B2 calendar read, the hands take it: \(Hands.intent(words) != nil): \(words)")
    }

    // The same window from the talk side: what is still read as a request (2 of 10 new sentences; it was 6 of 10).
    @Test(arguments: [
        "Tell me the truth about the meeting, was I wrong",
        "Do I have anyone, the news never stops",
    ])
    func talkWithNoRequestIsNotTheMacs(words: String) {
        #expect(MacNeed.of(words) == nil, "read as a request for the Mac: \(String(describing: MacNeed.of(words)))")
    }
}
