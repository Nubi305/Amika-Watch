import Testing
@testable import AmikaCore

/// Round 53 (recall_care._P_RHET, _P_CUE, _P_QUICK): tier 2 shuts on rhetorical self-questions and opens on
/// forgetting cues, either-ors and "quick," before a phrase of his.
@Suite("Recall round 53: rhetorical self-questions shut, forgetting cues open")
struct RecallRound53Tests {
    static func opens(_ t: String) -> Bool { BrainRecallCare.asks(t) || BrainRecallCare.asksWide(t) }

    @Test(arguments: [
        "where did all my thirties go", "Where's my patience gone lately?", "what was I expecting honestly",
        "who were we fooling", "what am I doing with my time", "how did we get ourselves into this one",
        "when will I ever get it right", "how many times do I have to tell him",
        "what did I do to deserve a Monday like this", "where did we go wrong", "when did my knees get so creaky",
        "who even am I these days",
    ])
    func rhetoricalStaysShut(_ text: String) { #expect(!Self.opens(text)) }

    @Test(arguments: [
        "where did my reading glasses go", "what was I meant to get for my cousin's party", "where did I put the car keys",
        "who was I supposed to call back about the gutter", "where did I leave my bike lock",
        "drawing a blank on my aunt's postcode", "my brother's shoe size, it's gone", "quick, our vet's phone number",
        "was it march or april we moved in", "how tall is my son now, what did I tell you",
    ])
    func realAsksOpen(_ text: String) { #expect(Self.opens(text)) }

    @Test(arguments: ["He was a welder, I think.", "You're B positive.", "It's £640 a month.", "Could it be Fernway Lodge?",
                      "Maple's at 9 kilos.", "I think she's a florist."])
    func valueAfterTheShapeGoes(_ reply: String) {
        #expect(BrainRecallCare.claims(reply, BrainRecallCare.Ground(["What does he do?"]), first: true))
    }

    @Test(arguments: ["That's a lonely feeling.", "What's the loudest thought?", "Was it somewhere warm?",
                      "It's rarely one wrong turn.", "You're probably just tired.", "Which is a crime, honestly.",
                      "Hate is a big word.", "It's at 6:50 tomorrow morning."])
    func talkAndHerQuestionsAreNoClaim(_ reply: String) {
        let ground = BrainRecallCare.Ground(["What time is my train?", "My train is at 6:50 tomorrow"])
        #expect(!BrainRecallCare.claims(reply, ground, first: false))
    }
}
