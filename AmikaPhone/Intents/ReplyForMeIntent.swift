// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// her-messages step 1 (docs/briefs/her-messages.md): "Reply for Me", for a Shortcuts personal automation ("When I get
// a message from <the people they chose>", Run Immediately). The automation hands her the message and its sender; she
// returns her reply, or nothing, and the automation's Send Message action sends it only when there is one. She never
// opens the app for it (background only). What she does is AmikaCore's HerMessages, through PhoneHerMessages.
// Apple's pages read: developer.apple.com/documentation/appintents/appintent/supportedmodes (iOS 26),
// .../appintents/returnsvalue, .../appintents/intentauthenticationpolicy.
// NOT MEASURED (a real iPhone only): the automation running it while the phone is locked, its Sender as text, and how
// long the automation waits for the returned value.
import AppIntents
import Foundation
import AmikaCore

struct ReplyForMeIntent: AppIntent {
    static var title: LocalizedStringResource { "Reply for Me" }
    static var description: IntentDescription {
        IntentDescription("Gives Amika's reply to a message from someone you chose, or nothing when she holds it for you. Use it in a message automation, then send the reply only if it has any value.")
    }
    /// Never the front: the person is not involved in every step (R-27802).
    static var supportedModes: IntentModes { [.background] }
    /// Messages come while the phone is locked: the automation must be able to run it then. Her file is readable after
    /// the first unlock (PrivateFile.protection).
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

    @Parameter(title: "Message")
    var message: String

    /// The automation's Sender: the contact's name, or the number or address when it has no contact.
    @Parameter(title: "Sender")
    var sender: String

    /// How many people the message went to (Count of the message's Recipients), when the automation passes it: two or more
    /// is a group chat, which she never answers. NOT MEASURED (a real iPhone only): what Shortcuts gives here, and whether
    /// it counts the person.
    @Parameter(title: "Number of Recipients")
    var recipients: Int?

    init() {}

    init(message: String, sender: String) { (self.message, self.sender) = (message, sender) }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: await PhoneHerMessages.shared.reply(to: message, from: sender, recipients: recipients))
    }
}
