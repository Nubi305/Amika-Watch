import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md 9: once her mind is ready the Setup card on Home is one line.
@Suite("ship-fix 9: with her mind ready, Setup on Home is one line that opens the card")
struct SetupHomeLineTests {
    static let now = Date(timeIntervalSince1970: BrainMemoryStoreTests.monday)
    static let connected = SetupStatusTests.connected
    static let noWatch = WatchLink(supported: true, activated: true, paired: false, appInstalled: false, reachable: false)
    static let unsupported = WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false)

    private func status(_ mind: SetupMind, _ link: WatchLink, _ hello: SetupHello.State = .idle) -> SetupStatus {
        SetupStatus(SetupInputs(mind: mind, watch: link, hello: hello), now: Self.now)
    }

    @Test("Her mind ready and the Watch not answering: one line, the Watch's first sentence")
    func oneLine() {
        let line = status(.ready, Self.connected, .timedOut).homeLine
        #expect(line == "Apple Watch: Amika is on your Watch but not answering now")
        #expect(status(.ready, Self.noWatch).homeLine == "Apple Watch: No Apple Watch is paired with this iPhone")
        #expect(status(.ready, Self.connected, .idle).homeLine == "Apple Watch: Saying hello to your Watch...")
    }

    @Test("Her mind not ready yet: the whole card, no fold")
    func notBeforeHerMind() {
        #expect(status(.notAsked(bytes: 100), Self.connected, .timedOut).homeLine == nil)
        #expect(status(.downloading(done: 10, total: 100), Self.noWatch).homeLine == nil)
    }

    @Test("Nothing left (the Watch answered, or none can be here): no line, the card has left Home")
    func nothingLeft() {
        let done = status(.ready, Self.connected, .answered(at: Self.now))
        #expect(done.homeLine == nil && done.requiredDone)
        let none = status(.ready, Self.unsupported)
        #expect(none.homeLine == nil && none.requiredDone)
    }

    @Test("Home's card draws the line in place of its rows, opens the whole card from it, and keeps Hide")
    func glue() throws {
        let views = try AppReviewRound5FixTests.source("AmikaPhone/Views/SetupViews.swift")
        #expect(views.contains("let folded = onHome ? status.homeLine : nil"))
        #expect(views.contains("if let folded {\n                foldedLine(folded)\n            } else {"))
        let line = try #require(views.range(of: "fileprivate func foldedLine(_ line: String) -> some View {"))
        let body = views[line.lowerBound...].prefix(1300)
        #expect(body.contains("Button { PhoneSetup.shared.sheet = .all } label: {"))
        #expect(body.contains(".accessibilityIdentifier(\"setupCardShowAll\")"))
        #expect(body.contains("Button(\"Hide\") { PhoneSetup.shared.dismissedFromHome = true }"))
        #expect(body.contains(".accessibilityIdentifier(\"setupCardHide\")"))
        #expect(views.contains("case .all: SetupScreen(model: model)"), "the whole card, where the Watch row's action is")
    }
}
