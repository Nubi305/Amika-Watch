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

// IntentInbox and TalkToAmikaIntent live in TalkIntent.swift: the complication extension compiles that file too,
// for the Control Center control (TalkControl).

struct QuickIdeaIntent: AppIntent {
    static var title: LocalizedStringResource { "Save a Quick Idea" }
    static var description: IntentDescription { IntentDescription("Saves an idea for Amika. It is sent to your phone when it is near.") }

    @Parameter(title: "Idea", requestValueDialog: "What's your idea?")
    var idea: String

    /// idea-care: the crisis screen reads the words before anything is saved or sent (QuickIdeaDoor). A flagged idea
    /// is not kept: the intent says the fixed crisis reply (IntentDoor.crisisReply) and the Watch shows its card.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let wipe = WatchLoneStore.shared.wipes
        let arrival = await IdeaStore.shared.arrive(idea)  // watch-alone: read here in full when no iPhone is in reach
        let settings = IdeaStore.cachedSettings()
        switch arrival {
        case .keep(let kept):
            if WatchLoneStore.shared.wipes == wipe { IdeaStore.shared.save(kept) }  // not after a Delete All in between
        case .care(let notice): IdeaStore.shared.flagged(notice)
        case .nothing: break
        }
        let said = QuickIdeaDoor.spoken(arrival, settings: settings)
        return .result(dialog: "\(said)")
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
