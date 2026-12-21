// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import Observation
import UIKit
import UserNotifications
import AmikaCore

/// Quick Ideas from the Watch on their way to the Bridge (steal list #17). The iPhone acknowledges an idea to the
/// Watch once it is saved here, then keeps it until the Bridge answers 200/201. A resend is harmless: the Bridge
/// drops a second copy of the same id.
@MainActor
@Observable
final class IdeaRelay {
    private(set) var outbox: IdeaOutbox
    private(set) var lastError: String?
    private var flushing = false
    /// An idea arrived during a flush: go round again so it doesn't wait for the next connection test.
    private var flushAgain = false
    /// Bumped by wipe(): a flush started before it stops instead of sending the old outbox's ideas.
    private var wipes = 0
    /// idea-care: told when the Bridge held an idea for care (PhoneModel shows the card).
    @ObservationIgnored var onHeldForCare: (@MainActor (QuickIdea) -> Void)?

    private let defaults: UserDefaults
    private static let key = "amika.phoneIdeaOutbox"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(IdeaOutbox.self, from: data) {
            outbox = saved
        } else {
            outbox = IdeaOutbox()
        }
    }

    var waitingLine: String? { outbox.waitingLine(for: "the Bridge") }

    func receive(_ idea: QuickIdea) {
        if outbox.add(idea) != nil { lastError = "Oldest waiting idea dropped - over \(IdeaOutbox.capacity) waiting" }
        persist()
    }

    /// Delete All (M6): forget every waiting idea on this iPhone. A flush under way stops before its next idea.
    func wipe() {
        wipes += 1
        outbox = IdeaOutbox()
        lastError = nil
        defaults.removeObject(forKey: Self.key)
    }

    /// Delete All (review N7): waits (at most 20 s) for a flush under way to end, so no idea reaches the Bridge
    /// after its wipe.
    func waitUntilIdle() async {
        var waited = 0
        while flushing, waited < 200 {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
    }

    /// Sends every waiting idea, oldest first. An idea the Bridge refuses (422 and the like) is dropped and said so;
    /// any other failure (the Bridge is likely off) stops the round and keeps the rest.
    func flush(using client: BridgeClient) async {
        guard !flushing else { flushAgain = true; return }
        flushing = true
        defer { flushing = false }
        let wipesBefore = wipes
        repeat {
            flushAgain = false
            for idea in outbox.pending {
                guard wipes == wipesBefore else { return }  // Delete All came meanwhile
                do {
                    _ = try await client.postIdea(IdeaRequest(idea, source: "watch"))
                    outbox.acknowledge(idea.id)
                    persist()
                    lastError = nil
                } catch let error where IdeaDelivery.heldForCare(error) {
                    // idea-care: the Bridge's crisis screen held it (422 held_for_care): dropped, and the card shows
                    outbox.acknowledge(idea.id)
                    persist()
                    lastError = nil
                    onHeldForCare?(idea)
                } catch let error where IdeaDelivery.isPermanentRejection(error) {
                    outbox.acknowledge(idea.id)
                    persist()
                    lastError = "An idea the Bridge refused was dropped"
                } catch let error as BridgeError {
                    lastError = error.userMessage
                    return
                } catch {
                    lastError = "Bridge offline - ideas wait on this iPhone"
                    return
                }
            }
        } while flushAgain
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(outbox) { defaults.set(data, forKey: Self.key) }
    }
}

/// "Send to Phone" from the Watch (#35): the text goes on the clipboard and into a local notification.
/// (Adding it to Chat is PhoneModel's job.) No custom sound (spec 19.2).
enum PhoneHandoffNotifier {
    @MainActor
    static func deliver(_ handoff: PhoneHandoff) async {
        UIPasteboard.general.string = handoff.text
        let center = UNUserNotificationCenter.current()
        let granted = await PhoneOnboarding.notificationsAllowed(options: [.alert, .badge])  // never over first-run
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "From your Watch"
        content.body = handoff.notificationBody
        content.threadIdentifier = "amika-send-to-phone"
        content.userInfo = ["deep_link": "amika://chat"]
        try? await center.add(UNNotificationRequest(identifier: "send-to-phone-\(handoff.id)", content: content, trigger: nil))
    }
}
