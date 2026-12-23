import Foundation

// idea-care (docs/briefs/idea-care.md; the Fable crisis audit, 2026-12-21): a Quick Idea from Siri, Shortcuts, the
// Action Button or the Watch's idea screen goes through the crisis screen before it is kept or sent, as every intent's
// words do (IntentDoor: the verdict comes before any answer, and a flagged entry changes nothing). The Watch reads it
// with the phrase screen (CrisisBackstop, card on); the iPhone reads it again with its full screen
// (PhoneModel.intentScreen) before its relay keeps it. A flagged idea is neither kept nor sent: the card shows instead.
// The verdict is read with the card on, on purpose: the hold applies whatever the card's switch says; the switch
// decides only what is shown (CrisisCard.forReply).

public enum QuickIdeaDoor {
    /// What arrives at the door.
    public enum Arrival: Sendable, Equatable {
        /// Clear: keep it and send it on.
        case keep(QuickIdea)
        /// Flagged: nothing is kept or sent; this verdict's card shows (and the intent says the crisis reply).
        case care(CareNotice)
        /// No words: nothing to keep.
        case nothing

        public var idea: QuickIdea? { if case .keep(let idea) = self { return idea }; return nil }
    }

    /// The intent's reply for a kept idea.
    public static let savedReply = "Saved your idea."
    /// The intent's reply when there were no words.
    public static let emptyReply = "I didn't catch an idea."

    /// The Watch's door: dictated or typed words, read by the phrase screen before an idea is made of them. `read`: what
    /// the full screen on the Watch said of them, when it read them (no iPhone in reach: WatchLone).
    public static func arrive(_ text: String, at now: Date, id: String = UUID().uuidString, read: CareNotice? = nil) -> Arrival {
        if let read, read.showsCard { return .care(read) }
        if let notice = CrisisBackstop.care(forUserText: text, cardEnabled: true), notice.showsCard { return .care(notice) }
        guard let idea = QuickIdea.make(text, at: now, id: id) else { return .nothing }
        return .keep(idea)
    }

    /// The iPhone's door: an idea from the Watch, with its full screen's verdict (`screened`, nil when clear). The
    /// phrase screen reads it too (an older Watch build sent it unread).
    public static func arrive(_ idea: QuickIdea, care screened: CareNotice?) -> Arrival {
        if let notice = CrisisBackstop.care(forUserText: idea.text, screened: screened, cardEnabled: true), notice.showsCard {
            return .care(notice)
        }
        return idea.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .nothing : .keep(idea)
    }

    /// The card a flagged idea shows, in their country; nil when kept, empty, or the card is off in Settings.
    public static func card(_ arrival: Arrival, settings: AmikaSettings,
                            region: String? = CrisisCountry.deviceRegion()) -> CrisisCard? {
        guard case .care(let notice) = arrival else { return nil }
        return CrisisCard.forReply(notice, settings: settings, region: region)
    }

    /// What the intent says: fixed words only. A flagged idea gets the intent's crisis reply (IntentDoor.crisisReply),
    /// never "Saved".
    public static func spoken(_ arrival: Arrival, settings: AmikaSettings,
                              region: String? = CrisisCountry.deviceRegion()) -> String {
        switch arrival {
        case .keep: return savedReply
        case .nothing: return emptyReply
        case .care: return IntentDoor.crisisReply(card(arrival, settings: settings, region: region))
        }
    }
}

extension QuickIdeaDoor {
    /// The session id of the iPhone's late care line for an idea (an idea has no talk session).
    public static let careSession = "quick-idea"

    /// The iPhone's late care line for idea `id` (LateFlag.watchCare: fixed words, never the idea's, with the card's
    /// care): the Watch takes it for an idea it sent lately (IdeaStore.sentRecently) and shows the card.
    public static func watchCare(id: String, care: CareNotice, timestamp: TimeInterval) -> TalkReplyChunk {
        LateFlag.watchCare(id: id, sessionId: careSession, care: care, timestamp: timestamp, undone: false)
    }

    /// The care of the iPhone's late care line for an idea (`watchCare`), on the Watch: only a late, final, text-only
    /// line in the idea session carries it; anything else (a turn's reply part) gives nil.
    public static func lateCare(_ chunk: TalkReplyChunk) -> CareNotice? {
        guard chunk.lateFlag, chunk.sessionId == careSession, chunk.textIsFinal, chunk.audioChunk == nil else { return nil }
        return chunk.care
    }
}

/// The Bridge held the idea for care (POST /ideas answered 422 with `held_for_care`, bridge/ideas.py): its own crisis
/// screen flagged the words. The relay drops it and shows the card, never only "refused".
public struct IdeaHeldForCare: Error, Equatable, Sendable {
    public init() {}
}

extension IdeaDelivery {
    /// The Bridge's error word for a held idea (bridge/crisis.py HELD_FOR_CARE).
    public static let heldForCareWord = "held_for_care"

    /// True when the Bridge held the idea for care.
    public static func heldForCare(_ error: Error) -> Bool { error is IdeaHeldForCare }

    /// The care a held idea shows: the Bridge names no category, so the self-harm card (as the phrase screen's).
    public static let heldCare = CareNotice(categories: [.selfHarm], sources: ["bridge"])

    /// A 422 whose body says `held_for_care`.
    static func isHeldForCare(status: Int, body: Data) -> Bool {
        guard status == 422, let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return false }
        return object["error"] as? String == heldForCareWord
    }
}
