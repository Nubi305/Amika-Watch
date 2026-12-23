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

    /// idea-care: the care of an idea the crisis screen flagged, here (QuickIdeaDoor) or on the iPhone (its late care
    /// line). In memory only, never saved: the Quick Idea screen and Home show its card (WatchViewModel.crisisCard),
    /// for as long as AmikaCore's WristCard keeps it.
    private(set) var care: CareNotice?
    /// Ids of ideas sent in this run, so the iPhone's late care for one is taken (bounded).
    @ObservationIgnored private var recentIds: [String] = []

    /// Saves an idea the crisis screen cleared (QuickIdeaDoor.arrive gave `.keep`) and starts sending it. Raw text is
    /// never saved here: every caller goes through the door first.
    func save(_ idea: QuickIdea) {
        droppedOldest = outbox.add(idea) != nil
        persist()
        recentIds = Array((recentIds + [idea.id]).suffix(16))
        send([idea])
    }

    /// watch-alone: the door, with the words read by the full crisis screen here first when no iPhone is in reach (in
    /// reach, the iPhone's reads them on arrival). A flag that comes after the answer still shows its card.
    func arrive(_ text: String) async -> QuickIdeaDoor.Arrival {
        let at = Date(), id = UUID().uuidString, lone = WatchLoneStore.shared, wipe = lone.wipes
        guard !WatchConnectivityManager.shared.isReachable,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            // a flagged idea is not sent, so the iPhone hears of the flag (review-69)
            lone.tellFlag(id, saidAt: at.timeIntervalSince1970, WatchLone.phrases(text))
            return QuickIdeaDoor.arrive(text, at: at)
        }
        let reading = await lone.read(text) { [weak self] late in
            lone.tellFlag(id, saidAt: at.timeIntervalSince1970, late)
            if let care = late.care { self?.flagged(care) }
        }
        if lone.wipes == wipe { lone.tellFlag(id, saidAt: at.timeIntervalSince1970, reading) }
        return QuickIdeaDoor.arrive(text, at: at, read: reading.care)
    }

    /// A flagged idea: nothing is kept or sent; its card shows.
    func flagged(_ notice: CareNotice) {
        care = TurnVerdicts.stronger(care, notice)
        WristCardStore.shared.after(.flagged(notice))
    }

    /// The idea was sent from this Watch lately (still waiting, or sent in this run).
    func sentRecently(_ id: String) -> Bool {
        recentIds.contains(id) || outbox.pending.contains { $0.id == id }
    }

    /// The card went down by its rule (WristCardStore), so it goes here too.
    func clearCare() { care = nil }

    /// The settings the iPhone last sent (WatchViewModel's cache), for the intent's reply when the app's model is not
    /// up: the card's switch and country.
    static func cachedSettings(_ defaults: UserDefaults = .standard) -> AmikaSettings {
        if let s = defaults.dictionary(forKey: "amika.settings"), case .settings(let sync)? = WCMessage(dictionary: s) {
            return sync.settings
        }
        return AmikaSettings()
    }

    func acknowledge(_ id: String) {
        outbox.acknowledge(id)
        persist()
    }

    /// Delete All (M6): forget every waiting idea on this Watch. Not wired yet: no app-side Delete All exists.
    func wipe() {
        outbox = IdeaOutbox()
        droppedOldest = false
        care = nil
        recentIds = []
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
    /// Its words are being read (a second or more with no iPhone in reach).
    @State private var reading = false
    /// A new key for each flagged idea, so VoiceOver announces its card once.
    @State private var careKey: String?
    private var store: IdeaStore { IdeaStore.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "lightbulb.fill").font(.title2).foregroundStyle(.yellow).accessibilityHidden(true)
                TextField(AccessibilityText.label(.quickIdeaField), text: $draft)
                    .accessibilityIdentifier("quickIdeaField")
                    .onSubmit(save)
                Button(AccessibilityText.label(.saveIdea), action: save)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || reading)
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
                if let card = CrisisCard.forReply(store.care, settings: IdeaStore.cachedSettings()) {
                    CrisisCardView(card: card, announceKey: careKey, onClose: { WristCardStore.shared.after(.closed) })  // idea-care: a flagged idea, never "Saved"
                }
            }
            .padding(8)
        }
        .navigationTitle("Quick Idea")
    }

    /// idea-care: the crisis screen reads the draft first (QuickIdeaDoor). Flagged: nothing is saved or sent, the
    /// draft is cleared and the card shows.
    private func save() {
        guard !reading else { return }
        reading = true
        saved = false
        let words = draft, wipe = WatchLoneStore.shared.wipes
        Task {
            let arrival = await store.arrive(words)
            reading = false
            guard WatchLoneStore.shared.wipes == wipe else { return }  // Delete All in between: nothing of it stays
            switch arrival {
            case .keep(let idea):
                store.save(idea)
                saved = true
                Haptics.play(.success)
            case .care(let notice):
                store.flagged(notice)
                careKey = UUID().uuidString
                Haptics.play(.notification)
            case .nothing:
                return
            }
            if draft == words { draft = "" }  // not what they typed since
        }
    }
}
