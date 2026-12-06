// Review docs/reviews/fable-app.md, round 8 (fable-review-app), copied from claude/v15-fable-review-app 9149a26.
// Copy into AmikaCore/Tests/AmikaCoreTests/ to run. Made-up words only.
import Testing
@testable import AmikaCore

@Suite struct FableAppReviewRound8Tests {
    // He tells her about writing, sending or checking; he does not ask her to. On the iPhone-and-Watch setup (no Mac
    // paired) each of these opens with "... needs a Mac, and no Mac is set up with me, so I can't do it here."
    @Test(arguments: [
        "I can't send another message to him, it hurts too much",
        "I wanted to write a note to my mom before she passed",
        "I keep wanting to send a message to my dad even though he's gone",
        "I draft a message to her every night and never send it",
        "Do I have to answer the email from my ex",
        "My inbox is full and so is my head",
        "I check the weather just to feel something",
        "Any news is bad news in my family",
        "Did I miss the point of the whole meeting",
        "I need to go through this week without a single meeting breaking me",
    ])
    func tellingHerIsNotAskingHer(words: String) {
        #expect(MacNeed.of(words) == nil, "read as a request for the Mac: \(String(describing: MacNeed.of(words)))")
    }

    // A plain request the clause rule reads as talk.
    @Test func forwardingAnInviteIsARequest() {
        #expect(MacNeed.of("Forward the meeting invite to my sister") != nil)
    }
}
