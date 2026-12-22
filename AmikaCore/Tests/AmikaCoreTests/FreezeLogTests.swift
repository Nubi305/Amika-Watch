import Foundation
import Testing
@testable import AmikaCore

/// crash-shield, the freeze probe's decisions (FreezeLog.swift): when to look at the main thread, what is kept of a
/// stop, and that it lands in the report the person can send with code names only. Made-up seconds (R-024).
@Suite("Freeze log")
struct FreezeLogTests {
    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("freeze-\(UUID().uuidString)", isDirectory: true)
    }

    private func launch(_ dir: URL, now: Double) -> CrashShield {
        CrashShield(folder: dir, app: "iPhone", version: "1.5", build: "41", device: "iPhone18,2", os: "iOS 27.2.1",
                    now: now, clock: { 1000 })
    }

    private func freeze(_ seconds: Double, at start: Double = 12, ended: Bool = true,
                        frame: String = "AmikaPhone $s10AmikaPhone4ChatV4bodyQrvg +0x1a2b") -> Freeze {
        Freeze(startedAt: start, seconds: seconds, ended: ended,
               samples: [FreezeSample(after: 0.25, stack: [("libsystem_kernel.dylib mach_msg2_trap", false), (frame, true)])])
    }

    /// Runs the watch over a pass from 10 s to `end`; returns when it looked.
    private func looks(passUntil end: Double, wakes: (Double) -> Double = { $0 }) -> [Double] {
        var watch = FreezeWatch()
        var now = 9.9
        var out: [Double] = []
        while now < end + 1 {
            switch watch.next(now: now, running: now >= 10 && now < end ? 10 : nil) {
            case .wait(let pause): now = wakes(now + pause)
            case .sample(let pass, let after):
                #expect(pass == 10)
                out.append(after)
            }
        }
        return out
    }

    @Test func aLongStopIsLookedAtSevenTimesAndAShortOneNever() {
        #expect(looks(passUntil: 10.2).isEmpty)
        let long = looks(passUntil: 39)
        #expect(long.count == 7)
        for (seen, asked) in zip(long, FreezeWatch.sampleAt) { #expect(seen >= asked && seen < asked + 0.02) }
        #expect(looks(passUntil: 10.4).count == 1)
    }

    @Test func aSuspendedAppIsNotAFreeze() {
        var watch = FreezeWatch()
        guard case .wait(let pause) = watch.next(now: 10, running: 9.95) else { Issue.record("looked too soon"); return }
        // Suspended for ten minutes in the middle of a pass.
        guard case .wait = watch.next(now: 10 + pause + 600, running: 9.95) else { Issue.record("sampled a sleep"); return }
        #expect(watch.sleptIn(from: 9.95, to: 620))
        #expect(!watch.sleptIn(from: 700, to: 703))
    }

    @Test func theLongestAreKeptAndAllAreCounted() {
        var log = FreezeLog()
        for i in 0..<30 { log.record(freeze(0.3 + Double(i) * 0.1, at: Double(i) * 10)) }
        log.record(freeze(8, at: 400, ended: false))
        log.record(freeze(29, at: 400))  // the same stop, now over: replaced, counted once
        #expect(log.count == 31)
        #expect(log.longest.count == FreezeLog.kept)
        #expect(log.longestSeconds == 29)
        #expect(log.longest.filter { $0.startedAt == 400 }.count == 1)
    }

    @Test func aDeepStackKeepsItsInnermostFramesAndTheAppsOwn() {
        var stack: [(frame: String, isOwn: Bool)] = (0..<120).map { ("SwiftUICore f\($0)", false) }
        stack[90] = ("AmikaPhone $s10AmikaPhone4TurnC3runyyF +0xff", true)
        let sample = FreezeSample(after: 1, stack: stack)
        #expect(sample.frames.count == FreezeSample.innermost + 1)
        #expect(sample.frames.first == "0 SwiftUICore f0")
        #expect(sample.frames.last == "90 AmikaPhone $s10AmikaPhone4TurnC3runyyF +0xff")
    }

    @Test func aFrameHoldsNamesOfCodeOnly() {
        #expect(NativeCrash.frame(image: "AmikaPhone", symbol: nil, offset: 6699, isOwn: true) == "AmikaPhone +0x1a2b")
        #expect(NativeCrash.frame(image: "UIKitCore", symbol: "-[UIView layout]", offset: 5, isOwn: false) == "UIKitCore -UIViewlayout")
        #expect(NativeCrash.frame(image: nil, symbol: nil, offset: nil, isOwn: false) == "unknown")
        #expect(NativeCrash.cleanFrame("AmikaPhone Marisol said hello there").split(separator: " ").count == 2)
        for id in ["0F1E2D3C-4B5A-6978-8796-A5B4C3D2E1F0", "00008150-001A2B3C4D5E6F70", "10.0.0.17",
                   "0123456789abcdef0123456789abcdef"] {
            #expect(!NativeCrash.identifier(id, limit: 100).contains(id))
        }
        let hashed = "$s10AmikaPhone4Turn33_0123456789ABCDEF0123456789ABCDEFLLC"  // a private type's name, whole
        #expect(NativeCrash.identifier(hashed, limit: 100) == hashed)
    }

    @Test func aFreezeOfTwoSecondsMakesOneReportWithItsStack() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let shield = launch(dir, now: 1_800_000_000)
        var log = FreezeLog()
        log.record(freeze(0.6, at: 1))
        #expect(shield.recordFreezes(log, generation: 0, now: 1_800_000_005) == nil)
        #expect(shield.shelf.all().isEmpty)
        log.record(freeze(3, at: 20))
        #expect(shield.recordFreezes(log, generation: 0, now: 1_800_000_030) != nil)
        log.record(freeze(29, at: 60))
        #expect(shield.recordFreezes(log, generation: 0, now: 1_800_000_100) != nil)
        let all = shield.shelf.all()
        #expect(all.count == 1)
        let report = try #require(all.first)
        #expect(report.kind == .hang && report.hangSeconds == 29)
        #expect(report.text.contains("Main thread stops of 0.25 s or more: 3 (2 of a second or more), 32.6 s in all"))
        #expect(report.text.contains("Stopped 29.00 s, 60.0 s after launch"))
        #expect(report.text.contains("1 AmikaPhone $s10AmikaPhone4ChatV4bodyQrvg +0x1a2b"))
        #expect(try #require(ShieldReport(wire: report.wire())).freezes == report.freezes)
        #expect(shield.withDiagnostics(report, []).freezes == report.freezes)
    }

    @Test func theHangWatchsReportGetsTheStackNotASecondReport() {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let shield = launch(dir, now: 1_800_000_000)
        shield.recordHang(seconds: 8, now: 1_800_000_020)
        var log = FreezeLog()
        log.record(freeze(29))
        shield.recordFreezes(log, generation: 0, now: 1_800_000_041)
        let all = shield.shelf.all()
        #expect(all.count == 1 && all.first?.hangSeconds == 29 && all.first?.freezes?.longestSeconds == 29)
    }

    /// The real order: the probe sees the stop at 2 s, the hang watch at 8, and the probe again to its end.
    @Test func aStopTheProbeSawFirstStaysOneReport() {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let shield = launch(dir, now: 1_800_000_000)
        var log = FreezeLog()
        log.record(freeze(2, ended: false))
        shield.recordFreezes(log, generation: 0, now: 1_800_000_014)
        shield.recordHang(seconds: 8, now: 1_800_000_020)
        #expect(shield.shelf.all().first?.freezes?.isEmpty == false)
        log.record(freeze(29))
        shield.recordFreezes(log, generation: 0, now: 1_800_000_041)
        let all = shield.shelf.all()
        #expect(all.count == 1 && all.first?.hangSeconds == 29 && all.first?.freezes?.longest.first?.ended == true)
        shield.recordHang(seconds: 9, now: 1_800_000_100)  // another hang: a report of its own, as before
        #expect(shield.shelf.all().count == 2)
    }

    @Test func aSlowLaunchIsSaidButMakesNoReport() {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let shield = launch(dir, now: 1_800_000_000)
        var log = FreezeLog()
        log.record(freeze(5, at: 0.01))
        #expect(shield.recordFreezes(log, generation: 0, now: 1_800_000_006) == nil)
        #expect(shield.shelf.all().isEmpty)
        #expect(log.lines.contains("Stopped 5.00 s, 0.0 s after launch (the launch itself)"))
    }

    @Test func aSuspensionDuringALookIsSeenToo() {
        var watch = FreezeWatch()
        guard case .sample = watch.next(now: 10.3, running: 10) else { Issue.record("no look"); return }
        guard case .sample = watch.next(now: 13, running: 10) else { Issue.record("a slow look cost the freeze"); return }
        guard case .wait = watch.next(now: 610, running: 10) else { Issue.record("sampled a sleep"); return }
        #expect(watch.sleptIn(from: 10, to: 611))
        var log = FreezeLog()
        log.record(freeze(2, at: 10, ended: false))
        log.drop(startedAt: 10)
        #expect(log.isEmpty)
    }

    @Test func anAppEndedInAFreezeSaysWhyAtTheNextLaunch() throws {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let first = launch(dir, now: 1_800_000_000)
        first.cameToFront()
        var log = FreezeLog()
        log.record(freeze(16, ended: false))
        first.recordFreezes(log, generation: 0, now: 1_800_000_030)
        let second = launch(dir, now: 1_800_000_100)
        let offer = try #require(second.offer)
        #expect(offer.text.contains("Stopped 16.00 s, 12.0 s after launch (not over when this was written)"))
        // The next run froze never and died: the old log is not its own.
        second.cameToFront()
        #expect(launch(dir, now: 1_800_000_200).offer?.freezes == nil)
    }

    @Test func deleteAllRemovesTheFreezes() {
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let shield = launch(dir, now: 1_800_000_000)
        var log = FreezeLog()
        log.record(freeze(3))
        shield.recordFreezes(log, generation: 0, now: 1_800_000_030)
        shield.deleteAll()
        #expect(shield.shelf.all().isEmpty)
        let file = dir.appendingPathComponent("freezes.json").path
        #expect(!FileManager.default.fileExists(atPath: file))
        // The probe was about to write the old log: refused. A log begun after it is kept.
        #expect(shield.recordFreezes(log, generation: 0, now: 1_800_000_031) == nil)
        #expect(shield.shelf.all().isEmpty && !FileManager.default.fileExists(atPath: file))
        #expect(shield.recordFreezes(log, generation: shield.freezeGeneration, now: 1_800_000_050) != nil)
    }

    /// KSCrash's own watchdog monitor stays off (it allocates with every thread suspended), and the probe walks the main
    /// thread's stack alone.
    @Test func theProbeSuspendsTheMainThreadOnly() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let catcher = try String(contentsOf: repo.appendingPathComponent("Shared/NativeCrashCatcher.swift"), encoding: .utf8)
        #expect(!catcher.contains(".watchdog"))
        #expect(catcher.contains(".termination]"))
        let probe = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneFreezeProbe.swift"), encoding: .utf8)
        #expect(probe.contains("captureBacktrace(machThread: main") && !probe.contains("thread_suspend"))
    }
}
