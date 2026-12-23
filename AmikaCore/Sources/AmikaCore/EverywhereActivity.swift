import Foundation

// Everywhere step 3: the Dynamic Island and the Live Activity while she is doing something for them. ONE activity at
// a time: her own (`HerActivityContent`) shows the most pressing thing she is doing; a firm reminder's countdown
// (ReminderCountdownAttributes, remind-me) is the "reminder about to ring" and wins over hers, which ends while it is
// up. It ends on its own when the thing ends, and at once when the turn that started it is flagged by the crisis
// screen, late or not (R-2200). Never words: a timer's name, a place's name or a reply's text never reach it.

/// What she can be doing for them, most pressing first.
public enum HerDoingKind: String, Codable, Sendable, CaseIterable, Comparable {
    /// Writing her answer to their turn.
    case thinking
    /// A timer she set runs.
    case timer
    /// A place reminder she set is watching for the place.
    case placeArmed
    /// Her mind is downloading.
    case mindDownload
    /// Helper jobs run on the Mac.
    case working
    /// Things wait for their answer (approvals, needs-you): counts only.
    case needsYou

    /// Its place in the order above, written out (no lookup that could fail; lint_crash).
    public var rank: Int {
        switch self {
        case .thinking: 0
        case .timer: 1
        case .placeArmed: 2
        case .mindDownload: 3
        case .working: 4
        case .needsYou: 5
        }
    }

    public static func < (a: Self, b: Self) -> Bool { a.rank < b.rank }
}

public struct HerDoing: Sendable, Equatable {
    public var kind: HerDoingKind
    /// The turn it belongs to (thinking), for the crisis rule.
    public var turnId: String?
    /// When it ends on its own (a timer's ring); nil: when the app says so.
    public var endsAt: Date?
    /// 0...1 for her mind's download.
    public var progress: Double?
    /// Helper jobs running.
    public var count: Int

    public init(kind: HerDoingKind, turnId: String? = nil, endsAt: Date? = nil, progress: Double? = nil, count: Int = 0) {
        (self.kind, self.turnId, self.endsAt, self.progress, self.count) = (kind, turnId, endsAt, progress, count)
    }
}

/// The activity's content (ActivityKit ContentState). Short status only.
public struct HerActivityContent: Codable, Sendable, Hashable {
    public var kind: HerDoingKind
    public var face: PetState
    /// "Thinking…", "Timer", "Watching for a place", "Her mind: 42%", "2 jobs running", "1 waits for you".
    public var line: String
    public var endsAt: Date?
    public var progress: Double?
    public var turnId: String?
    /// Care holds (AliveCareSource, any flag's): her calm picture. nil: no. The extension cannot ask, so it is told.
    public var care: Bool?
    /// Her art pack's version, so a new look redraws an activity already up. Nothing in the views reads it.
    public var look: String?

    public init(_ doing: HerDoing, care: Bool = false, look: String? = nil) {
        self.care = care ? true : nil
        self.look = look
        kind = doing.kind
        turnId = doing.turnId
        endsAt = doing.endsAt
        progress = doing.progress.map { min(1, max(0, $0)) }
        switch doing.kind {
        case .thinking: face = .thinking; line = "Thinking…"
        case .timer: face = .waitingForYou; line = "Timer"
        case .placeArmed: face = .listening; line = "Watching for a place"
        case .mindDownload:
            face = .working
            line = "Her mind: \(Int(((progress ?? 0) * 100).rounded(.down)))%"
        case .working: face = .working; line = doing.count == 1 ? "1 job running" : "\(max(doing.count, 0)) jobs running"
        case .needsYou: face = .waitingForYou; line = doing.count == 1 ? "1 waits for you" : "\(max(doing.count, 0)) wait for you"
        }
    }
}

/// review-57 M2: her timer and place doings as the app reads them, each carrying the turn that booked it, so a late
/// flag on that turn (D-67002's one path: PhoneHands.undo flags it before it cancels) ends the activity at once.
public enum HerActivitySources {
    /// The soonest timer still to ring, with its turn.
    public static func timer(_ pending: [(fireAt: TimeInterval, turnId: String?)], now: Date) -> HerDoing? {
        guard let soonest = pending.filter({ $0.fireAt > now.timeIntervalSince1970 }).min(by: { $0.fireAt < $1.fireAt }) else { return nil }
        return HerDoing(kind: .timer, turnId: soonest.turnId, endsAt: Date(timeIntervalSince1970: soonest.fireAt))
    }

    /// Her place watches: one turn's when every watch is that turn's; no one turn's when they are of several (a flag
    /// on one takes its watch back and the others stay); none when nothing is watched.
    public static func placeArmed(turnIds: [String?]) -> HerDoing? {
        guard let first = turnIds.first else { return nil }
        return HerDoing(kind: .placeArmed, turnId: turnIds.allSatisfy { $0 == first } ? first : nil)
    }
}

public enum HerActivityPlan {
    public enum Action: Sendable, Equatable {
        case start(HerActivityContent)
        case update(HerActivityContent)
        /// `immediately`: a crisis flag ends it at once (no lingering on the Lock Screen).
        case end(immediately: Bool)
        case nothing
    }

    /// The one thing to show: the most pressing doing that has not ended by `now`.
    public static func pick(_ doings: [HerDoing], now: Date) -> HerDoing? {
        doings.filter { d in d.endsAt.map { $0 > now } ?? true }.min { ($0.kind, $0.endsAt ?? .distantFuture) < ($1.kind, $1.endsAt ?? .distantFuture) }
    }

    /// The next step for her activity. `countdownLive`: a firm reminder's countdown is up (it wins: one at a time).
    /// `flaggedTurns`: turns the crisis screen flagged (late or not); an activity one of them started ends at once,
    /// and none of them starts one again.
    public static func next(active: HerActivityContent?, doings: [HerDoing], countdownLive: Bool,
                            flaggedTurns: Set<String>, care: Bool = false, look: String? = nil, now: Date) -> Action {
        if let active, let turn = active.turnId, flaggedTurns.contains(turn) { return .end(immediately: true) }
        let allowed = doings.filter { d in d.turnId.map { !flaggedTurns.contains($0) } ?? true }
        guard !countdownLive, let top = pick(allowed, now: now) else { return active == nil ? .nothing : .end(immediately: false) }
        let content = HerActivityContent(top, care: care, look: look)
        guard let active else { return .start(content) }
        return active == content ? .nothing : .update(content)
    }
}
