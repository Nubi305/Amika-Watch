// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import AppIntents
import Foundation
import Observation
import AmikaCore

// Hands-free ways in (steal list #5, docs/V15_DESIGN.md section 7). This piece builds no always-on "Hey Amika" wake
// word: watchOS gives third-party apps no on-device keyword detector, and spec 16.4 forbids always-on listening by
// default (battery and privacy). These intents run from the Shortcuts app and, where the system allows, from Siri
// phrases and the Action Button (Ultra). NOT MEASURED: whether Siri phrases and the Action Button reach them on a free
// Apple ID (Personal Team, no Siri capability; memory/findings/listening.md). Apple's App Shortcuts page names no Siri
// capability requirement; the Siri capability is documented for SiriKit authorization. This app adds no Siri entitlement.
// The opt-in Always Listening switch (D-007) is a separate engine that calls WatchViewModel.startTurnFromWake().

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
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.shared.requestTalk()
        return .result()
    }
}

struct QuickIdeaIntent: AppIntent {
    static var title: LocalizedStringResource { "Save a Quick Idea" }
    static var description: IntentDescription { IntentDescription("Saves an idea for Amika. It is sent to your iPhone when it is near.") }

    @Parameter(title: "Idea", requestValueDialog: "What's your idea?")
    var idea: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard IdeaStore.shared.save(idea) else { return .result(dialog: "I didn't catch an idea.") }
        return .result(dialog: "Saved your idea.")
    }
}

struct AmikaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TalkToAmikaIntent(),
                    phrases: ["Talk to \(.applicationName)", "Ask \(.applicationName)", "Open \(.applicationName) and listen"],
                    shortTitle: "Talk to Amika", systemImageName: "mic.fill")
        AppShortcut(intent: QuickIdeaIntent(),
                    phrases: ["Save an idea in \(.applicationName)", "\(.applicationName) quick idea", "New idea for \(.applicationName)"],
                    shortTitle: "Quick Idea", systemImageName: "lightbulb.fill")
    }
}
