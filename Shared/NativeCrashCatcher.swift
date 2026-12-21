// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// crash-shield, native catcher (D-27808): KSCrash 2.6.1 (MIT, docs/THIRD_PARTY.md), LOCAL-ONLY. Its Recording library
// alone: no sink, no installation, no sender is linked or used, and nothing it writes leaves the device except inside
// a report the person sees and shares by their own tap. It adds what MetricKit and the shield's own guard do not
// give: the out-of-memory, thermal and CPU kills worked out at the next launch, and the crashed thread's stack with the
// symbols found on the device. Its files sit in the shield's folder (CrashShield/Native), out of backups; its reports
// go once read, and with Delete All. Never `deleteAllReports()`: in 2.6.1 it also empties RunSidecars, this run's
// included, and the next launch then reads "first launch" and finds no kill (review). Reports are deleted by id and
// older runs' sidecars by cleanupOrphanedRunSidecars, which keeps this run's.
//
// Monitors: Mach exceptions, signals, C++ and Objective-C exceptions, and termination. On the Watch KSCrash 2.6.1 has
// no Mach or signal monitor (KSSystemCapabilities.h: watchOS signals are broken), so a Swift trap, a bad access or an
// abort leaves no native cause there; exceptions and kills still do. No `__cxa_throw` swap (experimental in KSCrash,
// process-wide: every C++ throw in llama.cpp or FluidAudio would pass through it); C++ exceptions are still caught
// through the terminate handler. Not its watchdog monitor: on each hang 2.6.1 suspends every thread and then calls
// calloc, which can freeze the app for good; AmikaPhone/Services/PhoneFreezeProbe.swift samples the main thread with
// KSCrash's backtrace call instead, and a run that died frozen is read from the shield's own hang
// breadcrumb. No memory introspection (it would copy strings near the crash into the report) and no console log.
// Only the iPhone and Watch apps link it and set AMIKA_NATIVE_CRASH (project.yml): the widgets and the complication
// compile Shared too, and canImport alone can be true there (the module sits in the shared build folder) and then fail
// to link.
import Foundation
import os
import AmikaCore
#if AMIKA_NATIVE_CRASH && canImport(KSCrashRecording)
import KSCrashRecording
#endif

enum NativeCrashCatcher {
    /// Its folder, inside the shield's.
    static func folder(in shieldFolder: URL) -> URL { shieldFolder.appendingPathComponent("Native", isDirectory: true) }

    /// At launch, just after the shield is made (PhoneCrashShield.start, WatchCrashShield.start): KSCrash's handlers go
    /// in now, on the main thread as KSCrash asks; what the last run left is read after, off main (readAndAttach).
    static func install(shieldFolder: URL) {
        #if AMIKA_NATIVE_CRASH && canImport(KSCrashRecording)
        let config = KSCrashConfiguration()
        config.installPath = folder(in: shieldFolder).path
        config.monitors = [.machException, .signal, .cppException, .nsException, .termination]
        config.enableMemoryIntrospection = false
        config.addConsoleLogToReport = false
        config.printPreviousLogOnStartup = false
        config.enableQueueNameSearch = false
        config.enableSwapCxaThrow = false
        config.reportStoreConfiguration.maxReportCount = 5
        config.reportStoreConfiguration.reportCleanupPolicy = .never
        do {
            try KSCrash.shared.install(with: config)
        } catch {
            AmikaLog.app.error("crash-shield: the native catcher did not install: \(String(describing: error), privacy: .public)")
        }
        #endif
    }

    /// What KSCrash recorded about the last run, cut to NativeCrash (no personal text), newest first; its reports are
    /// then deleted (the shield's report keeps what matters). Disk work: never on the main thread.
    static func takeReports() -> [NativeCrash] {
        #if AMIKA_NATIVE_CRASH && canImport(KSCrashRecording)
        guard let store = KSCrash.shared.reportStore else { return [] }
        let ids = store.reportIDs.map(\.int64Value).sorted(by: >)
        let found = ids.compactMap { id in store.report(for: id).flatMap { NativeCrash(report: $0.value) } }
        for id in ids { store.deleteReport(with: id) }
        store.cleanupOrphanedRunSidecars()  // older runs' folders; this run's stays, for the next launch to read
        return found
        #else
        return []
        #endif
    }

    /// Off the main thread: the last run's native reports onto the shield's report; `done` gets the report changed or
    /// made (on the main actor), for the card and Crashes and Hangs.
    static func readAndAttach(done: @escaping @MainActor @Sendable (ShieldReport) -> Void) {
        Task.detached(priority: .utility) {
            let found = takeReports()
            let shield = AppCrashShield.shared
            guard let report = shield.attachNative(found, now: Date().timeIntervalSince1970) else { return }
            if let cause = report.native {
                AmikaLog.app.error("crash-shield: the last run's cause: \(cause.pattern.rawValue, privacy: .public)")
            }
            await done(report)
        }
    }

    /// Delete All: KSCrash's reports, by id, and older runs' sidecars. This run's sidecars stay (its id, the OS and
    /// app versions, a hash of the vendor id, the time zone, the boot time and memory levels): KSCrash needs them to
    /// tell at the next launch how this run ended, and they go at that launch. Off the main thread.
    static func deleteAll() {
        #if AMIKA_NATIVE_CRASH && canImport(KSCrashRecording)
        Task.detached(priority: .utility) {
            guard let store = KSCrash.shared.reportStore else { return }
            for id in store.reportIDs.map(\.int64Value) { store.deleteReport(with: id) }
            store.cleanupOrphanedRunSidecars()
        }
        #endif
    }

    #if DEBUG
    /// The proof (DEBUG builds only, never reachable in Release): `-AmikaUITestForceCrash` crashes the app on purpose,
    /// six seconds after launch (in front by then), with a Swift runtime failure (an index past the end), so the next
    /// launch shows the card with its cause and stack (CrashShieldUITests.testAForcedCrashShowsItsCauseAtTheNextLaunch).
    static func forceTestCrashIfAsked() {
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestForceCrash") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { @Sendable in
            AmikaLog.app.error("crash-shield: crashing on purpose (-AmikaUITestForceCrash)")
            AppCrashShield.shared.breadcrumbs.flush()
            let nothing: [Int] = []
            let past = nothing.count
            _ = nothing[past]
        }
    }
    #endif
}
