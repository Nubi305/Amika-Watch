import Testing
@testable import AmikaCore

@Suite struct UITestIsolationTests {
    @Test func anIsolatedLaunchClearsNotificationsAndShowsNoBanner() {
        let args = ["/path/AmikaPhone", "-AmikaUITest", "-AmikaSeedLite"]
        #expect(UITestIsolation.clearsNotificationsAtLaunch(arguments: args))
        #expect(!UITestIsolation.presentsInForeground(true, arguments: args))
        #expect(!UITestIsolation.presentsInForeground(false, arguments: args))
    }

    @Test func aRealLaunchIsUnchanged() {
        let args = ["/path/AmikaPhone"]
        #expect(!UITestIsolation.clearsNotificationsAtLaunch(arguments: args))
        #expect(UITestIsolation.presentsInForeground(true, arguments: args))
        #expect(!UITestIsolation.presentsInForeground(false, arguments: args))
    }

    @Test func theMatchIsExactAsElsewhere() {
        // -AmikaUITestBridgeKey alone (the art-proof launch) is not an isolated launch: same rule as the app's guards.
        let args = ["-amika.bridgeURL", "http://x", "-AmikaUITestBridgeKey", "k"]
        #expect(!UITestIsolation.isolated(arguments: args))
    }
}
