import Testing
@testable import AmikaCore

/// The gap check's item 7 (docs/COMPANION_NEXT.md): a person who never paired a Mac never meets Mac or Bridge words
/// outside setup, and nothing says "offline" while her mind on the iPhone can answer.
@Suite("Phone-only wording: no Mac text without a Mac, no 'offline' while her mind answers")
struct PhoneOnlyWordingTests {
    @Test(arguments: BridgeDownCause.allCases, [true, false])
    func withNoMacPairedHomeShowsNoLinkBanner(cause: BridgeDownCause, herMindReady: Bool) {
        #expect(PhoneOnlyWording.linkBanner(cause, macPaired: false, herMindReady: herMindReady) == nil)
    }

    @Test(arguments: BridgeDownCause.allCases)
    func withHerMindReadyNothingSaysOffline(cause: BridgeDownCause) {
        let line = PhoneOnlyWording.linkBanner(cause, macPaired: true, herMindReady: true)
        if let line {
            #expect(!line.lowercased().contains("offline"), "\(cause): \(line)")
            #expect(line.contains("this iPhone"), "\(cause): \(line)")
        }
    }

    @Test func airplaneModeWithAMacAndHerMindSaysSheAnswersHere() {
        #expect(PhoneOnlyWording.linkBanner(.airplane, macPaired: true, herMindReady: true)
                == "Airplane Mode - she answers on this iPhone; the Mac is out of reach")
        #expect(PhoneOnlyWording.linkBanner(.noInternet, macPaired: true, herMindReady: true)
                == "No internet - she answers on this iPhone; the Mac is out of reach")
    }

    @Test func withAMacAndNoMindOnThePhoneTheLinkWordsStay() {
        for cause in BridgeDownCause.allCases where cause != .offline {
            #expect(PhoneOnlyWording.linkBanner(cause, macPaired: true, herMindReady: false) == PhoneLinkText.bridgeDown(cause))
        }
        // A Bridge that is simply offline is the digest's own banner on Home, as before.
        #expect(PhoneOnlyWording.linkBanner(.offline, macPaired: true, herMindReady: false) == nil)
    }

    @Test func ourStoryIsHiddenUntilAMacIsPaired() {
        #expect(!PhoneOnlyWording.showsOurStory(macPaired: false))
        #expect(PhoneOnlyWording.showsOurStory(macPaired: true))
    }

    @Test func noLineThisTypeGivesAPhoneOnlyPersonNamesTheMacOrTheBridge() {
        for cause in BridgeDownCause.allCases {
            for ready in [true, false] {
                let line = PhoneOnlyWording.linkBanner(cause, macPaired: false, herMindReady: ready) ?? ""
                #expect(!line.contains("Mac") && !line.contains("Bridge") && !line.contains("PC"))
            }
        }
    }
}
