// Written on Linux (docs/DECISIONS.md D-07); compiled and UI-tested by the macOS CI.
import Foundation
import Observation
import SwiftUI
import WatchConnectivity
import AmikaCore

/// Quick Ideas waiting for the iPhone (steal list #17). Kept on disk until the iPhone answers `quick_idea_ack`, so an
/// idea dictated with the iPhone away is sent later and survives the app being closed. Each idea goes with
/// `transferUserInfo`: the system queues it and delivers it in the background when the iPhone is back, which is the
/// "background retry" without a timer. Used by the Quick Idea screen and by the Siri / Action Button intent.
@MainActor
@Observable
final class IdeaStore {
    static let shared = IdeaStore()

    private(set) var outbox: IdeaOutbox
    /// Set when the outbox was full and the oldest idea had to go (shown once on the Quick Idea screen).
    private(set) var droppedOldest = false

    private let defaults: UserDefaults
    private static let key = "amika.ideaOutbox"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(IdeaOutbox.self, from: data) {
            outbox = saved
        } else {
            outbox = IdeaOutbox()
        }
    }

    var waitingLine: String? { outbox.waitingLine(for: "iPhone") }

    /// Saves dictated text as an idea and starts sending it. Returns false when there was nothing to save.
    @discardableResult
    func save(_ text: String) -> Bool {
        guard let idea = QuickIdea.make(text, at: Date()) else { return false }
        droppedOldest = outbox.add(idea) != nil
        persist()
        send([idea])
        return true
    }

    func acknowledge(_ id: String) {
        outbox.acknowledge(id)
        persist()
    }

    /// Delete All (M6): forget every waiting idea on this Watch. Not wired yet: no app-side Delete All exists.
    func wipe() {
        outbox = IdeaOutbox()
        droppedOldest = false
        defaults.removeObject(forKey: Self.key)
    }

    /// Hands every waiting idea that is not already in the system's transfer queue to WatchConnectivity again
    /// (after a relaunch, or when the iPhone comes back).
    func resendWaiting() {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        let queued = Set(WCSession.default.outstandingUserInfoTransfers.compactMap { $0.userInfo["id"] as? String })
        send(outbox.pending.filter { !queued.contains($0.id) })
    }

    private func send(_ ideas: [QuickIdea]) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        for idea in ideas { WCSession.default.transferUserInfo(WCMessage.quickIdea(idea).dictionary()) }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(outbox) { defaults.set(data, forKey: Self.key) }
    }
}

/// The Quick Idea screen: dictate (or scribble) one idea, it is saved at once and sent when it can be.
struct QuickIdeaView: View {
    @State private var draft = ""
    @State private var saved = false
    private var store: IdeaStore { IdeaStore.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "lightbulb.fill").font(.title2).foregroundStyle(.yellow).accessibilityHidden(true)
                TextField(AccessibilityText.label(.quickIdeaField), text: $draft)
                    .accessibilityIdentifier("quickIdeaField")
                    .onSubmit(save)
                Button(AccessibilityText.label(.saveIdea), action: save)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("saveIdeaButton")
                if saved {
                    Text("Saved").font(.footnote).foregroundStyle(.green).accessibilityIdentifier("ideaSavedLabel")
                }
                if let waiting = store.waitingLine {
                    Text(waiting).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                if store.droppedOldest {
                    Text("Too many ideas waiting: the oldest was removed").font(.footnote).foregroundStyle(.orange)
                }
            }
            .padding(8)
        }
        .navigationTitle("Quick Idea")
    }

    private func save() {
        guard store.save(draft) else { return }
        draft = ""
        saved = true
        Haptics.play(.success)
    }
}
