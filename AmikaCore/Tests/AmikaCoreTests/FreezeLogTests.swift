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
            switch watch.next(now: now, running: now >= 10 && now < end ? 10 : nil, passes: now >= 10 ? 1 : 0) {
            case .park:
                if now >= end { return out }
                now = 10  // the pass that begins wakes it
            case .wait(let pause): now = wakes(now + pause)
            case .sample(let pass, let after):
                #expect(pass == 10)
                out.append(after)
            }
        }
        return out
    }

    @Test func aLongStopIsLookedAtSevenTimesAndAShortOneNever() {
        #expect(looks(passUntil: 10.15).isEmpty)
        let long = looks(passUntil: 39)
        #expect(long.count == 7)
        for (seen, asked) in zip(long, FreezeWatch.sampleAt) { #expect(seen >= asked && seen < asked + 0.02) }
        #expect(looks(passUntil: 10.4).count == 1)
        // A stop just past the threshold, which is counted, was looked at too.
        #expect(looks(passUntil: 10 + FreezeLog.threshold).count == 1)
        #expect((FreezeWatch.sampleAt.first ?? 1) + 0.03 < FreezeLog.threshold && FreezeWatch.busyWait <= FreezeWatch.sampleAt.first ?? 0)
    }

    @Test func anIdleAppIsNotWokenAndABusyOneIsLookedAtOnTime() {
        var watch = FreezeWatch()
        #expect(watch.next(now: 10, running: nil, passes: 0) == .park)
        // Woken by a pass; it was over at once: one wait more, then parked again.
        #expect(watch.next(now: 20, running: nil, passes: 1, wokenAt: 20) == .wait(FreezeWatch.busyWait))
        #expect(watch.next(now: 20.2, running: nil, passes: 1) == .park)
        // An animation's short passes, 60 a second for 10 s: the clock is read about five times a second, never parked.
        var now = 30.0
        var turns = 0
        var woken: Double? = now
        while now < 40 {
            guard case .wait(let pause) = watch.next(now: now, running: nil, passes: 1 + Int((now - 29.9) * 60), wokenAt: woken) else {
                Issue.record("parked or looked at an animation")
                return
            }
            woken = nil
            turns += 1
            now += pause
        }
        #expect(turns <= 51)
        // A pass that begins just after a look is still looked at before it counts as a stop.
        guard case .wait(let pause) = watch.next(now: 50.19, running: 50, passes: 5000, wokenAt: 50) else { Issue.record("too soon"); return }
        guard case .sample(_, let after) = watch.next(now: 50.19 + pause, running: 50, passes: 5000) else { Issue.record("no look"); return }
        #expect(after < FreezeLog.threshold)
    }

    @Test func anAppSuspendedAsItsProbeWakesIsNotAFreeze() {
        var watch = FreezeWatch()
        #expect(watch.next(now: 10, running: nil, passes: 0) == .park)
        // Idle for an hour is no sleep; but asked to wake at 3600 and awake at 4200, the app was suspended.
        guard case .wait = watch.next(now: 4200, running: 3600, passes: 1, wokenAt: 3600) else { Issue.record("sampled a sleep"); return }
        #expect(watch.sleptIn(from: 3600, to: 4201))
        var awake = FreezeWatch()
        #expect(awake.next(now: 10, running: nil, passes: 0) == .park)
        _ = awake.next(now: 3600.01, running: 3600, passes: 1, wokenAt: 3600)
        #expect(!awake.sleptIn(from: 3600, to: 3601))
    }

    @Test func aLoopInAModeOfItsOwnIsNoStop() {
        let watched: Set<String> = ["kCFRunLoopDefaultMode"]
        #expect(FreezeWatch.judge(loopWaits: false, mode: "kCFRunLoopDefaultMode", watched: watched) == .working)
        #expect(FreezeWatch.judge(loopWaits: false, mode: nil, watched: watched) == .working)  // the launch
        #expect(FreezeWatch.judge(loopWaits: true, mode: "kCFRunLoopDefaultMode", watched: watched) == .idle)
        #expect(FreezeWatch.judge(loopWaits: true, mode: "SheetMode", watched: watched) == .unwatched(mode: "SheetMode"))
        #expect(FreezeWatch.judge(loopWaits: false, mode: "SheetMode", watched: watched) == .unwatched(mode: "SheetMode"))
    }

    /// #expect takes no mutating call: each answer is read first.
    private final class ClockBox {
        var clock = FreezeClock()
        func begin(_ now: Double) -> Bool { clock.begin(now) }
        func end(_ now: Double) { clock.end(now) }
        func park(seen: Int) -> Bool { clock.park(seen: seen) }
        func turnedOut(_ pass: Double, now: Double?) -> Bool { clock.turnedOut(pass, now: now) }
        func look() -> (running: Double?, passes: Int, stops: [(from: Double, to: Double)], wokenAt: Double?) { clock.look() }
        func forget() { clock.forget() }
        var parked: Bool { clock.parked }
        var passes: Int { clock.passes }
    }

    @Test func theProbeIsSignalledOnceForEachParkAndNeverMissesAPass() {
        let clock = ClockBox()
        let first = clock.look()
        #expect(clock.park(seen: first.passes))
        #expect(clock.begin(10))  // signalled once
        #expect(!clock.begin(10.01))
        clock.end(10.02)
        #expect(clock.look().wokenAt == 10 && clock.look().wokenAt == nil)
        // A pass that began and ended between the look and the park: no park, or its successor's stop is seen late.
        let seen = clock.look().passes
        #expect(!clock.begin(20))
        #expect(!clock.park(seen: seen))
        clock.end(20.01)
        #expect(!clock.park(seen: seen) && !clock.parked)
        #expect(clock.park(seen: clock.look().passes))
    }

    @Test func theClockGivesEachStopOnce() {
        let clock = ClockBox()
        _ = clock.begin(10)
        clock.end(10.24)
        _ = clock.begin(11)
        #expect(clock.turnedOut(11, now: 11.2))  // a loop inside it: counted from there
        clock.end(11.4)
        _ = clock.begin(12)
        clock.end(12.6)
        #expect(!clock.park(seen: clock.passes))  // a stop waits to be taken
        #expect(!clock.turnedOut(12, now: nil))  // over already: the clock has it, so the probe must not close it too
        let stops = clock.look().stops
        #expect(stops.map(\.from) == [12] && stops.map(\.to) == [12.6])
        #expect(clock.look().stops.isEmpty)
        _ = clock.begin(20)
        clock.forget()  // Delete All in the middle of a pass
        clock.end(25)
        #expect(clock.look().stops.isEmpty)
    }

    @Test func aStopWithNoSampleSaysSo() {
        var log = FreezeLog()
        log.record(Freeze(startedAt: 5, seconds: 0.26, ended: true, samples: []))
        #expect(log.lines.contains("No sample: it was over before the probe's look"))
    }

    @Test func aSuspendedAppIsNotAFreeze() {
        var watch = FreezeWatch()
        guard case .wait(let pause) = watch.next(now: 10, running: 9.95, passes: 1) else { Issue.record("looked too soon"); return }
        // Suspended for ten minutes in the middle of a pass.
        guard case .wait = watch.next(now: 10 + pause + 600, running: 9.95, passes: 1) else { Issue.record("sampled a sleep"); return }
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
        #expect(NativeCrash.frame(image: "UIKitCore", symbol: "-[UIView layout]", offset: 5, isOwn: false) == "UIKitCore -[UIView.layout]")
        #expect(NativeCrash.frame(image: nil, symbol: nil, offset: nil, isOwn: false) == "unknown")
        #expect(NativeCrash.cleanFrame("AmikaPhone Marisol said hello there") == "AmikaPhone <hidden>")
        #expect(NativeCrash.cleanFrame("AmikaPhone Marisol said hello there +0x1a") == "AmikaPhone <hidden> +0x1a")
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
        guard case .sample = watch.next(now: 10.3, running: 10, passes: 1) else { Issue.record("no look"); return }
        guard case .sample = watch.next(now: 13, running: 10, passes: 1) else { Issue.record("a slow look cost the freeze"); return }
        guard case .wait = watch.next(now: 610, running: 10, passes: 1) else { Issue.record("sampled a sleep"); return }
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

    /// What came from the Watch, or from a file, is cut again on the iPhone: neither is trusted to have been.
    @Test func freezesFromTheWireOrAFileAreCutAgain() throws {
        let said = "she said her sister Marisol is sick"
        let dirty = """
        {"count":1,"overASecond":1,"totalSeconds":3,"longest":[\((0..<9).map { """
            {"startedAt":\($0 + 12),"seconds":3,"ended":true,"samples":[\((0..<12).map { _ in """
                {"after":0.2,"frames":["0 AmikaPhone \(said)","\(said)","1 /Users/marisolq/Library main"]}
                """ }.joined(separator: ","))]}
            """ }.joined(separator: ","))]}
        """
        let log = try JSONDecoder().decode(FreezeLog.self, from: Data(dirty.utf8))
        func isCut(_ log: FreezeLog?) {
            #expect(log?.longest.count == FreezeLog.kept)
            for freeze in log?.longest ?? [] {
                #expect(freeze.samples.count == FreezeLog.maxSamples)
                #expect(freeze.samples.allSatisfy { $0.frames == ["0 AmikaPhone <hidden>", "1 <hidden> main"] })
            }
        }
        #expect(log.longest.first?.samples.first?.frames.first?.contains(said) == true)  // decoded as given: the test bites
        isCut(log.cleaned())
        let made = ShieldReport(id: "w-1", app: "Apple Watch", kind: .hang, version: "1.5", build: "41", device: "Watch7,3",
                                os: "watchOS 27.2", madeAt: 1_800_000_000, freezes: log)
        isCut(made.freezes)
        var tampered = made  // changed after its init, as a sender that does not clean would send it
        tampered.freezes = log
        var wire = made.wire()
        wire["report"] = try JSONEncoder().encode(tampered)
        isCut(try #require(ShieldReport(wire: wire)).freezes)
        // The last run's own file, read at the next launch.
        let dir = folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let first = launch(dir, now: 1_800_000_000)
        first.cameToFront()
        var own = FreezeLog()
        own.record(freeze(16, ended: false))
        first.recordFreezes(own, generation: 0, now: 1_800_000_030)
        let file = dir.appendingPathComponent("freezes.json")
        var kept = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        kept["log"] = try JSONSerialization.jsonObject(with: Data(dirty.utf8))
        try JSONSerialization.data(withJSONObject: kept).write(to: file)
        isCut(try #require(launch(dir, now: 1_800_000_100).offer).freezes)
    }

    /// Memory introspection would copy strings near the crash into the report; the console log is the app's own words.
    @Test func theCatcherReadsNoMemoryAndNoConsole() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("Shared/NativeCrashCatcher.swift"), encoding: .utf8)
        let code = source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.hasPrefix("//") }
        for option in ["enableMemoryIntrospection", "addConsoleLogToReport", "printPreviousLogOnStartup", "enableSwapCxaThrow"] {
            #expect(code.filter { $0.contains(option) } == ["config.\(option) = false"], "\(option) must be off, set once")
        }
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
