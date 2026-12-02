// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// Compiled into the Watch app AND the complication extension (project.yml): the Control Center / Smart Stack control
// (AmikaComplication/TalkControl.swift) runs this intent, and `.foreground` brings the app up to run perform() there.
// Ideas from a shipped Apache-2.0 open-source Watch voice loop (docs/REUSE.md section 1 item 6); no code copied.
import AppIntents
import Foundation
import Observation

/// Requests from intents, picked up by the Home screen once the app is in front.
@MainActor
@Observable
final class IntentInbox {
    static let shared = IntentInbox()

    /// Incremented for each "Talk to Amika"; Home starts a turn when it changes, and on appear if one is waiting
    /// (a cold launch can run perform() before Home exists, and onChange does not fire for the first value).
    private(set) var talkRequests = 0
    private var handled = 0

    func requestTalk() { talkRequests += 1 }

    /// True once per request: Home calls this on appear and on change.
    func takeTalkRequest() -> Bool {
        guard handled < talkRequests else { return false }
        handled = talkRequests
        return true
    }
}

struct TalkToAmikaIntent: AppIntent {
    static var title: LocalizedStringResource { "Talk to Amika" }
    static var description: IntentDescription { IntentDescription("Opens Amika and starts listening.") }
    /// watchOS 26: replaces the deprecated openAppWhenRun. The app comes to the front and runs perform() there.
    static var supportedModes: IntentModes { .foreground }

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.shared.requestTalk()
        return .result()
    }
}
