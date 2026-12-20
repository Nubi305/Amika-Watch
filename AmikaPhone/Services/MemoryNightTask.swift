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

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: MemoryNight.identifier, using: nil) { given in
            nonisolated(unsafe) let task = given  // BGTask is not Sendable: only completed once, from the work below
            schedule()  // the next night first, whatever this one does
            let work = Task { @MainActor in
                var done = false
                if let store = PhoneHerMind.shared.memory() {
                    do {
                        try MemoryNight.run(store, now: Date().timeIntervalSince1970)
                        done = true
                    } catch {
                        log.error("memory night: pass failed")  // never his words or a path
                    }
                }
                task.setTaskCompleted(success: done)
            }
            task.expirationHandler = { work.cancel() }  // one transaction a step: what is done stays done
        }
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
