// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AmikaCore
import BackgroundTasks
import Foundation
import os

/// memory-time: her nightly memory pass (MemoryStore.nightly: close stale follow-ups, settle what changed, fold
/// repeats) as a BGProcessingTask, only while the iPhone charges (AmikaCore MemoryNight). SwiftUI's backgroundTask
/// has no processing kind, so it is registered here, from AmikaPhoneApp.init, before launch ends.
/// Not measured: its time and battery on a device, and when iOS runs it.
enum MemoryNightTask {
    private static let log = Logger(subsystem: "amika", category: "memory-night")

    /// her-morning: when iOS last ran it by itself, for her checkup (a time only).
    private static let byIOSKey = "amika.night.byIOS"
    static var lastByIOS: Date? { UserDefaults.standard.object(forKey: byIOSKey) as? Date }

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: MemoryNight.identifier, using: nil) { given in
            nonisolated(unsafe) let task = given  // BGTask is not Sendable: only completed once, from the work below
            schedule()  // the next night first, whatever this one does
            // Completed once: by the pass, or at expiry, whichever is first (crash-audit item 6: iOS ends an app whose
            // task is still open when its time runs out). The pass is one transaction: cut short, none of it is kept.
            let first = FirstOnly()
            let finish: @Sendable (Bool) -> Void = { done in if first.take() { task.setTaskCompleted(success: done) } }
            task.expirationHandler = { finish(false) }
            Task { @MainActor in
                let done = await pass()
                if done { UserDefaults.standard.set(Date(), forKey: byIOSKey) }
                await PhoneTomorrow.night()  // her-morning: after the pass, so what it closed is not in the pack
                // awake-2 step 4: her leave lines for tomorrow, so a wake with the app closed has one to post
                if let settings = PhoneIntentDoor.model?.settings { await PhoneLeaveTime.writeAhead(settings: settings) }
                finish(done)
            }
        }
    }

    /// The pass, whichever road asks: iOS's task or the "Tidy Her Memory" intent (TidyMemoryIntent). Asked by both at
    /// once, it runs once and both wait for it; run again within 20 hours it does nothing (MemoryNight.minGap). False
    /// when her memory did not open or the pass failed.
    @MainActor private static var running: Task<Bool, Never>?
    @MainActor static func pass() async -> Bool {
        if let running { return await running.value }
        guard let store = PhoneHerMind.shared.memory() else { return false }
        // Off main: the pass reads and writes the whole memory file (MemoryStore is locked).
        let work = Task.detached(priority: .background) { () -> Bool in
            do {
                try MemoryNight.run(store, now: Date().timeIntervalSince1970)
                return true
            } catch {
                log.error("memory night: pass failed")  // never their words or a path
                return false
            }
        }
        running = work
        defer { running = nil }
        return await work.value
    }

    /// Asks iOS for the next pass from 03:00, on external power, with no network.
    static func schedule(now: Date = Date()) {
        let request = BGProcessingTaskRequest(identifier: MemoryNight.identifier)
        request.requiresExternalPower = MemoryNight.requiresExternalPower
        request.requiresNetworkConnectivity = MemoryNight.requiresNetworkConnectivity
        request.earliestBeginDate = MemoryNight.earliest(after: now, calendar: .current)
        try? BGTaskScheduler.shared.submit(request)
    }
}
