// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// crash-shield, the freeze probe: when the iPhone's main thread stops for 0.25 s or more, what it was doing. Its samples
// go in the report the person can see and send (AmikaCore/FreezeLog.swift, ShieldReport); nothing is sent from here.
//
// Why not KSCrash's own watchdog monitor (2.6.1, read in its source): on each hang it suspends every thread of the app
// and then calls calloc (KSCrashMonitor_Watchdog.c populateReportForCurrentHang -> KSCrashMonitor.c
// getNextMonitorContext). If a suspended thread holds the allocator's lock, that call never returns and nothing resumes
// them: a stutter would become a freeze only the system ends. It also takes one sample, and stops its clock before
// Core Animation's commit (observer order 0), where a layout can be the very thing that is slow.
// This uses KSCrash's backtrace call alone (the one its own profiler uses): the main thread only is suspended, while its
// stack is walked, with no allocation and no lock taken meanwhile; names are looked up after it runs again.
//
// The clock: two observers on the main run loop note when a pass begins and ends (the last to run before it waits), so
// each stop's length is exact even when no sample fell in it. FreezeWatch says when to look: 0.25, 0.5, 1, 2, 4, 8, 16
// and 32 s in. `-AmikaNoHangWatch` switches it off with the hang watch. Not under a debugger: a breakpoint is no freeze.
import Foundation
import os
import AmikaCore
#if AMIKA_NATIVE_CRASH && canImport(KSCrashRecordingCore)
import KSCrashRecordingCore
#endif

final class PhoneFreezeProbe: @unchecked Sendable {
    static let shared = PhoneFreezeProbe()

    private struct Clock {
        /// When the main run loop's pass now running began (uptime), nil while it waits.
        var running: Double?
        /// Passes that ended after `FreezeLog.threshold` or more, not yet taken by the probe's thread.
        var stops: [(from: Double, to: Double)] = []
    }

    /// Held for a few instructions only, by main and the probe's thread, and never while main is suspended.
    private let clock = OSAllocatedUnfairLock(uncheckedState: Clock())
    private let launchedAt = ProcessInfo.processInfo.systemUptime

