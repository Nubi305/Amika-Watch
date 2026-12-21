import AmikaCore
import Foundation
import MetricKit

/// Apple's MetricKit hands this app its crash, hang, slow-launch, CPU and disk-write diagnostics (iOS only: MetricKit
/// has no watchOS version). Each payload is saved as it came in Application Support/Diagnostics, kept out of device
/// backups, and shown on the Debug screen (DiagnosticsText). Nothing is sent: the payloads leave this iPhone only
/// through the share sheet, when the user taps Share Diagnostics. Delete All removes the folder
/// (DeleteAll.Store.diagnostics). AmikaCore's DiagnosticsTests.nothingIsSent scans this file for network calls.
final class DeviceDiagnostics: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    static let shared = DeviceDiagnostics()

    let store: DiagnosticStore
    private let lock = NSLock()
    private var started = false

    override init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        store = DiagnosticStore(directory: base.appendingPathComponent("Diagnostics", isDirectory: true))
        super.init()
    }

    /// At launch (AmikaPhoneApp.init): subscribe, and save what MetricKit kept from before (pastDiagnosticPayloads).
    /// Cheap: Apple says adding a subscriber is safe during launch. UI tests never subscribe.
    func start() {
        lock.lock()
        defer { lock.unlock() }
        guard !started, !Self.underUITest else { return }
        started = true
        let manager = MXMetricManager.shared
        manager.add(self)
        if store.files().isEmpty { keep(manager.pastDiagnosticPayloads) }
    }

    /// On MetricKit's thread: under the lock, so it cannot write the store while start() saves the past payloads
    /// (swiftui-pro round 3, C12).
    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        lock.withLock { keep(payloads) }
    }

    private func keep(_ payloads: [MXDiagnosticPayload]) {
        let deletedAt = UserDefaults.standard.object(forKey: DiagnosticPayloadReader.deletedAtKey) as? Double
        for payload in payloads {
            let json = payload.jsonRepresentation()
            // From before Delete All (MetricKit hands its past payloads to the next launch again): not saved again.
            guard !DiagnosticPayloadReader.fromBeforeDelete(json, deletedAt: deletedAt) else { continue }
            _ = try? store.save(json, receivedAt: Date())
        }
        excludeFromBackup()
    }

    private func excludeFromBackup() {
        var url = store.directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    func entries() -> [DiagnosticEntry] {
        if Self.underUITest { return ProcessInfo.processInfo.arguments.contains("-AmikaUITestDiagnostics") ? Self.uiTestEntries : [] }
        return store.entries()
    }

    func shareText() -> String { store.shareText(now: Date()) }

    /// crash-shield step 6: the newest saved payloads that hold a crash or a hang, as they came (ShieldReport scrubs
    /// them before they are shown or sent). None under the UI tests.
    func crashAndHangPayloads(limit: Int = 5) -> [String] {
        guard !Self.underUITest else { return [] }
        // Lazy: only the newest files are read, up to `limit` that hold a crash or a hang (re-review).
        return Array(store.files().reversed().lazy.compactMap { url -> String? in
            guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8),
                  text.contains("crashDiagnostics") || text.contains("hangDiagnostics") else { return nil }
            return text
        }
        .prefix(limit))
    }

    /// The Debug screen's Delete Diagnostics, and Delete All (PhoneModel.wipeThisPhone).
    /// The time is kept (DeleteAll.keptKeys), so the next launch does not save the deleted reports again.
    func deleteAll() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: DiagnosticPayloadReader.deletedAtKey)
        store.deleteAll()
    }

    /// The UI tests launch with -AmikaUITestBridge: no MetricKit there, and nothing of a real run shows.
    static var underUITest: Bool { ProcessInfo.processInfo.arguments.contains("-AmikaUITestBridge") }

    /// UI tests (`-AmikaUITestDiagnostics`): one made-up crash, so the row's words show without MetricKit.
    static let uiTestEntries = [
        DiagnosticEntry(id: "ui-1", kind: .crash, version: "1.0 (1)", os: "iPhone OS 26.0", receivedAt: Date(),
                        detail: "bad memory access (SIGSEGV)"),
    ]
}
