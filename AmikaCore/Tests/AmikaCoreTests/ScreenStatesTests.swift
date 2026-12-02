import Foundation
import Testing
@testable import AmikaCore

@Suite("Screen states (spec 19.4)")
struct ScreenStatesTests {
    /// Review B1: Bridge offline on first open. The old view logic showed the error AND "All caught up".
    @Test func errorWithNothingLoadedIsAnErrorNeverAnAllClear() {
        let state = ListScreenState.digest(hasDigest: false, error: "Bridge offline - Check Mac is on", visibleCount: 0)
        #expect(state == .error("Bridge offline - Check Mac is on"))
        #expect(state != .empty)
        // Same with an old (empty) digest cached: the failure still wins over an all-clear.
        #expect(ListScreenState.digest(hasDigest: true, error: "Gmail disconnected", visibleCount: 0) == .error("Gmail disconnected"))
    }

    /// Review non-blocking 5: the Watch with no digest ever received is loading, not "All caught up".
    @Test func nothingYetIsLoadingNotEmpty() {
        #expect(ListScreenState.digest(hasDigest: false, error: nil, visibleCount: 0) == .loading(slow: false))
        #expect(ListScreenState.digest(hasDigest: false, error: nil, visibleCount: 0, loadingTooLong: true) == .loading(slow: true))
        #expect(ListScreenState.digest(hasDigest: false, error: "", visibleCount: 0) == .loading(slow: false))
    }

    @Test func loadedEmptyIsAllCaughtUpAndItemsWin() {
        #expect(ListScreenState.digest(hasDigest: true, error: nil, visibleCount: 0) == .empty)
        #expect(ListScreenState.digest(hasDigest: true, error: nil, visibleCount: 3) == .items)
        // Cached rows stay visible during an error (the Banner above them says what failed).
        #expect(ListScreenState.digest(hasDigest: true, error: "Bridge offline", visibleCount: 2) == .items)
    }

    /// Review non-blocking 6: "Sent" is not drawn as an offline warning.
    @Test func bannerTones() {
        #expect(BannerTone.of("Sent") == .success)
        #expect(BannerTone.of("Queued - will send when iPhone connects") == .info)
        #expect(BannerTone.of("Not sent - confirmation_required") == .error)
        #expect(BannerTone.of("Mic not available") == .error)
        #expect(BannerTone.of("Watch not paired - Check iPhone") == .error)
        #expect(BannerTone.of("iPhone not connected") == .warning)
        #expect(BannerTone.of("Bridge offline - Check Mac is on") == .warning)
        #expect(BannerTone.of("Amika is sleeping - her brain is down") == .warning)
    }

    /// CI screenshot watch162-digest: "Queued - will send when iPhone connects" showed as a red error with Retry.
    @Test func watchDigestOnlyTreatsProblemBannersAsErrors() {
        let queued = ListScreenState.watchDigest(hasDigest: false, banner: "Queued - will send when iPhone connects",
                                                 visibleCount: 0)
        #expect(queued == .loading(slow: false))
        let sent = ListScreenState.watchDigest(hasDigest: false, banner: "Sent", visibleCount: 0)
        #expect(sent == .loading(slow: false))
        let offline = ListScreenState.watchDigest(hasDigest: false, banner: "Bridge offline - Check Mac is on", visibleCount: 0)
        #expect(offline == .error("Bridge offline - Check Mac is on"))
        // A cached digest is shown with its "Updated ... - Tap to retry" line instead of an error.
        let cached = ListScreenState.watchDigest(hasDigest: true, banner: "Bridge offline - Check Mac is on", visibleCount: 0)
        #expect(cached == .empty)
    }

    @Test func greetingByHour() {
        // A local first: inside #expect this chain was too slow for the macOS compiler to type-check (CI).
        let greetings: [String] = (0..<24).map { HomeGreeting.text(hour: $0) }
        let mornings = greetings.filter { $0 == "Good morning" }.count
        #expect(mornings == 7)
        #expect(HomeGreeting.text(hour: 4) == "Hi, night owl" && HomeGreeting.text(hour: 5) == "Good morning")
        #expect(HomeGreeting.text(hour: 12) == "Good afternoon" && HomeGreeting.text(hour: 17) == "Good evening")
        #expect(HomeGreeting.text(hour: 22) == "Hi, night owl" && HomeGreeting.text(hour: 23) == "Hi, night owl")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(HomeGreeting.text(for: Date(timeIntervalSince1970: 9 * 3600), calendar: calendar) == "Good morning")
    }
}
