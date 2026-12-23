// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AmikaCore
import Intents
import SwiftUI
import UIKit
import UserNotifications

/// everywhere step 1 (AmikaCore HerMessage, tested there): her lines arrive as messages from "Amika" with her face.
/// Before one of her notifications is booked, it joins her one thread and, when the build was signed with
/// Communication Notifications, is updated from an incoming INSendMessageIntent whose sender is her: name, handle and
/// her resting face drawn here, on the device, from the one look source (HerLookSource on `.notification`): her imported
/// art, and no picture without it, as on her reminders (PhoneHerPicture). The check-in's is the calm one.
/// The intent carries no words. Without the entitlement, or if iOS refuses the update, the notification goes as it was,
/// titled "Amika". (PhoneHerMessages is Reply for Me, not this.)
@MainActor
enum PhoneMessageFace {
    /// testflight.yml sets this Info.plist flag only when it signs the app with the entitlement.
    static var entitled: Bool { Bundle.main.object(forInfoDictionaryKey: HerMessage.entitledInfoKey) as? Bool == true }

    /// Her face as last drawn, with what it was drawn from: another pack or care makes it stale.
    private struct Drawn {
        let image: INImage
        let version: String?
        let calm: Bool
    }
    private static var drawn: Drawn?

    private static func face(calm: Bool) -> INImage? {
        let calm = calm || AliveCareSource.now  // AmikaStill asks it too: kept by what was really drawn
        let version = ArtPackFiles.kept.version
        if let drawn, drawn.version == version, drawn.calm == calm { return drawn.image }
        let side = CGFloat(HerMessage.faceSide)
        let still = AmikaStill(state: HerMessage.faceState, size: side, surface: .notification, care: calm)
        let renderer = ImageRenderer(content: still.frame(width: side, height: side))
        renderer.scale = 3
        guard let png = renderer.uiImage?.pngData() else { return nil }
        let made = Drawn(image: INImage(imageData: png), version: version, calm: calm)
        drawn = made
        return made.image
    }

    /// Delete All: her face is drawn again next time.
    static func forgetFace() { drawn = nil }

    /// Her notification as it is booked: in her thread, and from her when the build allows it. Others go unchanged.
    static func styled(_ content: UNMutableNotificationContent, identifier: String) async -> UNNotificationContent {
        guard HerMessage.isHers(identifier: identifier) else { return content }
        content.threadIdentifier = HerMessage.threadIdentifier
        guard case .communication(let look) = HerMessage.style(entitled: entitled, look: HerLookSource.now(on: .notification).look) else {
            return content
        }
        let kind = content.userInfo["kind"] as? String
        let image = HerMessage.showsPicture(look) ? face(calm: HerMessage.calmFace(kind: kind)) : nil
        let sender = INPerson(personHandle: INPersonHandle(value: HerMessage.senderHandle, type: .unknown),
                              nameComponents: nil, displayName: HerMessage.senderName, image: image,
                              contactIdentifier: nil, customIdentifier: HerMessage.senderHandle)
        let intent = INSendMessageIntent(recipients: nil, outgoingMessageType: .outgoingMessageText, content: nil,
                                         speakableGroupName: nil, conversationIdentifier: HerMessage.conversationIdentifier,
                                         serviceName: nil, sender: sender, attachments: nil)
        if let image { intent.setImage(image, forParameterNamed: \.sender) }
        let interaction = INInteraction(intent: intent, response: nil)
        interaction.direction = .incoming
        try? await interaction.donate()
        do {
            return try content.updating(from: intent)
        } catch {
            AmikaLog.app.info("her message: iOS kept it plain")  // no words
            return content
        }
    }

    /// Delete All: the donations go (Siri's suggestions of her), and her face is drawn again.
    static func wipe() async {
        try? await INInteraction.deleteAll()
        forgetFace()
    }
}
