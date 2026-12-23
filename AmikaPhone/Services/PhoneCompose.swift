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
    /// The sheet she brought up, until they send or cancel it: Delete All closes it (the lead's review, SHOULD 4).
    private static weak var shown: MFMessageComposeViewController?

    /// The lead's review, SHOULD 2: what the errand gave, an answer or a refusal; her lines carry no contact's name
    /// (SHOULD 3), so nothing from their contacts is filed or reaches the Mac.
    static func result(_ order: ComposeOrder) async -> HandsErrandResult {
        switch order.kind {
        case .message: return await message(order)
        case .call, .facetime: return await call(order)
        }
    }

    /// They sent or cancelled it.
    static func closed(_ sheet: MFMessageComposeViewController) { if shown === sheet { shown = nil } }

    /// Delete All: a message sheet still open (or waiting unseen) goes, with their words in it.
    static func dismissAll() {
        shown?.dismiss(animated: false)
        shown = nil
    }

    private static func message(_ order: ComposeOrder) async -> HandsErrandResult {
        guard MFMessageComposeViewController.canSendText() else { return .failed(HandsCompose.cannotText) }
        // SHOULD 4: only on an iPhone that is open in front of them; never presented unseen behind a lock (a Watch ask)
        // reach: a Watch ask with the iPhone not in front goes to the Watch's own Messages, for their Send there
        let wrist = PhoneReach.shared.fromWatch
        let top = topController()
        guard top != nil || wrist else { return .failed(HandsCompose.openIPhone) }
        let match: HandsCompose.Match?
        do { match = try await lookUp(order.to) } catch { return .failed(HandsCompose.contactsSlow) }
        guard let top else {
            switch match {
            case .number(let n)?, .one(_, let n)?:
                guard !PhoneHands.shared.stoppedHere else { return .failed(HandsCompose.cannotText) }
                return PhoneReach.shared.wrist(message: n, body: order.body ?? "")
            case .several(let names)?:
                PhoneReach.shared.desk.ask(.which(order), now: Date())
                return .answered(HandsCompose.several(order.to, names), filed: HandsCompose.severalHistory(order.to))
            case .none?: return .failed(HandsCompose.notFound(order.to))
            case nil: return .failed(HandsCompose.contactsDenied)
            }
        }
        let sheet = MFMessageComposeViewController()
        sheet.messageComposeDelegate = closer
        sheet.body = order.body
        let line: String
        switch match {
        case .number(let n)?:
            sheet.recipients = [n]
            line = HandsCompose.messageReady
        case .one(_, let number)?:
            sheet.recipients = [number]
            line = HandsCompose.messageReady
        case .several(let names)?:
            // MUST 1 (hands-more review): the names are said so they can pick, never filed (her history reaches the Mac)
            PhoneReach.shared.desk.ask(.which(order), now: Date())  // reach: their next word may be the full name
            return .answered(HandsCompose.several(order.to, names), filed: HandsCompose.severalHistory(order.to))
        case .none?, nil:
            // No contact (or no access): the sheet opens with their words, and they choose who it goes to.
            line = HandsCompose.messagePickRecipient(order.to)
        }
        guard !PhoneHands.shared.stoppedHere else { return .failed(HandsCompose.cannotText) }  // Stop while the name was looked up: no sheet, no line
        guard topController() === top else { return .failed(HandsCompose.openIPhone) }  // the iPhone was locked meanwhile
        dismissAll()
        top.present(sheet, animated: true)
        shown = sheet
        return .answered(line)
    }

    private static func call(_ order: ComposeOrder) async -> HandsErrandResult {
        // SHOULD 4: from the background (a Watch ask, the iPhone locked) iOS opens nothing; that is not "can't make calls"
        // reach: a Watch ask is put to them on the Watch (a phone call; FaceTime video needs the iPhone)
        let wrist = PhoneReach.shared.fromWatch && order.kind == .call && topController() == nil
        guard topController() != nil || wrist else { return .failed(HandsCompose.openIPhone) }
        let match: HandsCompose.Match?
        do { match = try await lookUp(order.to) } catch { return .failed(HandsCompose.contactsSlow) }
        let number: String
        switch match {
        case .number(let n)?: number = n
        case .one(_, let n)?: number = n
        case .several(let names)?:
            PhoneReach.shared.desk.ask(.which(order), now: Date())  // reach: their next word may be the full name
            return .answered(HandsCompose.several(order.to, names), filed: HandsCompose.severalHistory(order.to))
        case .none?: return .failed(HandsCompose.notFound(order.to))
        case nil: return .failed(HandsCompose.contactsDenied)
        }
        guard !PhoneHands.shared.stoppedHere else { return .failed(HandsCompose.cannotCall) }  // Stop: no prompt, no line
        if wrist { return PhoneReach.shared.wrist(call: number) }
        let digits = number.filter { $0.isNumber || $0 == "+" }
        // NIT 8: FaceTime opens FaceTime (facetime:), a call the phone (tel:). NIT 6: no canOpenURL (it needs
        // LSApplicationQueriesSchemes and may answer false for both): `open` itself says whether iOS took it.
        let scheme = order.kind == .facetime ? "facetime" : "tel"
        guard !digits.isEmpty, let url = URL(string: "\(scheme):\(digits)") else { return .failed(HandsCompose.cannotCall) }
        // iOS shows its own prompt ("Call …?") before anything is dialed.
        // review-62: no answer in time is not a refusal (the prompt may still come): said as asked, as below.
        guard await Deadline.value(within: AwaitBound.open, { @MainActor () async -> Bool? in await UIApplication.shared.open(url) }) ?? true else {
            return .failed(topController() == nil ? HandsCompose.openIPhone : HandsCompose.cannotCall)
        }
        return .answered(order.kind == .facetime ? HandsCompose.facetimeAsked : HandsCompose.callAsked)
    }

    private struct Slow: Error {}

    private nonisolated static func keys() -> [CNKeyDescriptor] {
        [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
    }

    /// Who they meant: a number said out loud, or their contact by that name. nil: no access to their contacts.
    /// Throws `Slow` when Contacts did not answer in time.
    /// her-messages step 3 reads it too (PhoneHerMessages.queueSend): the number she sends to.
    static func lookUp(_ said: String) async throws -> HandsCompose.Match? {
        if let n = HandsCompose.number(said) { return .number(n) }
        let store = CNContactStore()
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized, .limited: break
        case .notDetermined:
            guard (try? await store.requestAccess(for: .contacts)) == true else { return nil }
        default: return nil
        }
        let spoken = said.lowercased()
        let wanted = spoken.hasPrefix("my ") ? String(spoken.dropFirst(3)) : spoken
        // Off the main thread, bounded: their contacts can be many, and the store reads them on the caller's thread.
        guard let contacts = await OffMain.read(within: AwaitBound.personalRead, { () -> [ComposeContact] in
            let store = CNContactStore()
            var seen = Set<String>()
            var contacts: [ComposeContact] = []
            for alias in HandsCompose.family[wanted] ?? [wanted] {
                let found = (try? store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: alias), keysToFetch: keys())) ?? []
                for c in found where seen.insert(c.identifier).inserted {
                    let name = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                    contacts.append(ComposeContact(name: name, nickname: c.nickname, numbers: c.phoneNumbers.map(\.value.stringValue)))
                }
            }
            return contacts
        }) else { throw Slow() }
        return HandsCompose.match(said, contacts: contacts)
    }

    /// The top of an iPhone scene open in front of them; nil in the background or behind the lock (SHOULD 4: never a
    /// background scene, where a sheet would wait unseen and show up later prefilled).
    private static func topController() -> UIViewController? {
        guard UIApplication.shared.applicationState == .active else { return nil }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) else { return nil }
        var top = (scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first)?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}

/// Closes the message sheet when they send or cancel it. It reads nothing of the message.
@MainActor
final class SheetCloser: NSObject, MFMessageComposeViewControllerDelegate {
    nonisolated func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                                  didFinishWith result: MessageComposeResult) {
        Task { @MainActor in
            controller.dismiss(animated: true)
            PhoneCompose.closed(controller)
        }
    }
}
