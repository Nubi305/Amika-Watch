// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// The full crisis screen on the Watch (docs/briefs/watch-alone.md step 1, docs/CRISIS.md "On the Watch"): its file comes
// from the iPhone with transferFile and is kept only when it is the pinned one (AmikaCore WatchScreenStore). Here: where
// it lives, taking it from WatchConnectivity, telling the iPhone whether it is here, Delete All, and the measurement the
// Lab page and her checkup ask for. NOT MEASURED on a real Watch until the person runs one of them.
import AmikaCore
import Foundation
import WatchConnectivity
import WatchKit
import os

/// Asked from WatchConnectivity's queue (the checkup's reply must be made there and then) and from the main actor: its
/// state is behind a lock, and no lock is held across a read of the file or of a turn.
final class WatchCrisisScreen: @unchecked Sendable {
    static let shared = WatchCrisisScreen()

    private let store: WatchScreenStore = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return WatchScreenStore(folder: base.appendingPathComponent("CrisisScreen", isDirectory: true))
    }()
    /// Checking a file (77 MB hashed) is done here, one at a time.
    private let work = DispatchQueue(label: "amika.watch-screen", qos: .utility)
    private let lock = NSLock()
    private var runId: String?
    private var report: WatchScreenReport?

    // MARK: the file

    /// At activation: a file that came just before the app last ended is checked now, then the iPhone is told.
    func activated() {
        work.async { [self] in
            store.settle()
            hello()
        }
    }

    /// Tells the iPhone which file this app reads and whether it is here. Queued, so it arrives when the iPhone app runs.
    private func hello() {
        guard WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(WatchScreenWire.hello(wants: store.pin, has: store.installed != nil).dictionary())
    }

    /// A file from the iPhone, on WatchConnectivity's queue: it is gone once the delegate returns, so it is moved now
    /// and checked after.
    func received(sha256: String, file url: URL) {
        guard sha256 == store.pin else { return }  // an iPhone app with another file: not one this app reads
        do {
            let staged = try store.take(url)
            work.async { [self] in
                do {
                    try store.keep(staged)
                    AmikaLog.app.notice("crisis screen file: kept")
                } catch {
                    AmikaLog.app.error("crisis screen file: refused")
                }
                hello()
            }
        } catch {
            AmikaLog.app.error("crisis screen file: not taken")  // no space: the iPhone tries again later
        }
    }

    /// Delete All (DeleteAll.Store.watchCrisisScreen): the file, one still being checked, and a measurement's numbers.
    /// The hello after it asks the iPhone for the file again.
    func deleteAll() {
        lock.withLock { (runId, report) = (nil, nil) }  // a run under way sees its id gone and stops
        store.deleteAll()
        hello()
    }

    /// Where the file is, or will be (WatchLoneStore's screen reads it with no iPhone in reach).
    var file: URL { store.fileURL }

    /// A turn's read found that it is no longer the pinned file: gone, and asked for again.
    func fileIsBad() {
        work.async { [self] in
            store.deleteAll()
            hello()
        }
    }

    // MARK: the measurement

    /// The last run's report (running: how far it is); nil before the first.
    var lastReport: WatchScreenReport? { lock.withLock { report } }
    var isHere: Bool { store.installed != nil }

    /// Starts measuring under `id`, or says how that run stands. One run at a time: another id while one runs is answered
    /// with the running one, and starts its own once asked again after it.
    @discardableResult
    func measure(id: String) -> WatchScreenReport {
        let (answer, start) = lock.withLock { () -> (WatchScreenReport, Bool) in
            if let report, report.state == .running || runId == id { return (report, false) }
            let fresh = WatchScreenReport(state: .running, place: Self.place)
            (runId, report) = (id, fresh)
            return (fresh, true)
        }
        if start { Task { await run(id) } }
        return answer
    }

    private func run(_ id: String) async {
        let before = await Self.battery()
        // A screen of the run's own, so its about 118 MB are let go when it ends.
        let screen = store.installed.map { CrisisScreen(modelURL: $0) }
        var done: WatchScreenReport = await withCheckedContinuation { continuation in
            Thread.detachNewThread { [self] in
                let device = WatchScreenRun.Device(place: Self.place, availableBytes: { UInt64(os_proc_available_memory()) })
                continuation.resume(returning: WatchScreenRun(device: device).run(screen, cancelled: { !self.isCurrent(id) },
                                                                                 progress: { self.keep($0, id) }))
            }
        }
        if done.state == .done, let before, let after = await Self.battery() { done.batteryUsed = max(0, before - after) }
        keep(done, id)
        if done.state == .badFile, isCurrent(id) { fileIsBad() }
    }

    private func isCurrent(_ id: String) -> Bool { lock.withLock { runId == id } }
    private func keep(_ new: WatchScreenReport, _ id: String) { lock.withLock { if runId == id { report = new } } }

    private static var place: WatchScreenReport.Place {
        #if targetEnvironment(simulator)
        .simulator
        #elseif DEBUG
        .debugBuild
        #else
        .watch
        #endif
    }

    @MainActor
    private static func battery() -> Double? {
        let device = WKInterfaceDevice.current()
        device.isBatteryMonitoringEnabled = true
        return device.batteryLevel < 0 ? nil : Double(device.batteryLevel)
    }
}
