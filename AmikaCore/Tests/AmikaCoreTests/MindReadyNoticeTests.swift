import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md 7: "Her mind is ready" shows once per download, kept across launches.
@Suite("ship-fix 7: her mind's ready notice shows once per download")
struct MindReadyNoticeTests {
    @Test("A launch with her mind already there shows nothing: not ready while the file is checked, then ready")
    func aLaunchShowsNothing() {
        var notice = MindReadyNotice()
        let r1 = notice.see(ready: false, downloading: false, download: "aa")
        #expect(!r1)  // the launch's file check
        let r2 = notice.see(ready: true, downloading: false, download: "aa")
        #expect(!r2)
        let r3 = notice.see(ready: true, downloading: false, download: "aa")
        #expect(!r3)
        #expect(notice.awaiting == nil)
    }

    @Test("A download that ends while the app runs shows it once")
    func onceWhenTheDownloadEnds() {
        var notice = MindReadyNotice()
        let r4 = notice.see(ready: false, downloading: true, download: "aa")
        #expect(!r4)
        #expect(notice.awaiting == "aa")
        let r5 = notice.see(ready: true, downloading: false, download: "aa")
        #expect(r5)
        let r6 = notice.see(ready: true, downloading: false, download: "aa")
        #expect(!r6)
        #expect(notice.awaiting == nil)
    }

    @Test("A download that ends with the app closed shows it once at the next launch, and at no launch after")
    func keptAcrossLaunches() {
        var running = MindReadyNotice()
        _ = running.see(ready: false, downloading: true, download: "aa")
        var next = MindReadyNotice(awaiting: running.awaiting)  // what the defaults kept
        let r7 = next.see(ready: false, downloading: false, download: "aa")
        #expect(!r7)  // the launch's file check
        let r8 = next.see(ready: true, downloading: false, download: "aa")
        #expect(r8)
        var later = MindReadyNotice(awaiting: next.awaiting)
        let r9 = later.see(ready: false, downloading: false, download: "aa")
        #expect(!r9)
        let r10 = later.see(ready: true, downloading: false, download: "aa")
        #expect(!r10)
    }

    @Test("A paused or failed download stays awaited; each new download gets its own notice")
    func perDownload() {
        var notice = MindReadyNotice()
        _ = notice.see(ready: false, downloading: true, download: "aa")
        let r11 = notice.see(ready: false, downloading: false, download: "aa")
        #expect(!r11)  // paused
        #expect(notice.awaiting == "aa")
        let r12 = notice.see(ready: true, downloading: false, download: "aa")
        #expect(r12)
        _ = notice.see(ready: false, downloading: true, download: "bb")  // the other mind, chosen later
        let r13 = notice.see(ready: true, downloading: false, download: "bb")
        #expect(r13)
    }

    @Test("A download left for another mind is not this mind's news; no mind offered, or Delete All: nothing")
    func notAnothers() {
        var notice = MindReadyNotice(awaiting: "bb")
        let r14 = notice.see(ready: true, downloading: false, download: "aa")
        #expect(!r14)
        #expect(notice.awaiting == nil)
        var none = MindReadyNotice(awaiting: "aa")
        let r15 = none.see(ready: true, downloading: false, download: nil)
        #expect(!r15)
        none.forget()
        #expect(none.awaiting == nil)
        let r16 = none.see(ready: true, downloading: false, download: "aa")
        #expect(!r16)
    }

    @Test("The glue keeps the wait in the defaults and asks the rule on each tick; the old in-memory edge is gone")
    func glue() throws {
        let setup = try AppReviewRound5FixTests.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        #expect(setup.contains("static let mindAwaited = \"amika.setup.mindAwaited\""))
        #expect(setup.contains("let show = mindNotice.see(ready: download.ready, downloading: download.running, download: download.mind?.files.first?.sha256)"))
        #expect(setup.contains("if mindNotice != before { UserDefaults.standard.set(mindNotice.awaiting, forKey: Keys.mindAwaited) }"))
        #expect(setup.contains("guard show else { return }\n        mindReadyNotice = true"))
        #expect(!setup.contains("lastMindReady"))
        let wipe = try #require(setup.range(of: "func deletedAll() {"))
        #expect(setup[wipe.lowerBound...].prefix(400).contains("mindNotice.forget()"))
    }
}
