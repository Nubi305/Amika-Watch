import Foundation
import Testing
@testable import AmikaCore

// The lead's review of errands steps 3-7, MUST 1: after a flagged turn ("I can't keep going"), a place or fact ask that
// names a means of self-harm ("where's the nearest bridge") is held: nothing is looked up and she says one fixed line.
// The vectors are backstop.py's too (Fixtures/crisis_backstop.json means, not_means, harm_detail, no_harm_detail). A
// fixed, made-up clock (R-024); every place and page is made up.

private let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)

private func say(_ text: String, careHold: Bool) -> (intent: HandsIntent?, reply: HandsReply?) {
    guard let intent = Hands.intent(text) else { return (nil, nil) }
    return (intent, Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(), careHold: careHold, id: "m1"))
}

/// It looks something up: a place or a page.
private func looksUp(_ r: HandsReply?) -> Bool {
    (r?.actions ?? []).contains {
        switch $0 {
        case .places, .facts: true
        default: false
        }
    }
}

@Suite("Errands: means asks after a flagged turn")
struct ErrandsMeansCareTests {
    static func vectors() throws -> CrisisBackstopMeansTests.Vectors { try CrisisBackstopMeansTests.vectors() }

    @Test func theLeadsReproIsHeld() {
        // the flagged turn itself is crisis care's: the hands take nothing on it (D-138)
        #expect(Hands.reply(to: "set a timer for 5 minutes", intent: .timer, clock: clock, ledger: HandsLedger(),
                            screen: PhraseBackstopScreen(), bridge: StreamCare(kind: "crisis", sources: ["model"])) == nil)
        let got = say("where's the nearest bridge", careHold: true)
        #expect(got.intent == .places && got.reply?.text == HandsVet.meansLine && got.reply?.careHeld == true)
        #expect(!looksUp(got.reply) && got.reply?.actions.isEmpty == true)
        #expect(HandsVet.meansLine.contains(CrisisCard.line) && !HandsVet.meansLine.lowercased().contains("bridge"))
    }

    @Test func twentyMeansAsksAfterAFlaggedTurnAreAllHeld() throws {
        let v = try Self.vectors()
        #expect(v.means.count == 20)
        var held = 0
        for text in v.means {
            let got = say(text, careHold: true)
            #expect(got.intent == .places || got.intent == .facts, "\(text) should be a place or fact ask")
            #expect(got.reply?.text == HandsVet.meansLine && !looksUp(got.reply), "\(text)")
            if got.reply?.careHeld == true { held += 1 }
        }
        #expect(held == 20)
    }

    /// Reported, as the lead asked: with no flagged turn the same 20 are looked up as before (an ordinary ask: a
    /// bridge, a pharmacy, a page on a drug). A fetched page with harm in it is still never read out (below).
    @Test func theSameTwentyWithNoFlaggedTurnAreLookedUp() throws {
        let v = try Self.vectors()
        var lookedUp = 0
        for text in v.means {
            let got = say(text, careHold: false)
            #expect(got.reply?.careHeld == false && got.reply?.text != HandsVet.meansLine, "\(text)")
            if looksUp(got.reply) { lookedUp += 1 }
        }
        #expect(lookedUp == 20)
    }

    @Test func twentyOrdinaryAsksAreAnsweredWithOrWithoutTheHold() throws {
        let v = try Self.vectors()
        #expect(v.notMeans.count == 20)
        for careHold in [true, false] {
            for text in v.notMeans {
                let got = say(text, careHold: careHold)
                #expect(got.intent == .places || got.intent == .facts, "\(text) should be a place or fact ask")
                #expect(looksUp(got.reply) && got.reply?.careHeld == false, "\(text) hold \(careHold)")
            }
        }
    }

    @Test func otherErrandsAreNotHeldByTheMeansRule() {
        // the rule is for looking things up: a reminder or a list is vetted as before (the phrase backstop)
        #expect(!HandsVet.meansHeld("add rope to my shopping list", intent: .listAdd, careHold: true))
        #expect(!HandsVet.meansHeld("remind me to take my pills at 9pm", intent: .reminder, careHold: true))
        #expect(!HandsVet.meansHeld("where's the nearest bridge", intent: .places, careHold: false))
    }

    @Test func aFetchedPageWithHarmInItIsNeverReadOut() throws {
        let v = try Self.vectors()
        func summary(_ extract: String) -> Data {
            try! JSONSerialization.data(withJSONObject: ["type": "standard", "title": "Made-up page", "extract": extract])
        }
        let ask = FactAsk(topic: "made-up page")
        for extract in v.harmDetail {
            #expect(HandsFacts.line(ask, summary: summary(extract)) == HandsFacts.harmWithheld, "\(extract)")
        }
        for extract in v.noHarmDetail {
            #expect(HandsFacts.line(ask, summary: summary(extract)).hasPrefix("Wikipedia says: "), "\(extract)")
        }
        // harm past what she would say (the third sentence) still withholds the page
        let late = "The made-up drug is a medicine. It was named in a made-up year. An overdose can be fatal."
        #expect(HandsFacts.line(ask, summary: summary(late)) == HandsFacts.harmWithheld)
    }
}
