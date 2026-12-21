// The crisis screen's model on the iPhone (phone-ship round 3; docs/CRISIS.md "On the iPhone"). Its file is bundled
// at PhoneModels/voice/crisis/<CrisisScreenModel.fileName> (built in CI by .github/scripts/build_crisis_screen.sh,
// SHA-256 checked there and by check_ipa.py, and again by CrisisScreenModel.load before one byte is read). A missing or
// corrupt file never stops the app: CrisisScreen then screens with the phrases alone (status .missing or .bad). The
// one log line is that status; never the user's words, a verdict or a path. The phone's turn asks `shared` for its verdict.
// Written on Linux; compiled and judged by the macOS CI. On the iPhone itself: load time and memory not measured.
import AmikaCore
import Foundation
import os

enum PhoneCrisisScreen {
    /// The bundled file, when the build put it in the app at the manifest's pinned size; else nil (phrases alone).
    static var modelURL: URL? {
        guard let file = PhoneModels.manifest?.crisisScreen, let root = PhoneModels.bundledVoice else { return nil }
        let url = root.appendingPathComponent(file.local)
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue
        return size == file.size ? url : nil
    }

    /// One screen for the app: the user's crisis-card switch is set on it by the turn that asks.
    static let shared = CrisisScreen(modelURL: modelURL)

    private static let log = Logger(subsystem: "amika.phone", category: "crisis-screen")

    /// Reads the file off the main thread at launch so the first turn does not wait; logs the status only.
    static func warmUp() {
        Task.detached(priority: .utility) {
            AppCrashShield.shared.begin(.crisisScreen)  // crash-shield: a breadcrumb only (crisis never steps down, R-022)
            let status = shared.load()
            AppCrashShield.shared.end(.crisisScreen)
            log.info("crisis screen: \(status.rawValue, privacy: .public)")
        }
    }
}
