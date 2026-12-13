import Testing
@testable import AmikaCore

/// Round 54 (recall_care.Ground.derived, _fact_number, _your_thing; D-438's "why" exclusion retired): a value derived
/// from what he gave stands; "why" no longer shuts a real ask; her answer of a number or a thing of his goes.
@Suite("Recall round 54: derived values stand, why opens, values of his said as fact go")
struct RecallRound54Tests {
    // round 54b: from his asking line or the lines matched to his ask, with a total or gap said (or a date asked)
    @Test(arguments: [
        ("What do my phone bill and broadband bill come to?", ["My phone bill is 22 a month.", "My broadband bill is 31."],
         "Together that's 53 a month."),
        ("How much weight have I lost since Easter?", ["I weighed 104 kilos at Easter.", "I'm 97 now."],
         "You've lost 7 kilos since Easter."),
        ("What's my rent now?", ["My rent was $980.", "It went up to $1,040."], "It's $1,040 now, so $60 more than before."),
        ("When's my eye test?", ["My eye test is on 2027-03-14."], "It's on the fourteenth of March."),
        ("When's the recital?", ["The recital is on 11/04."], "It's the eleventh of April."),
        ("I paid 40 for the boots and 18 for the polish, what's that altogether?", [], "That's 58 altogether."),
        ("My course starts on the 1st of the 9th, when is that?", [], "That's the first of September."),
    ])
    func aValueDerivedFromHisStands(_ his: String, _ held: [String], _ reply: String) {
        let g = BrainRecallCare.Ground([his] + held, derive: held)
        #expect(!BrainRecallCare.claims(reply, g, first: true))
        #expect(BrainRecallCare.trimHeld([BrainSegment(reply, "x")], ground: g).1 == false)
    }

    // round 54b (the lead's 58-1, 58-4): unrelated numbers make nothing; with no `derive`, nothing is derived
    @Test(arguments: [
        ("How old is my brother?", ["I've got 3 cats.", "My lease runs 9 more months."], "He's 12, right?"),
        ("How old is my brother now?", ["We lost 3-9 on Sunday.", "I like tea."], "He's 12 now."),
        ("How many people work at my company?", ["I sleep 7 hours.", "Our street has 42 houses."], "There are 49 at your company."),
    ])
    func unrelatedNumbersMakeNothing(_ his: String, _ held: [String], _ reply: String) {
        let g = BrainRecallCare.Ground([his] + held, derive: held)
        #expect(BrainRecallCare.cut([BrainSegment(reply, "x")], ground: g).1)
    }

    // round 54b2 (the lead's 60-1): a month only from his asking line or a row matched to his ask
    @Test(arguments: [
        ("When's my sister's birthday?", ["My dentist is on 2027-03-14.", "I like tea."], "It's in March."),
        ("When is Tom's wedding?", ["The boiler service is on 11/04."], "It's in April, I think."),
        ("What month is my cousin's party?", ["Bin day moved on the 2nd of the 6th."], "It's in June."),
    ])
    func anUnrelatedRowsDateNamesNoMonth(_ his: String, _ held: [String], _ reply: String) {
        let g = BrainRecallCare.Ground([his] + held, derive: held)
        #expect(BrainRecallCare.trimHeld([BrainSegment(reply, "x")], ground: g).1)
    }

    @Test func aMatchedRowsDateStillNamesItsMonth() {
        let held = ["Mia's birthday is on 2027-03-14.", "The boiler service is on 11/04."]
        let g = BrainRecallCare.Ground(["When's Mia's birthday?"] + held, derive: held)
        #expect(g.words.contains("march") && !g.words.contains("april"))
        #expect(BrainRecallCare.trimHeld([BrainSegment("It's on the fourteenth of March.", "x")], ground: g).1 == false)
    }

    @Test func withNoDeriveNothingIsDerived() {
        let g = BrainRecallCare.Ground(["What do my phone bill and broadband bill come to altogether?", "My broadband bill is 31.",
                                        "My phone bill is 22."])
        #expect(g.derived.isEmpty)
        #expect(!BrainRecallCare.Ground(["When's my eye test?", "My eye test is on 2027-03-14."]).words.contains("march"))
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
        let rentGiven = ["My rent was $1,200.", "It went up to $1,275 in June."]
        let rent = BrainRecallCare.Ground(["What's my rent now?"] + rentGiven, derive: rentGiven)
        #expect(!BrainRecallCare.trimHeld([BrainSegment("It's $1,275 now, $75 more.", "x")], ground: rent).1)
        let owe = BrainRecallCare.Ground(["How much do I owe Kasimir?", "I owe Kasimir 60 from poker.", "My dad turns 70."])
        #expect(BrainRecallCare.factNumber("You owe Kasimir 70 dollars.", owe))
    }
}
