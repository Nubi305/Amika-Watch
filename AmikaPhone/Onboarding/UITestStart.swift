// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Debug builds only: the starting state a UI test names (`-AmikaStartState plain|lite|mindReady`, AmikaCore
// UITestStartState), set before anything reads it. The .ipa is archived in the Release configuration (ipa.yml,
// testflight.yml), where DEBUG is not set, and check_guards' start_state_only_in_debug fails the gate on any app-side
// mention of it outside `#if DEBUG`.
#if DEBUG
import AmikaCore
import Foundation

@MainActor
enum UITestStart {
    /// Called first in the app's init, before PhoneModel reads the Mac's address and MindDownload its consent.
    static func apply(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard let state = UITestStartState.named(in: arguments) else { return }
        let defaults = UserDefaults.standard
        // What a test before this one may have left behind: its first run, a Mac, her mind asked for or on disk.
        defaults.removeObject(forKey: OnboardingGate.defaultsKey)
        defaults.removeObject(forKey: OnboardingGate.finishedKey)
        defaults.removeObject(forKey: "amika.bridgeURL")
        defaults.removeObject(forKey: MindDownload.consentKey)
        for file in PhoneModels.manifest?.mind?.files ?? [] {
            try? FileManager.default.removeItem(at: PhoneModels.directory.appendingPathComponent(file.local))
        }
        if let flow = state.savedFlow, let data = try? JSONEncoder().encode(flow) {
            defaults.set(data, forKey: OnboardingGate.defaultsKey)
            defaults.set(true, forKey: OnboardingGate.finishedKey)
        }
        // Her mind present (mindReady): MindDownload.seed reads the same argument and starts ready, with no file.
    }
}
#endif
