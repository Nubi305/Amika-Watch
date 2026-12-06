// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Easy setup (docs/briefs/easy-setup.md): while the iPhone's setup is not done, the Watch's Home shows one line: "Finish
// setup on your iPhone", "Her mind is downloading on your iPhone: 43%", then "Ready" for a while. The iPhone sends the
// stage in the application context (AmikaCore SetupWire); the words are AmikaCore SetupWatchLine. Talk before her mind
// is ready still answers with Lite, labelled, as before.
import Foundation
import Observation
import SwiftUI
import AmikaCore

@MainActor
@Observable
final class WatchSetupLine {
    static let shared = WatchSetupLine()
    private static let key = "amika.setup.stage"

    /// The iPhone's last stage (nil: an iPhone app from before easy setup, or nothing received yet: no line).
    private(set) var stage: SetupStage?

    private init() {
        // UI tests: -AmikaUITestSetupStage finish|mind|ready (WatchSetupLineUITests).
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-AmikaUITestSetupStage"), i + 1 < args.count {
            switch args[i + 1] {
            case "finish": stage = .finishOnPhone
            case "mind": stage = .mindDownloading(percent: 43)
            default: stage = .ready(since: Date().timeIntervalSince1970)
            }
            return
        }
        if let saved = UserDefaults.standard.dictionary(forKey: Self.key),
           case .status(let stage, _)? = SetupWire(dictionary: saved) {
            self.stage = stage
        }
    }

    func received(_ stage: SetupStage) {
        self.stage = stage
        UserDefaults.standard.set(SetupWire.status(stage, timestamp: Date().timeIntervalSince1970).dictionary(), forKey: Self.key)
    }

    /// Demo Mode's row is not shown while her mind is on its way or ready: she answers (Lite, labelled, until then).
    var herMindComing: Bool {
        switch stage {
        case .mindDownloading, .ready: true
        case .finishOnPhone, nil: false
        }
    }
}

/// The one line on the Watch's Home, under her face. Nothing once "Ready" has been shown for a while.
struct WatchSetupLineView: View {
    private var line: WatchSetupLine { .shared }

    var body: some View {
        TimelineView(.everyMinute) { context in
            if let text = SetupWatchLine.text(line.stage, now: context.date) {
                Text(text)
                    .amikaFont(AmikaType.watchCaption)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("watchSetupLine")
            }
        }
    }
}
