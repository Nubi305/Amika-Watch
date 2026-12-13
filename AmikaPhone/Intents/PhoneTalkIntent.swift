// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// Compiled into the iPhone app AND its widget extension (project.yml): the Control Center and Lock Screen control
// (AmikaWidgets/TalkControlPhone.swift) runs this intent. Apple's controls article
// (developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system): "Set your
// control's action to an app intent that conforms to OpenIntent to open your app when someone uses a control" and
// "The system requires the Target Membership of the app intent to be set to both the app and the widget extension to
// open the app." Whichever process runs perform(), the request goes through the App Group (TalkRequestMailbox), so the
// app takes it when it is in front: an in-memory flag in the extension would be a different object.
// NOT MEASURED: the control, Siri phrase, Spotlight and the Action Button on a real iPhone (docs/LAB.md, ways-in).
import AppIntents
import Foundation
import AmikaCore

/// Where an open intent lands. One case today: Talk.
enum AmikaPlace: String, AppEnum {
    case talk

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Place in Amika" }
    static var caseDisplayRepresentations: [AmikaPlace: DisplayRepresentation] { [.talk: "Talk"] }
}

/// "Talk to Amika": opens the app straight into a listening turn, the Talk button's own path.
struct PhoneTalkIntent: OpenIntent {
    static var title: LocalizedStringResource { "Talk to Amika" }
    static var description: IntentDescription { IntentDescription("Opens Amika and starts listening.") }

    @Parameter(title: "Place", default: .talk)
    var target: AmikaPlace

    /// Set by the app at launch (PhoneIntentDoor.takeTalk); nil in the widget extension. When perform() runs in the
    /// app's process with the app already in front, no scene change comes to take the request: this takes it.
    @MainActor static var inApp: (@MainActor () -> Void)?

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        if let defaults = PetStore.shared { TalkRequestMailbox(defaults: defaults).request() }
        Self.inApp?()
        return .result()
    }
}
