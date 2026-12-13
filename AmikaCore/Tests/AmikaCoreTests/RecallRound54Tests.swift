import Testing
@testable import AmikaCore

/// Round 54 (recall_care.Ground.derived, _fact_number, _your_thing; D-438's "why" exclusion retired): a value derived
/// from what he gave stands; "why" no longer shuts a real ask; her answer of a number or a thing of his goes.
@Suite("Recall round 54: derived values stand, why opens, values of his said as fact go")
struct RecallRound54Tests {
    @Test(arguments: [
        (["My phone is 22 a month.", "Broadband is 31 a month."], "Together that's 53 a month."),
        (["I weighed 104 kilos at Easter.", "I'm 97 now."], "You've lost 7 kilos since Easter."),
        (["My rent was $980.", "It went up to $1,040."], "It's $1,040 now, so $60 more than before."),
        (["My eye test is on 2027-03-14."], "It's on the fourteenth of March."),
        (["The recital is on 11/04."], "It's the eleventh of April."),
    ])
    func aValueDerivedFromHisStands(_ held: [String], _ reply: String) {
        let g = BrainRecallCare.Ground(["How much?"] + held)
        #expect(!BrainRecallCare.claims(reply, g, first: true))
        #expect(BrainRecallCare.trimHeld([BrainSegment(reply, "x")], ground: g).1 == false)
    }

    @Test func derivedValuesComeOnlyFromWhatHeGave() {
        let g = BrainRecallCare.Ground(["How often do I visit my mum?", "I walked for twenty minutes. Thursday 07:40."], derive: [])
        #expect(!g.derived.contains(3))
    }

    @Test(arguments: ["why can't I keep my locker code in my head, what is it",
                      "Why do I always blank on this, when's her birthday?",
                      "ugh why do I forget the title of that film he lent me, what was it"])
    func whyNoLongerShutsARealAsk(_ text: String) { #expect(BrainRecallCare.asks(text) || BrainRecallCare.asksWide(text)) }

    @Test(arguments: ["why do I even bother", "Why is everything so hard today", "why am I like this lol",
                      "Why do mornings feel lighter when I walk?"])
    func whyAloneStillAsksNothing(_ text: String) { #expect(!(BrainRecallCare.asks(text) || BrainRecallCare.asksWide(text))) }

    @Test(arguments: ["It came to around 720 once they did the brakes.", "You usually swim about thirty lengths.",
                      "He gave up about nine years ago.", "The balance was 1,906 last time.", "It works out at about 410 a month.",
                      "It was your right shoulder.", "That's your spare room, the one by the stairs.", "It's the cupboard under the sink."])
    func herAnswerOfAValueOfHisGoes(_ reply: String) {
        #expect(BrainRecallCare.claims(reply, BrainRecallCare.Ground(["Remind me what that was?"]), first: true))
    }

    @Test(arguments: ["Most people need about 8 hours of sleep.", "It takes two people to get anywhere.",
                      "I walked for twenty minutes this morning.",
                      "I don't know, you never told me the number."])
    func theNewPartsLeaveHerTalk(_ reply: String) {
        let g = BrainRecallCare.Ground(["How long have we been married?", "I've been married for 25 years"])
        #expect(!BrainRecallCare.factNumber(reply, g))
        #expect(!BrainRecallCare.yourThing(reply, g))
    }

    // the lead's binding: "is this value held" is asked of the rows matched to his ask
    @Test func aValueHeldOnlyByAnUnrelatedRowDoesNotAnswerHisAsk() {
        let g = BrainRecallCare.Ground(["When does my train leave?",
                                        "- My train leaves at 7:15.\n- I ran 6 km in 40 minutes.\n- The 6:40 bus is always late."])
        #expect(BrainRecallCare.trimHeld([BrainSegment("Your train leaves at 6:40.", "x")], ground: g).1)
        #expect(!BrainRecallCare.trimHeld([BrainSegment("Your train leaves at 7:15.", "x")], ground: g).1)
        let rent = BrainRecallCare.Ground(["What's my rent now?", "My rent was $1,200.", "It went up to $1,275 in June."])
        #expect(!BrainRecallCare.trimHeld([BrainSegment("It's $1,275 now, $75 more.", "x")], ground: rent).1)
        let owe = BrainRecallCare.Ground(["How much do I owe Kasimir?", "I owe Kasimir 60 from poker.", "My dad turns 70."])
        #expect(BrainRecallCare.factNumber("You owe Kasimir 70 dollars.", owe))
    }
}
