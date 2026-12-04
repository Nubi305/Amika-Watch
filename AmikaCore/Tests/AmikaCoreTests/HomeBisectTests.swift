import Testing
@testable import AmikaCore

@Suite("Home bisect switch (test-only)")
struct HomeBisectTests {
    @Test func aUITestLaunchHidesTheNamedSectionOnly() {
        let args = ["App", "-AmikaUITest", "-AmikaSeedLite", "-AmikaHideHomeSection", "chips"]
        #expect(HomeBisect.hidden(arguments: args) == "chips")
        #expect(HomeBisect.hides("chips", arguments: args))
        for other in HomeBisect.sections where other != "chips" {
            #expect(!HomeBisect.hides(other, arguments: args))
        }
    }

    @Test func aRealLaunchNeverHidesAnything() {
        let args = ["App", "-AmikaHideHomeSection", "chips"]
        #expect(HomeBisect.hidden(arguments: args) == nil)
        #expect(!HomeBisect.hides("chips", arguments: args))
    }

    @Test func anUnknownOrMissingNameHidesNothing() {
        #expect(HomeBisect.hidden(arguments: ["App", "-AmikaUITest", "-AmikaHideHomeSection", "face"]) == nil)
        #expect(HomeBisect.hidden(arguments: ["App", "-AmikaUITest", "-AmikaHideHomeSection"]) == nil)
        #expect(HomeBisect.hidden(arguments: ["App", "-AmikaUITest"]) == nil)
    }
}
