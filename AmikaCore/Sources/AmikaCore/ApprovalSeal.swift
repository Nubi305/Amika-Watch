import Foundation

// watch-link step 2 (docs/briefs/watch-link.md): an approval covers only what it showed. Idea from mochi-for-watch
// (Apache-2.0, vbshuliar): the booking request authorizes the action for that exact confirmed slot. No code of it is
// used (R-017). The Watch seals the card it showed (a hash of its exact content) into its decision; the iPhone fetches
// the approval again and decides only when the seal still matches. Anything changed (the slot, the amount, the
// recipient, the words) voids the old approval: the iPhone answers `card_changed` and the Watch shows the new card.

/// What a card shows the user, field by field. `words` is the text as shown (title and detail); the structured fields
/// are what a card names apart from its words, so a change in one of them voids the seal even with the same words.
public struct CardContent: Sendable, Equatable {
    public var kind: String
    /// What the decision acts on (an approval's id).
    public var target: String
    /// When it happens, as shown ("Fri 3:00 PM"), or nil.
    public var slot: String?
    /// How much, as shown ("$20.00"), or nil.
    public var amount: String?
    /// Who it goes to (an address, a person, a helper), or nil.
    public var recipient: String?
    public var words: String

    public init(kind: String, target: String, slot: String? = nil, amount: String? = nil, recipient: String? = nil,
                words: String) {
        self.kind = kind
        self.target = target
        self.slot = slot
        self.amount = amount
        self.recipient = recipient
        self.words = words
    }
}

public enum ApprovalSeal {
    /// The ActionResult error when the card changed since the user saw it: not decided, a new card is needed.
    public static let cardChanged = "card_changed"
    /// What the Watch says then.
    public static let changedNote = "Changed since you saw it - look again"

    /// SHA-256 over every field, each written with its length, so no two contents share a seal by moving text
    /// between fields; an absent field differs from an empty one. 64 hex digits.
    public static func seal(_ c: CardContent) -> String {
        var bytes: [UInt8] = Array("amika-card-seal-1".utf8)
        for field in [c.kind, c.target, c.slot, c.amount, c.recipient, c.words] as [String?] {
            guard let field else {
                bytes.append(0)
                continue
            }
            let utf8 = Array(field.utf8)
            bytes.append(1)
            withUnsafeBytes(of: UInt64(utf8.count).bigEndian) { bytes.append(contentsOf: $0) }
            bytes.append(contentsOf: utf8)
        }
        return MemorySHA256.hex(MemorySHA256.digest(bytes))
    }

    /// An approval's card as the Watch shows it: its title and detail, who it goes to (the helper, its job) and how
    /// risky; when it expires. The time it was made is not shown, so it is not sealed.
    public static func content(of a: Approval) -> CardContent {
        let recipient = [a.server, a.job].compactMap { $0 }.joined(separator: "/")
        return CardContent(kind: "approval:\(a.source.rawValue):\(a.risk.rawValue)", target: a.id, slot: a.expiresAt,
                           recipient: recipient.isEmpty ? nil : recipient, words: "\(a.title)\n\(a.detail)")
    }

    public static func seal(_ a: Approval) -> String { seal(content(of: a)) }

    public enum Check: Sendable, Equatable {
        /// The card is what the user saw: decide.
        case matches
        /// Something changed: do not decide (the Watch shows the new card).
        case changed
        /// The iPhone no longer has the approval (decided elsewhere, expired): do not decide, and say it is already
        /// handled (watch-link step 8, review-60 SHOULD: not "changed since you saw it").
        case gone
        /// An older Watch app sent no seal: decided as before (the iPhone cannot tell).
        case unsealed
        /// watch-link step 9 (review-60 re-check MUST 2): the approval is not in the list and the list could not be
        /// read just now (the Bridge unreachable): not decided, not "already handled"; the user may decide again.
        case unchecked
    }

    /// The iPhone's check, against the approval as it is now (nil when it no longer has it).
    /// `listRead`: the iPhone's list was read just now (false when its refresh failed): only then is a missing
    /// approval gone.
    public static func check(seal: String?, current: Approval?, listRead: Bool = true) -> Check {
        guard let seal, !seal.isEmpty else { return .unsealed }
        guard let current else { return listRead ? .gone : .unchecked }
        return Self.seal(current) == seal ? .matches : .changed
    }
}

/// The Watch's card while a new list comes: the approval on screen changed (same id, other content), so a hold in
/// progress is void and the new card shows from the start; or it is gone (decided elsewhere, expired).
extension ApprovalSeal {
    /// The error the iPhone answers a decision on a gone approval with: the Watch reads it as already handled
    /// (ActionResult.alreadyHandled) and drops the card.
    public static let goneError = "unknown_approval"
    /// The error for `.unchecked`: not landed (ActionResult.decisionLanded is false), so the card opens again.
    public static let uncheckedError = "couldnt_check"
    public static let uncheckedNote = "Couldn't check it on iPhone - not decided, try again"
}

public enum CardAfterPush: Sendable, Equatable {
    case same
    case changed(Approval)
    case gone

    public static func of(shown: Approval, open: [Approval]) -> CardAfterPush {
        guard let now = open.first(where: { $0.id == shown.id }) else { return .gone }
        return ApprovalSeal.seal(now) == ApprovalSeal.seal(shown) ? .same : .changed(now)
    }
}
