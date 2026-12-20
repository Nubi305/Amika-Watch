// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AmikaCore
import Intents
import SwiftUI
import UIKit
import UserNotifications

/// everywhere step 1 (AmikaCore HerMessage, tested there): her lines arrive as messages from "Amika" with her face.
/// Before one of her notifications is booked, it joins her one thread and, when the build was signed with
/// Communication Notifications, is updated from an incoming INSendMessageIntent whose sender is her: name, handle and
/// her resting face drawn here, on the device, from the imported pack (D-009) or the stand-in. The intent carries no
/// words. Without the entitlement, or if iOS refuses the update, the notification goes as it was, titled "Amika".
@MainActor
enum PhoneHerMessages {
    /// testflight.yml sets this Info.plist flag only when it signs the app with the entitlement.
    static var entitled: Bool { Bundle.main.object(forInfoDictionaryKey: HerMessage.entitledInfoKey) as? Bool == true }

    /// Her face, drawn once a launch (a pack imported later shows from the next launch or after `forgetFace`).
    private static var drawn: (image: INImage, face: HerMessage.Face)?

    static func face() -> (image: INImage, face: HerMessage.Face)? {
        if let drawn { return drawn }
        let fromPack = AliveArtSet.load(targets: AliveArt.targets) != nil
        let side = CGFloat(HerMessage.faceSide)
        let renderer = ImageRenderer(content: AmikaStill(state: HerMessage.faceState, size: side).frame(width: side, height: side))
        renderer.scale = 3
        guard let png = renderer.uiImage?.pngData() else { return nil }
        let made = (INImage(imageData: png), fromPack ? HerMessage.Face.pack : .standIn)
        drawn = made
        return made
    }

    /// A new pack, or Delete All: her face is drawn again next time.
    static func forgetFace() { drawn = nil }

    /// Her notification as it is booked: in her thread, and from her when the build allows it. Others go unchanged.
    static func styled(_ content: UNMutableNotificationContent, identifier: String) async -> UNNotificationContent {
        guard HerMessage.isHers(identifier: identifier) else { return content }
        content.threadIdentifier = HerMessage.threadIdentifier
        let face = face()
        guard case .communication = HerMessage.style(entitled: entitled, packFace: face?.face == .pack), let face else {
            return content
        }
        let sender = INPerson(personHandle: INPersonHandle(value: HerMessage.senderHandle, type: .unknown),
                              nameComponents: nil, displayName: HerMessage.senderName, image: face.image,
                              contactIdentifier: nil, customIdentifier: HerMessage.senderHandle)
        let intent = INSendMessageIntent(recipients: nil, outgoingMessageType: .outgoingMessageText, content: nil,
                                         speakableGroupName: nil, conversationIdentifier: HerMessage.conversationIdentifier,
                                         serviceName: nil, sender: sender, attachments: nil)
        intent.setImage(face.image, forParameterNamed: \.sender)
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
