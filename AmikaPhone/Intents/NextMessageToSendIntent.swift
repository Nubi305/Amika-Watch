// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// her-messages step 3 and the steal sweep's #23 (docs/briefs/her-messages.md): "Next Message to Send", the first action
// of the person's Amika Send shortcut (HerMessages.sendSetupSteps). It returns the next message she should send, as a
// dictionary Shortcuts reads ({"recipient", "text", "id"}), or nothing; the shortcut's Send Message sends it. Each
// message is given once (PhoneHerMessages.handOut). With nothing waiting, it offers the newest reply she held that may be
// sent as it is (never one held because the message worried her: HerMessages.offerable, R-46500) and asks the person in
// Shortcuts first; their yes is the approval, bound to that person and those words (#7).
// Apple's page read: developer.apple.com/documentation/appintents/appintent/requestconfirmation(result:confirmationactionname:showprompt:).
// NOT MEASURED (a real iPhone only): the confirmation's look inside a shortcut run from the app, and from the widget.
import AppIntents
import Foundation
import AmikaCore

struct NextMessageToSendIntent: AppIntent {
    static var title: LocalizedStringResource { "Next Message to Send" }
    static var description: IntentDescription {
        IntentDescription("Gives the next message Amika should send for you, with who it goes to, or nothing. With nothing waiting, it asks you about a reply she held. Use it in your Amika Send shortcut, before Send Message.")
    }
    static var supportedModes: IntentModes { [.background] }
    /// It hands over words to send in the person's name: never from a locked phone (#7, safe sending).
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let messages = PhoneHerMessages.shared
        let next = messages.handOut()
        if !next.isEmpty { return .result(value: next) }
        guard let held = messages.offerableHeld(), let draft = held.draft else { return .result(value: "") }
        let ask = "Send to \(held.contactName): \"\(draft)\"? They wrote: \"\(held.incoming)\""
        // A no ends the run here (it throws): nothing is sent, and the reply stays held.
        try await requestConfirmation(result: .result(dialog: "\(ask)"), confirmationActionName: .send)
        return .result(value: messages.approveForShortcut(held.id))
    }
}
