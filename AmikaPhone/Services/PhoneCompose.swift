import AmikaCore
import Contacts
import Foundation
import MessageUI
import UIKit

// docs/briefs/errands.md step 7: she opens the system's message sheet, prefilled, or iOS's call prompt; the person
// sends or calls. She never sends or dials by herself: MFMessageComposeViewController sends only on their Send, and iOS
// asks before any call an app starts with a tel: link. A name is looked up in their contacts on the iPhone, only once
// iOS allows it (NSContactsUsageDescription); names and numbers are read for this one ask, never kept, never sent.
// Who they meant is decided in AmikaCore (HandsCompose.match); her lines are AmikaCore's.

@MainActor
enum PhoneCompose {
    private static let closer = SheetCloser()

    static func line(_ order: ComposeOrder) async -> String {
        switch order.kind {
        case .message: return await message(order)
        case .call: return await call(order)
        }
    }

    private static func message(_ order: ComposeOrder) async -> String {
        guard MFMessageComposeViewController.canSendText() else { return HandsCompose.cannotText }
        let match = await lookUp(order.to)
        let sheet = MFMessageComposeViewController()
        sheet.messageComposeDelegate = closer
        sheet.body = order.body
        let line: String
        switch match {
        case .number(let n)?:
            sheet.recipients = [n]
            line = HandsCompose.messageReady(order.to)
        case .one(let name, let number)?:
            sheet.recipients = [number]
            line = HandsCompose.messageReady(name)
        case .several(let names)?:
            return HandsCompose.several(order.to, names)
        case .none?, nil:
            // No contact (or no access): the sheet opens with their words, and they choose who it goes to.
            line = HandsCompose.messagePickRecipient(order.to)
        }
        guard let top = topController() else { return HandsCompose.cannotText }
        top.present(sheet, animated: true)
        return line
    }

    private static func call(_ order: ComposeOrder) async -> String {
        let match = await lookUp(order.to)
        let number: String
        let name: String
        switch match {
        case .number(let n)?: (number, name) = (n, order.to)
        case .one(let found, let n)?: (number, name) = (n, found)
        case .several(let names)?: return HandsCompose.several(order.to, names)
        case .none?: return HandsCompose.notFound(order.to)
        case nil: return HandsCompose.contactsDenied
        }
        let digits = number.filter { $0.isNumber || $0 == "+" }
        guard let url = URL(string: "tel:\(digits)"), UIApplication.shared.canOpenURL(url) else { return HandsCompose.cannotCall }
        // iOS shows its own prompt ("Call …?") before anything is dialed.
        guard await UIApplication.shared.open(url) else { return HandsCompose.cannotCall }
        return HandsCompose.callAsked(name)
    }

    /// Who they meant: a number said out loud, or their contact by that name. nil: no access to their contacts.
    private static func lookUp(_ said: String) async -> HandsCompose.Match? {
        if let n = HandsCompose.number(said) { return .number(n) }
        let store = CNContactStore()
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized, .limited: break
        case .notDetermined:
            guard (try? await store.requestAccess(for: .contacts)) == true else { return nil }
        default: return nil
        }
        var wanted = said.lowercased()
        if wanted.hasPrefix("my ") { wanted = String(wanted.dropFirst(3)) }
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        var seen = Set<String>()
        var contacts: [ComposeContact] = []
        for alias in HandsCompose.family[wanted] ?? [wanted] {
            let found = (try? store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: alias), keysToFetch: keys)) ?? []
            for c in found where seen.insert(c.identifier).inserted {
                let name = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                contacts.append(ComposeContact(name: name, nickname: c.nickname, numbers: c.phoneNumbers.map(\.value.stringValue)))
            }
        }
        return HandsCompose.match(said, contacts: contacts)
    }

    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = (scene?.windows.first(where: \.isKeyWindow) ?? scene?.windows.first)?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}

/// Closes the message sheet when they send or cancel it. It reads nothing of the message.
@MainActor
final class SheetCloser: NSObject, MFMessageComposeViewControllerDelegate {
    nonisolated func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                                  didFinishWith result: MessageComposeResult) {
        Task { @MainActor in controller.dismiss(animated: true) }
    }
}