    /// Main thread, once, at launch: the launch itself is the first pass.
    @MainActor
    func start() {
        #if AMIKA_NATIVE_CRASH && canImport(KSCrashRecordingCore)
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaNoHangWatch"), !Self.isTraced else { return }
        begin()
        let before: CFRunLoopActivity = [.afterWaiting, .beforeTimers]
        let observers = [
            // Each turn of the loop is progress: main answered, even if it never gets to wait.
            CFRunLoopObserverCreateWithHandler(nil, before.rawValue, true, CFIndex.min) { @Sendable [self] _, _ in begin() },
            CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, true, CFIndex.max) { @Sendable [self] _, _ in
                end()
            },
        ]
        for observer in observers { CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes) }
        let main = pthread_mach_thread_np(pthread_self())
        let thread = Thread { @Sendable [self] in run(main: main) }
        thread.name = "PhoneFreezeProbe"
        thread.qualityOfService = .userInteractive  // its looks are tiny, and must come on time while her mind works
        thread.start()
        #endif
    }

    /// Delete All (just before the shield's): the stops not yet taken, and the pass it runs in, whose end would write the
    /// log again. The log itself goes when the shield's `freezeGeneration` changes.
    func forget() {
        clock.withLockUnchecked { clock in
            clock.stops = []
            clock.running = nil
        }
    }

    private func begin() {
        let now = ProcessInfo.processInfo.systemUptime
        clock.withLockUnchecked { clock in
            Self.close(&clock, now)
            clock.running = now
        }
    }

    private func end() {
        let now = ProcessInfo.processInfo.systemUptime
        clock.withLockUnchecked { clock in
            Self.close(&clock, now)
            clock.running = nil
        }
    }

    private static func close(_ clock: inout Clock, _ now: Double) {
        guard let from = clock.running, now - from >= FreezeLog.threshold, clock.stops.count < 50 else { return }
        clock.stops.append((from, now))
    }

    private static var isTraced: Bool {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, u_int(name.count), &info, &size, nil, 0) == 0 else { return false }
        return info.kp_proc.p_flag & P_TRACED != 0
    }

    #if AMIKA_NATIVE_CRASH && canImport(KSCrashRecordingCore)
    private static let depth = 256

    private func run(main: thread_t) {
        var watch = FreezeWatch()
        var log = FreezeLog()
        var samples: [FreezeSample] = []
        var sampledPass: Double?
        var names: [UInt: (frame: String, isOwn: Bool)] = [:]  // a lookup scans a symbol table: each address once
        var saved = FreezeLog()
        var savedAt = -Double.infinity
        var generation = AppCrashShield.shared.freezeGeneration
        // Written when a stop is among the longest; the counts alone at most every 10 s: a reply that stutters several
        // times a second must not be slowed by its own probe.
        func save() {
            let now = ProcessInfo.processInfo.systemUptime
            guard log.longest != saved.longest || now - savedAt >= 10 else { return }
            saved = log
            savedAt = now
            Self.save(log, generation)
        }
        let addresses = UnsafeMutablePointer<UInt>.allocate(capacity: Self.depth)
        addresses.initialize(repeating: 0, count: Self.depth)
        while true {
            let current = AppCrashShield.shared.freezeGeneration  // before the stops: older ones never join a newer log
            let (running, stops) = clock.withLockUnchecked { clock in
                defer { clock.stops = [] }
                return (clock.running, clock.stops)
            }
            if current != generation {  // Delete All
                generation = current
                log = FreezeLog()
                saved = log
                samples = []
                sampledPass = nil
            }
            let step = watch.next(now: ProcessInfo.processInfo.systemUptime, running: running)
            var changed = false
            for stop in stops {
                guard !watch.sleptIn(from: stop.from, to: stop.to) else {
                    log.drop(startedAt: stop.from - launchedAt)
                    changed = true
                    continue
                }
                log.record(Freeze(startedAt: stop.from - launchedAt, seconds: stop.to - stop.from, ended: true,
                                  samples: stop.from == sampledPass ? samples : []))
                changed = true
            }
            if changed { save() }
            switch step {
            case .wait(let pause):
                Thread.sleep(forTimeInterval: pause)
            case .sample(let pass, let after):
                if pass != sampledPass {
                    sampledPass = pass
                    samples = []
                }
                let count = Int(captureBacktrace(machThread: main, addresses: addresses, count: Int32(Self.depth)))
                // Main may have moved on between the look at the clock and the walk: that stack is not this freeze's.
                guard count > 0, clock.withLockUnchecked({ $0.running }) == pass else { continue }
                if names.count > 5000 { names = [:] }
                samples.append(FreezeSample(after: after, stack: (0..<count).map { depth in
                    let address = addresses[depth]
                    if let known = names[address] { return known }
                    let found = Self.name(address)
                    names[address] = found
                    return found
                }))
                // A long one is written while it goes on: if the system ends the app in it, the next launch still says why.
                if after >= FreezeLog.reportAfter {
                    log.record(Freeze(startedAt: pass - launchedAt, seconds: after, ended: false, samples: samples))
                    save()
                }
            }
        }
    }

    private static func save(_ log: FreezeLog, _ generation: Int) {
        guard AppCrashShield.shared.recordFreezes(log, generation: generation, now: Date().timeIntervalSince1970) != nil else { return }
        AmikaLog.app.error("crash-shield: main stopped for \(log.longestSeconds, format: .fixed(precision: 1), privacy: .public) s at the longest")
        Task { @MainActor in PhoneCrashShield.shared.hangEnded() }
    }

    /// An address as a frame: its image, its symbol, and for the app's own code the offset the dSYM needs.
    private static func name(_ address: UInt) -> (frame: String, isOwn: Bool) {
        var info = SymbolInformation()
        guard quickSymbolicate(address: address, result: &info), let path = info.imageName.map({ String(cString: $0) }) else {
            return (NativeCrash.frame(image: nil, symbol: nil, offset: nil, isOwn: false), false)
        }
        let isOwn = path.contains(".app/")
        return (NativeCrash.frame(image: path.split(separator: "/").last.map(String.init),
                                  symbol: info.symbolName.map { String(cString: $0) },
                                  offset: address >= info.imageAddress ? UInt64(address - info.imageAddress) : nil,
                                  isOwn: isOwn), isOwn)
    }
    #endif

    #if DEBUG
    /// The proof (DEBUG builds only): `-AmikaUITestForceFreeze` stops the main thread for 3 s, six seconds after launch;
    /// the report must name this function (CrashShieldUITests.testAForcedFreezeIsNamedInAReport).
    static func forceTestFreezeIfAsked() {
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestForceFreeze") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { @Sendable in freezeOnPurpose() }
    }

    @inline(never)
    private static func freezeOnPurpose() {
        Thread.sleep(forTimeInterval: 3)
        AmikaLog.app.error("crash-shield: main stopped on purpose (-AmikaUITestForceFreeze)")
    }
    #endif
}
