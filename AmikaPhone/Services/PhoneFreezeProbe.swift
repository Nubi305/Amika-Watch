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
// each stop's length is exact even when no sample fell in it. FreezeWatch says when to look: 0.2, 0.5, 1, 2, 4, 8, 16 and
// 32 s in. While main is idle the probe's thread is parked and the next pass's beginning wakes it, so an idle app is not
// woken for it; its processor time is in her checkup. A loop that main runs in a mode of its own, where the observers
// are not, is found at the look, is no stop, and is watched from then on.
// `-AmikaNoHangWatch` switches it off with the hang watch. Not under a debugger: a breakpoint is no freeze.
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
        /// How many passes have begun.
        var passes = 0
        /// The probe's thread waits on `wake`; the next pass to begin signals it, once.
        var parked = false
        /// When that pass began.
        var wokenAt: Double?
        /// The probe's own thread, for its processor time.
        var probe: thread_t?
        /// Her checkup's window: the probe's processor time and the uptime when it opened.
        var window: (cpu: Double, at: Double)?
    }

    /// Run loop objects, used from main and the probe's thread: CFRunLoopAddObserver, CFRunLoopCopyCurrentMode and
    /// CFRunLoopIsWaiting may be called from any thread.
    private struct MainLoop: @unchecked Sendable {
        let loop: CFRunLoop
        let observers: [CFRunLoopObserver]

        var mode: String? { CFRunLoopCopyCurrentMode(loop).map { $0.rawValue as String } }
        var waits: Bool { CFRunLoopIsWaiting(loop) }
        func watch(_ mode: String) {
            for observer in observers { CFRunLoopAddObserver(loop, observer, CFRunLoopMode(rawValue: mode as CFString)) }
        }
    }

    /// Held for a few instructions only, by main and the probe's thread, and never while main is suspended.
    private let clock = OSAllocatedUnfairLock(uncheckedState: Clock())
    private let wake = DispatchSemaphore(value: 0)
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
        let loop = MainLoop(loop: CFRunLoopGetMain(), observers: observers.compactMap { $0 })
        for observer in loop.observers { CFRunLoopAddObserver(loop.loop, observer, .commonModes) }
        let main = pthread_mach_thread_np(pthread_self())
        let thread = Thread { @Sendable [self] in run(main: main, loop: loop) }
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
        let signals = clock.withLockUnchecked { clock in
            Self.close(&clock, now)
            clock.running = now
            clock.passes &+= 1
            guard clock.parked else { return false }
            clock.parked = false
            clock.wokenAt = now
            return true
        }
        if signals { wake.signal() }  // at most about five times a second: FreezeWatch parks only after a quiet wait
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

    /// Her checkup (PhoneCheckup): the probe's processor time from here to `closeCheckupWindow`.
    func openCheckupWindow() {
        let now = ProcessInfo.processInfo.systemUptime
        clock.withLockUnchecked { clock in clock.window = clock.probe.flatMap(Self.cpuSeconds).map { (cpu: $0, at: now) } }
    }

    /// Milliseconds of processor time in each minute of the window; nil when the probe is off.
    func closeCheckupWindow() -> Double? {
        let now = ProcessInfo.processInfo.systemUptime
        return clock.withLockUnchecked { clock in
            defer { clock.window = nil }
            guard let window = clock.window, now - window.at > 0, let cpu = clock.probe.flatMap(Self.cpuSeconds) else { return nil }
            return max(0, cpu - window.cpu) * 1000 / ((now - window.at) / 60)
        }
    }

    /// A thread's processor time so far, user and system.
    private static func cpuSeconds(_ thread: thread_t) -> Double? {
        var info = thread_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
        let got = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                thread_info(thread, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
            }
        }
        guard got == KERN_SUCCESS else { return nil }
        return Double(info.user_time.seconds) + Double(info.system_time.seconds)
            + (Double(info.user_time.microseconds) + Double(info.system_time.microseconds)) / 1_000_000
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

    private func run(main: thread_t, loop: MainLoop) {
        clock.withLockUnchecked { $0.probe = pthread_mach_thread_np(pthread_self()) }
        var watched: Set<String> = [CFRunLoopMode.defaultMode.rawValue as String, "UITrackingRunLoopMode"]  // the common modes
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
        /// A stop already written while it went on, before main went into a loop of its own: over, at its last look.
        func closeSampled(_ pass: Double) -> Bool {
            guard pass == sampledPass, let last = samples.last, last.after >= FreezeLog.threshold else { return false }
            log.record(Freeze(startedAt: pass - launchedAt, seconds: last.after, ended: true, samples: samples))
            return true
        }
        let addresses = UnsafeMutablePointer<UInt>.allocate(capacity: Self.depth)
        addresses.initialize(repeating: 0, count: Self.depth)
        while true {
            let current = AppCrashShield.shared.freezeGeneration  // before the stops: older ones never join a newer log
            let (running, stops, passes, wokenAt) = clock.withLockUnchecked { clock in
                defer {
                    clock.stops = []
                    clock.wokenAt = nil
                }
                return (clock.running, clock.stops, clock.passes, clock.wokenAt)
            }
            if current != generation {  // Delete All
                generation = current
                log = FreezeLog()
                saved = log
                samples = []
                sampledPass = nil
            }
            let step = watch.next(now: ProcessInfo.processInfo.systemUptime, running: running, passes: passes, wokenAt: wokenAt)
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
            case .park:
                // Only if nothing began since the look above; from here on the next pass to begin wakes this thread.
                let parks = clock.withLockUnchecked { clock in
                    clock.parked = clock.running == nil && clock.passes == passes && clock.stops.isEmpty
                    return clock.parked
                }
                if parks { wake.wait() }
            case .wait(let pause):
                Thread.sleep(forTimeInterval: pause)
            case .sample(let pass, let after):
                switch FreezeWatch.judge(loopWaits: loop.waits, mode: loop.mode, watched: watched) {
                case .working: break
                case .idle:  // in a loop of its own, waiting: its next turn begins a pass
                    turnedOut(pass, runningNow: nil)
                    if closeSampled(pass) { save() }
                    continue
                case .unwatched(let mode):
                    watched.insert(mode)
                    loop.watch(mode)
                    turnedOut(pass, runningNow: loop.waits ? nil : ProcessInfo.processInfo.systemUptime)
                    if closeSampled(pass) { save() }
                    continue
                }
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

    /// The pass that began at `pass` is no stop: main turns in a loop inside it. Its clock starts again, or stops.
    private func turnedOut(_ pass: Double, runningNow: Double?) {
        clock.withLockUnchecked { clock in
            guard clock.running == pass else { return }
            clock.running = runningNow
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
    /// The proof (DEBUG builds only): `-AmikaUITestForceFreeze` stops the main thread for 3 s, ten seconds after launch;
    /// the report must name this function (CrashShieldUITests.testAForcedFreezeIsNamedInAReport). Before it, main runs a
    /// loop in a mode of its own for 3 s, which is no stop: the report must not name `turnOnPurpose`.
    static func forceTestFreezeIfAsked() {
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestForceFreeze") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { @Sendable in turnOnPurpose() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { @Sendable in freezeOnPurpose() }
    }

    @inline(never)
    private static func turnOnPurpose() {
        let mode = CFRunLoopMode(rawValue: "AmikaTestMode" as CFString)
        let timer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + 0.6, 0.6, 0, 0) { @Sendable _ in }
        CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, mode)
        CFRunLoopRunInMode(mode, 3, false)
        CFRunLoopTimerInvalidate(timer)
        AmikaLog.app.error("crash-shield: main turned in a mode of its own on purpose (-AmikaUITestForceFreeze)")
    }

    @inline(never)
    private static func freezeOnPurpose() {
        Thread.sleep(forTimeInterval: 3)
        AmikaLog.app.error("crash-shield: main stopped on purpose (-AmikaUITestForceFreeze)")
    }
    #endif
}
