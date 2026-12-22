// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// crash-shield (docs/briefs/crash-shield.md): the app's one CrashShield (AmikaCore), made at launch before anything
// starts, the same way on the iPhone and the Watch (this folder is compiled into both). Its files live in
// Application Support/CrashShield, kept out of device backups. UI tests get a fresh folder per launch, so a run Xcode
// ended never counts; `-AmikaUITestShieldCrashed` (or the older `-AmikaUITestCrashed`) and `-AmikaUITestSafeMode` seed the state a crash leaves, so the
// real launch path shows the card or Safe Mode. On the simulator outside UI tests the last run never counts either:
// Xcode stops the app in front every time.
import Foundation
import os
import AmikaCore

enum AppCrashShield {
    static let shared: CrashShield = make()

    #if os(watchOS)
    static let appName = "Apple Watch"
    static let osName = "watchOS"
    #else
    static let appName = "iPhone"
    static let osName = "iOS"
    #endif

    private static func make() -> CrashShield {
        let arguments = ProcessInfo.processInfo.arguments
        let uiTest = arguments.contains { $0.hasPrefix("-AmikaUITest") }
        let info = Bundle.main.infoDictionary
        let build = info?["CFBundleVersion"] as? String ?? "0"
        let folder: URL
        if uiTest {
            // `-AmikaUITestShieldFolder <name>`: the same folder across launches, so a test can crash the app on
            // purpose and see the next launch find it (NativeCrashCatcher.forceTestCrashIfAsked).
            let named = arguments.firstIndex(of: "-AmikaUITestShieldFolder").flatMap {
                arguments.indices.contains($0 + 1) ? ShieldReport.clean(arguments[$0 + 1], limit: 60) : nil
            }
            folder = FileManager.default.temporaryDirectory
                .appendingPathComponent("CrashShield-UITest-\(named ?? UUID().uuidString)", isDirectory: true)
            if arguments.contains("-AmikaUITestSafeMode") {
                RunLedger.seedDiedInFront(folder: folder, build: build, streak: 1)
            } else if arguments.contains("-AmikaUITestShieldCrashed") || arguments.contains("-AmikaUITestCrashed") {
                RunLedger.seedDiedInFront(folder: folder, build: build, streak: 0)
            }
            if arguments.contains("-AmikaUITestMindSteppedDown") {  // crash-hunt: Try again on her mind's line
                SubsystemGuard.seedStepDown(folder: folder, build: build, subsystem: .mind, level: .reduced)
            }
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            folder = base.appendingPathComponent("CrashShield", isDirectory: true)
        }
        #if targetEnvironment(simulator)
        let ignorePrevious = !uiTest
        #else
        let ignorePrevious = false
        #endif
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let shield = CrashShield(folder: folder, app: appName, version: info?["CFBundleShortVersionString"] as? String ?? "",
                                 build: build, device: modelIdentifier(), os: "\(osName) \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)",
                                 now: Date().timeIntervalSince1970, clock: { ProcessInfo.processInfo.systemUptime },
                                 ignorePrevious: ignorePrevious)
        excludeFromBackup(folder)
        if let ending = shield.ledger.lastEnding {
            AmikaLog.app.error("crash-shield: the last run ended badly (\(ending.subsystem?.rawValue ?? "no subsystem", privacy: .public), early \(ending.early, privacy: .public)); safe mode \(shield.safeMode, privacy: .public)")
        }
        return shield
    }

    /// "iPhone18,2", "Watch7,3": the hardware model, never the name the person gave the device.
    static func modelIdentifier() -> String {
        var system = utsname()
        uname(&system)
        let bytes = withUnsafeBytes(of: system.machine) { Array($0) }
        let text = String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        return ShieldReport.clean(text)
    }

    private static func excludeFromBackup(_ folder: URL) {
        var url = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    /// The shield's folder (its reports' folder's parent): NativeCrashCatcher keeps KSCrash's files inside it.
    static var folder: URL { shared.shelf.directory.deletingLastPathComponent() }

    /// Delete All: the shield's reports and breadcrumbs, and KSCrash's reports.
    static func deleteAll() {
        shared.deleteAll()
        NativeCrashCatcher.deleteAll()
    }

    /// Whether `subsystem` may start now (Safe Mode, its guard). The crisis screen always may (R-022).
    static func allows(_ subsystem: ShieldSubsystem) -> Bool { shared.allows(subsystem) }
}
