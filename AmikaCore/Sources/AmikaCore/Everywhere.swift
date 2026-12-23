import Foundation

// Everywhere (docs/briefs/everywhere.md): she is present where the person already looks on the iPhone and the Watch,
// not only inside the app. Every rule the surfaces follow lives here, as pure functions of their inputs, so a fixed
// clock tests each one on Linux (R-024). The apps and the extensions only draw what these say. Ideas, not code (R-017).

// MARK: - Step 1: her messages look like her

/// Her lines as messages from a person: a communication notification from "Amika" with her face, in one thread.
/// The iPhone donates an INSendMessageIntent whose sender is `HerMessage.sender…` and whose image is her resting face,
/// drawn on the device from her one look (HerLookSource: her imported art; without it, no picture). The intent carries NO
/// words: her line is the notification's body, which already follows "Keep her words off the locked screen", so no
/// word of hers or theirs reaches Siri's suggestions, and a flagged turn's words can never ride along.
public enum HerMessage {
    public static let senderName = "Amika"
    /// The handle iOS keys her by (Focus, the thread's avatar). Not an address anyone can write to.
    public static let senderHandle = "amika.on-device"
    /// One thread for everything she says first: her morning line, follow-ups, the check-in, asks and recaps.
    public static let threadIdentifier = SpeaksFirstPlan.threadIdentifier
    /// The conversation iOS groups her messages under (the same thread).
    public static let conversationIdentifier = SpeaksFirstPlan.threadIdentifier
    /// Her face's side in points, drawn at the screen's scale (iOS shows it at 40 pt at most).
    public static let faceSide: Double = 128
    /// The face she shows on her messages: at rest.
    public static let faceState: PetState = .idle

    /// The notifications that are her messages, by identifier: what she says first (speaks-first's lines, the
    /// check-in included) and the recaps the person switched on. Their own reminders, timers, the hourly and the
    /// Bridge's alerts are not her talking: they stay plain.
    public static func isHers(identifier: String) -> Bool {
        identifier.hasPrefix(SpeaksFirstPlan.identifierPrefix) || identifier.hasPrefix(RecapKind.identifierPrefix)
    }

    /// How her message is shown.
    public enum Style: Sendable, Equatable {
        /// A communication notification from Amika with her look (HerLook.pick on `.notification`).
        case communication(HerLook)
        /// A plain notification titled "Amika": the build lacks the Communication Notifications entitlement
        /// (`entitled` false), or iOS refused the update.
        case plain
    }

    public static func style(entitled: Bool, look: HerLook) -> Style {
        entitled ? .communication(look) : .plain
    }

    /// Only her imported art is a picture of her on a message: the glow would say nothing there (as on her reminders).
    public static func showsPicture(_ look: HerLook) -> Bool { look == .artPack }

    /// Whether her picture on this message is the calm one: the check-in after a flagged turn, by its `kind`
    /// (SpeaksFirstKind's raw value, in userInfo["kind"]), as the Watch draws it (WristTap.card).
    public static func calmFace(kind: String?) -> Bool { kind == SpeaksFirstKind.checkIn.rawValue }

    /// The Info.plist key the build sets when it was signed with Communication Notifications (testflight.yml's
    /// `communication_notifications` on). Without it the app never asks iOS to update the content.
    public static let entitledInfoKey = "AmikaCommunicationNotifications"
    /// The entitlement itself, added by testflight.yml only when its input is on (the identifier needs it ticked).
    public static let entitlement = "com.apple.developer.usernotifications.communication"
}

// MARK: - What the setup check says about these surfaces

/// One line each for "Is she working?" (the first-run branch's check) and Settings' "Where she shows up": what this
/// build and this phone give her surfaces, and what the missing piece would add. Never the group's name or a team id.
public enum EverywhereSetup {
    public static let appGroupMissing = "Widgets and the Watch face show a soft glow, not her face or her day: their App "
        + "Group isn't on this build yet. With it, they'd show her face, her mood and what's next."
    public static let appGroupPresent = "Widgets and the Watch face share her face and her day with the app."
    public static let communicationMissing = "Her messages come as plain notifications. With Communication "
        + "Notifications on this build, they'd come from Amika with her face, and you could let her through a Focus."
    public static let communicationPresent = "Her messages come from Amika with her face. To let her through a Focus, "
        + "add Amika under the Focus's allowed apps or people."

    /// Whether the widgets share the app's group, from the Device day's flags: no group built, or iOS gave none, or
    /// the widget was signed without it: false; the widget's own profile not read: nil (left out, not guessed).
    public static func appGroupShared(_ group: DeviceAppGroup) -> Bool? {
        guard group.configured, group.container != false else { return false }
        guard let same = group.widgetSameGroup else { return nil }
        return same && group.container == true
    }

    /// `appGroupShared`: nil when not read yet (the line is left out rather than guessed).
    public static func lines(appGroupShared: Bool?, communicationEntitled: Bool) -> [String] {
        var out: [String] = []
        if let appGroupShared { out.append(appGroupShared ? appGroupPresent : appGroupMissing) }
        out.append(communicationEntitled ? communicationPresent : communicationMissing)
        return out
    }
}
