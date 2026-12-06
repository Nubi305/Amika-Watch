// Review of claude/v15-easy-setup d281946 (docs/reviews/fable-app.md, "Easy setup"). Made-up inputs only.
// These fail on d281946 on purpose: each is one finding of the review. Not fixes.
import Foundation
import Testing
@testable import AmikaCore

@Suite("Fable review, easy setup: an iPhone and a Watch, no Mac")
struct FableAppReviewEasySetupTests {
    private let link = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)

    /// E1. Her mind's step, Later, no Mac: the flow finishes as Demo Mode (OnboardingFlow.isLive is false), and Demo
    /// Mode's words on every tab and on the Watch tell them to connect the Bridge, which the default path never names.
    @Test func laterWithNoMacIsNeverToldToConnectTheBridge() {
        let demo = DemoMode.shouldUse(bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false, mindChosen: false)
        let words = [DemoMode.banner, DemoMode.greeting, DemoMode.watchLine]
        #expect(!demo || words.allSatisfy { !$0.contains("Bridge") })
    }

    /// E2. First run finished with Later: the Watch must not say "Finish setup on your iPhone" from then on.
    @Test func afterLaterTheWatchDoesNotKeepSayingFinishSetup() {
        let stage = SetupStage.of(firstRunDone: true, mind: .notAsked(bytes: 2_489_757_856), macPaired: false, readySince: 0)
        let aMonthOn = Date(timeIntervalSince1970: 86_400 * 30)
        #expect(SetupWatchLine.text(stage, now: aMonthOn) != SetupWatchLine.finish)
    }

    /// E3. The Watch's answer comes back after the 8 seconds: the round trip happened, so the row is "Connected."
    @Test func aLateAnswerStillCounts() {
        var hello = SetupHello()
        let start = Date(timeIntervalSince1970: 1_000)
        #expect(hello.send(link: link, id: "h1", now: start) != nil)
        hello.tick(now: start.addingTimeInterval(SetupHello.timeout + 1))
        hello.received(ackFor: "h1", now: start.addingTimeInterval(SetupHello.timeout + 2))
        #expect(hello.connected)
    }

    /// E4. Before any hello was sent the Watch row must not say the Watch is "not answering".
    @Test func beforeTheFirstHelloNothingSaysNotAnswering() {
        let status = SetupStatus(SetupInputs(mind: .ready, watch: link, hello: .idle, mac: .notPaired, expiry: .unknown),
                                 now: Date(timeIntervalSince1970: 1_000))
        #expect(status.row(.watch)?.line.contains("not answering") == false)
    }
}
