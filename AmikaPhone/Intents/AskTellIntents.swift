// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// "Ask Amika" and "Tell Amika" (docs/briefs/ways-in.md): their words go through the one door every turn uses (the
// crisis screen, then the hands, then her mind, then the care rules), routed by AmikaCore IntentDoor. A flagged turn
// is answered with the fixed crisis reply, numbers first, and the app is not brought to the front (a confirm prompt
// must not stand before the numbers, reviewer round 38-2); the card is on screen when the app next opens. Her mind's
// words are never handed to Siri.
// The App Intents pages read: developer.apple.com/documentation/appintents/appintent/supportedmodes (iOS 26),
// .../appintents/appintent/continueinforeground(_:alwaysconfirm:), .../appintents/returnsvalue, .../providesdialog.
// NOT MEASURED: whether Siri keeps the app closed for an unflagged Ask, how long Siri waits for her reply, and the
// crisis hand-off to the app, on a real iPhone (docs/LAB.md, ways-in).
import AppIntents
import Foundation
import AmikaCore

struct AskAmikaIntent: AppIntent {
    static var title: LocalizedStringResource { "Ask Amika" }
    /// A locked iPhone: Ask reads what she knows aloud and Tell writes into her memory, so the device running it must
    /// be unlocked (developer.apple.com/documentation/appintents/intentauthenticationpolicy/requireslocaldeviceauthentication:
    /// "The system asks the person to unlock their device if it's currently locked, even if the request originated from
    /// an already authenticated Apple Watch or remote device"). The default, alwaysAllowed, runs "when the device is locked".
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    static var description: IntentDescription { IntentDescription("Asks Amika something and gives her answer.") }
    /// In the background when it can; the app comes up only when the screen did not clear the words (continueInForeground).
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "Question", requestValueDialog: "What would you like to ask Amika?")
    var question: String

    init() {}

    init(question: String) { self.question = question }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let answer = await PhoneIntentDoor.run(.ask, words: question)
        // A flagged turn never asks for the front (IntentAnswer.foreground): its numbers are the dialog, first.
        let opened = await PhoneIntentDoor.openIfNeeded(answer) { try await continueInForeground(nil, alwaysConfirm: false) }
        let said = IntentDoor.afterOpening(answer, opened: opened).spoken
        return .result(value: said, dialog: "\(said)")
    }
}

struct TellAmikaIntent: AppIntent {
    static var title: LocalizedStringResource { "Tell Amika" }
    /// A locked iPhone: Ask reads what she knows aloud and Tell writes into her memory, so the device running it must
    /// be unlocked (developer.apple.com/documentation/appintents/intentauthenticationpolicy/requireslocaldeviceauthentication:
    /// "The system asks the person to unlock their device if it's currently locked, even if the request originated from
    /// an already authenticated Apple Watch or remote device"). The default, alwaysAllowed, runs "when the device is locked".
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    static var description: IntentDescription { IntentDescription("Tells Amika a quick thought to keep.") }
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "Thought", requestValueDialog: "What should Amika keep?")
    var thought: String

    init() {}

    init(thought: String) { self.thought = thought }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let answer = await PhoneIntentDoor.run(.tell, words: thought)
        // A flagged turn never asks for the front (IntentAnswer.foreground): its numbers are the dialog, first.
        let opened = await PhoneIntentDoor.openIfNeeded(answer) { try await continueInForeground(nil, alwaysConfirm: false) }
        let said = IntentDoor.afterOpening(answer, opened: opened).spoken
        return .result(value: said, dialog: "\(said)")
    }
}

/// Siri phrases, Shortcuts, Spotlight and the Action Button get these with no setup (App Shortcuts page:
/// "the shortcuts you create are available as soon as someone installs your app").
struct AmikaPhoneShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PhoneTalkIntent(),
                    phrases: ["Talk to \(.applicationName)", "Open \(.applicationName) and listen", "Start talking to \(.applicationName)"],
                    shortTitle: "Talk to Amika", systemImageName: "mic.fill")
        AppShortcut(intent: AskAmikaIntent(),
                    phrases: ["Ask \(.applicationName)", "Ask \(.applicationName) something", "I have a question for \(.applicationName)"],
                    shortTitle: "Ask Amika", systemImageName: "bubble.left.fill")
        AppShortcut(intent: TellAmikaIntent(),
                    phrases: ["Tell \(.applicationName)", "Tell \(.applicationName) something", "Note for \(.applicationName)"],
                    shortTitle: "Tell Amika", systemImageName: "text.bubble.fill")
    }
}
