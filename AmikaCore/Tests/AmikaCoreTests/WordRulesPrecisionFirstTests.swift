// The lead's decision after app review rounds 9 and 10 (D-422): the word rules are precision-first. A rule takes a
// turn from her mind only on a clear order; talk read as a request outranks a request missed. Round 9 widened MacNeed
// ("an ask is a request whatever its verb", "will it", rain and snow as weather) to take four requests, and round 10
// showed the cost on a fresh set: six lines of talk read as requests. The widening is backed out. The four requests
// go to her mind, which says what she cannot do from the iPhone; they are counted here, not asserted, so the number
// is printed with every run. Every sentence is made up.
import Testing
@testable import AmikaCore

@Suite("Word rules are precision-first (app review rounds 9 and 10)")
struct WordRulesPrecisionFirstTests {
    /// Round 10: six lines of talk that MacNeed read as requests after round 9's widening. With it backed out, one was
    /// still read as mail ("would you send…"); the transfer-verb class rule (send, forward, reply, write to: mail only
    /// with mail in the clause) takes it back, so the bound is 0 of 6.
    @Test func roundTensTalkIsNotARequestForTheMac() {
        let talk = ["Will it rain on my whole life", "Let me know when the storm in my head passes",
                    "Could you be my alarm clock for feelings", "Is it going to storm between me and my dad again",
                    "Will it snow in hell before he says sorry", "Would you send me away too"]
        let taken = talk.filter { MacNeed.of($0) != nil }
        print("WORD-RULES round 10 talk read as a request by MacNeed: \(taken.count) of \(talk.count): \(taken)")
        #expect(taken.isEmpty, "talk read as a request: \(taken)")
    }

    /// Round 9: requests neither MacNeed nor the iPhone's hands take. Her mind answers them (BrainChoice's phone
    /// note: she says what she cannot do here). Printed, so a later rule or a learned intent head shows its gain.
    @Test func theRoundNineRequestsAreCounted() {
        let requests = ["Would you put lunch with Dana on my calendar", "We need you to check the weather for Saturday",
                        "Let me know if my mom emailed", "Is it going to rain tonight"]
        let taken = requests.filter { MacNeed.of($0) != nil || Hands.intent($0) != nil }
        print("WORD-RULES round 9 requests taken by a rule: \(taken.count) of \(requests.count)")
        #expect(taken.count <= requests.count)
    }
}
