// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// Compiled into the Watch app AND the complication extension (project.yml): the Control Center / Smart Stack control
// (AmikaComplication/TalkControl.swift) runs this intent. Apple's controls article
// (developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system): "Set your
// control's action to an app intent that conforms to OpenIntent to open your app when someone uses a control", with
// the intent in both targets. Before ways-in it was a plain AppIntent writing IntentInbox.shared, which in the
// extension's process is a different object from the app's: the Talk could never start (docs/briefs/ways-in.md).
// Now it is an OpenIntent, and the request also goes through the App Group (AmikaCore TalkRequestMailbox), which the
// app takes when it comes to the front, whichever process ran perform(). NOT MEASURED on a real Watch (docs/LAB.md).
// Ideas from a shipped Apache-2.0 open-source Watch voice loop (docs/REUSE.md section 1 item 6); no code copied.
import AppIntents
import Foundation
import Observation
import AmikaCore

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

    /// A Talk asked in another process (the control's intent run in the extension) or by an amika://talk link: taken
    /// from the App Group once, when the app is in front, and turned into a request here.
    func takeFromMailbox() {
        guard let defaults = PetStore.shared, TalkRequestMailbox(defaults: defaults).take() else { return }
        requestTalk()
    }

    /// True once per request: Home calls this on appear and on change.
    func takeTalkRequest() -> Bool {
        guard handled < talkRequests else { return false }
        handled = talkRequests
        return true
    }
}

/// Where an open intent lands. One case today: Talk.
enum AmikaPlace: String, AppEnum {
    case talk

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Place in Amika" }
    static var caseDisplayRepresentations: [AmikaPlace: DisplayRepresentation] { [.talk: "Talk"] }
}

struct TalkToAmikaIntent: OpenIntent {
    static var title: LocalizedStringResource { "Talk to Amika" }
    static var description: IntentDescription { IntentDescription("Opens Amika and starts listening.") }

    @Parameter(title: "Place", default: .talk)
    var target: AmikaPlace

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        // The App Group first: it reaches the app from any process. In the app's own process the inbox takes it now.
        if let defaults = PetStore.shared { TalkRequestMailbox(defaults: defaults).request() }
        if Bundle.main.bundleURL.pathExtension == "app" { IntentInbox.shared.takeFromMailbox() }
        return .result()
    }
}

// ways-in step 2: the Errand control (AmikaComplication/ErrandControl.swift) runs this, in the app and the extension.
/// The Errand control's intent (compiled here so the complication extension has it too, as TalkToAmikaIntent): opens the app,
/// which opens the Errand screen and starts listening when errands are on.
/// The Errand control's own OpenIntent target: each OpenIntent needs a target type of its own (the App Intents metadata
/// processor refuses two with AmikaPlace, Compile 50500198371).
enum ErrandPlace: String, AppEnum {
    case errand

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Errand in Amika" }
    static var caseDisplayRepresentations: [ErrandPlace: DisplayRepresentation] { [.errand: "Errand"] }
}

struct StartErrandIntent: OpenIntent {
    static var title: LocalizedStringResource { "Start an Errand with Amika" }
    static var description: IntentDescription { IntentDescription("Opens Amika on the wrist and listens for one thing to do.") }

    @Parameter(title: "Place", default: .errand)
    var target: ErrandPlace

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        if let defaults = PetStore.shared { ErrandRequestMailbox(defaults: defaults).request() }
        return .result()
    }
}
