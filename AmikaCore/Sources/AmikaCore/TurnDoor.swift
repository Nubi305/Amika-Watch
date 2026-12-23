import Foundation

/// The iPhone's one door for a turn (PhoneModel `turn(text:pcm:source:onVerdict:)`): the Talk button, Send and App
/// Intents (ways-in) go through the same steps (crisis screen, hands, her mind, care rules); this is the part that
/// hands back, for that one turn, its crisis verdict as soon as the screen has run, then her line as it went to Chat
/// and what kind of turn it was.
public enum TurnDoor {
    /// Where a turn came from (the log and the tests tell callers apart by it). Only the caller differs: every source
    /// takes the same steps. `reply`: his answer to a line she said first (speaks-first's notification Reply).
    public enum Source: String, Sendable, CaseIterable {
        case talk, typed, wake, watch, intent, reply

        /// How a turn from here counts for the care after a hard moment (the lead's rulings on R-27805). No turn, from
        /// anywhere, cancels or shortens the check-in before it rang; a flag counts from everywhere.
        public enum Care: Sendable, Equatable {
            /// Their words to her on the iPhone, or the Reply on her line: a clear one lifts the hold at any time, and
            /// any one after the check-in rang answers it.
            case answers
            /// The Watch: the same, but only for words SAID after the check-in rang, however late they arrive; before
            /// that it leaves everything as it is.
            case answersOnceRung
            /// Siri and Shortcuts: never.
            case never
        }

        public var care: Care {
            switch self {
            case .talk, .typed, .wake, .reply: .answers
            case .watch: .answersOnceRung
            case .intent: .never
            }
        }
    }

    /// The turn's crisis screen, as the care holds read it (crisis-reach's definition, reviewer round 32-2): `flagged`
    /// when a card shows; `clear` only when no card shows AND the model screen is on AND it read these words in time;
    /// `unknown` for everything else (a screen that did not finish, the phrase screen alone because the model file is
    /// missing, not pinned or failed, or words the phrase backstop read alone). speaks-first lifts its care hold on
    /// clear, so a clear the model did not give is a care fault.
    public enum Screened: Sendable, Equatable {
        case flagged(CareNotice)
        case clear
        case unknown

        /// `screen`: the screen's own verdict (`.some(nil)`: it ran and flagged nothing), or nil when it did not finish
        /// in time (or could not run); `modelRead`: the model screen was on and read these very words (not the phrase
        /// screen standing in for it); `backstop`: the phrase backstop on his words.
        public static func of(screen: CareNotice??, modelRead: Bool, backstop: CareNotice?) -> Screened {
            if case .some(let care) = screen {
                if let care, care.showsCard { return .flagged(care) }
                if let backstop, backstop.showsCard { return .flagged(backstop) }
                return modelRead ? .clear : .unknown
            }
            if let backstop, backstop.showsCard { return .flagged(backstop) }
            return .unknown
        }

        /// From a line's care alone (a spoken turn, screened inside the turn): a card is flagged, anything else unknown.
        public static func of(line care: CareNotice?) -> Screened {
            if let care, care.showsCard { return .flagged(care) }
            return .unknown
        }

        public var flagged: Bool { if case .flagged = self { true } else { false } }
        public var care: CareNotice? { if case .flagged(let care) = self { care } else { nil } }
    }

    /// What answered the turn. `kept`: a plain turn (her mind, Lite or the Mac answered and it was filed); `hands`: her
    /// hands took it (booked, not booked, refused, or a question back: PhoneHands does not yet say which); `macAway`: MacAway's fixed line (alone or before hers);
    /// `fallback`: an error or fallback line, and any turn nothing marked (a caller never says "Got it." on a guess).
    public enum Kind: String, Sendable, CaseIterable {
        case kept, hands, macAway = "mac_away", fallback
    }

    /// The kind of a turn the iPhone answered on `path` (PhoneTurnRoute), as strict as the Mac's path (round 32-7): a
    /// plain turn is `kept` only when her reply finished (not cut by Stop, not broken off after its first words, not a
    /// fallback) and, on her own mind's path, her session kept it. Anything less is `fallback`.
    public static func kind(_ path: PhoneTurnRoute.Path, finished: Bool, keptByHer: Bool) -> Kind {
        switch path {
        case .hands: .hands
        case .macAwayLine, .macAwayWithHer: .macAway
        case .her: finished && keptByHer ? .kept : .fallback
        case .lite, .mac: finished ? .kept : .fallback
        }
    }

    /// What the door takes (round 32-8): his typed words (not blank) or his recording (not empty), never both and
    /// never neither. Anything else returns nil at once and files nothing.
    public static func accepts(text: String?, pcm: Data?) -> Bool {
        switch (text, pcm) {
        case (let text?, nil): !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case (nil, let pcm?): !pcm.isEmpty
        default: false
        }
    }

    /// One pass of the door's wait for the turn before it (round 32-1, 32-3, 32-4): `go` once nothing is busy (a turn
    /// of the iPhone's, a stream, a Watch turn), `giveUp` when the caller was cancelled (an App Intent past its time)
    /// or `queueWait` has passed, else `wait`.
    public enum WaitStep: Sendable, Equatable { case go, wait, giveUp }

    /// Turns that hold the door while they run (the Watch's, round 32-4), by id. `end` on every exit; `clear` at Delete
    /// All (an `end` after it is harmless); a hold older than `limit` is not waited on, so a turn that hung on an await
    /// can never hold the door for good.
    public struct Holds: Sendable {
        /// Longer than any Watch turn runs (her longest reply streamed and spoken), far past the Watch's own 30 s wait.
        public static let limit: TimeInterval = 300
        private var started: [String: Date] = [:]

        public init() {}
        public mutating func begin(_ id: String, now: Date) { started[id] = now }
        public mutating func end(_ id: String) { started[id] = nil }
        public mutating func clear() { started = [:] }
        public func busy(now: Date) -> Bool { started.values.contains { now.timeIntervalSince($0) < Self.limit } }
        public var count: Int { started.count }
    }

    public static func waitStep(busy: Bool, cancelled: Bool, now: Date, givesUp: Date) -> WaitStep {
        if cancelled { return .giveUp }
        if !busy { return .go }
        return now < givesUp ? .wait : .giveUp
    }

    /// Her last line in Chat for turn `id` (lines of other turns, speaks-first or the hands' own, are not it). Nil when
    /// she said nothing for it, or Delete All emptied Chat during the turn.
    public static func reply<Line>(_ lines: [Line], turn id: String, turnId: (Line) -> String?,
                                   hers: (Line) -> Bool) -> Line? {
        lines.last { turnId($0) == id && hers($0) }
    }

    /// His words for turn `id` as they went to Chat (typed, or what speech to text heard), for a screen at the turn's
    /// end when none ran on them. Nil when no line of his carries the turn.
    public static func said<Line>(_ lines: [Line], turn id: String, turnId: (Line) -> String?, hers: (Line) -> Bool,
                                  text: (Line) -> String) -> String? {
        lines.last { turnId($0) == id && !hers($0) }.map(text)
    }
}

extension TurnDoor {
    /// How long the door waits for the turn before it (a turn running or a streamed turn) before it gives up: it then
    /// returns nil and tells nothing, for its turn never began. 30 s, as long as the Watch waits for an answer
    /// (Moments.watchWait); an App Intent's caller says it could not reach her.
    public static let queueWait: TimeInterval = 30

    /// How long a screen that was told `unknown` is still waited for, for its late tell (then the turn is closed
    /// with nothing more). As long as the door waits for a turn before it.
    public static let lateWait: TimeInterval = queueWait

    /// Every person's turn tells its crisis screen (PhoneModel `onScreened`; speaks-first's care hold): the Watch's
    /// turns, the iPhone's own and the door's callers alike. `begin` when the turn starts, `tell` as soon as a screen
    /// ran, `end` when the turn is over: a turn nothing told is told then, from its line's care.
    ///
    /// At most two tells per turn: the first, and a second only after an `unknown` (a screen that did not finish in
    /// time), once the screen really ends, flagged or clear (`late`). Nothing ever follows flagged or clear. A turn
    /// told `unknown` whose screen still runs (`awaitLate`) stays open after `end` until `late` closes it.
    public struct Reports: Sendable {
        public struct Tell: Sendable, Equatable {
            public let source: Source
            public let result: Screened
            /// The turn's first tell (the door's own caller gets only this one; the global hook gets both).
            public let first: Bool
        }

        private struct Entry: Sendable {
            let source: Source
            var told: Screened?
            var ended = false
            var awaitingLate = false
        }

        private var open: [String: Entry] = [:]
        /// The last turns told flagged, closed ones too: a very late flag is told once.
        private var flagged: [String] = []

        public init() {}

        private mutating func noteFlag(_ id: String, _ result: Screened) {
            if case .flagged = result { flagged = Array((flagged + [id]).suffix(100)) }
        }

        public mutating func begin(_ id: String, _ source: Source) {
            if open[id] == nil { open[id] = Entry(source: source) }
        }

        /// Round 38-1: his words read by the phrase backstop before the turn waits its place in the queue, whatever the
        /// source. A flag is told at once (the turn's first tell: the door's caller shows the card, an intent says the
        /// fixed crisis reply), whatever later happens to the queued turn (dropped after queueWait, or its caller
        /// cancelled); nothing else is told here, so an ordinary line waits for its turn's own screen as before.
        /// Round 42-4: `cardEnabled` is the user's Crisis card switch, as every other read of the phrase backstop
        /// (CrisisBackstop.care, MacCare.atOnce): with it off, nothing is told early and the turn's own screen
        /// runs as before.
        /// `carried` (crisis-late, the lead's ruling on a flagged intent): the verdict an intent's own pre-check made on
        /// these words; the turn is flagged from the start, whatever the phrase backstop reads. As every early tell, only
        /// with the card on (with it off the turn's own screen still gives the carried verdict: TurnVerdicts.carry).
        public mutating func beforeQueue(_ id: String, _ source: Source, text: String?, cardEnabled: Bool,
                                         carried: CareNotice? = nil) -> Tell? {
            let flag = cardEnabled && carried?.showsCard == true ? carried : CrisisBackstop.care(forUserText: text, cardEnabled: cardEnabled)
            guard let care = flag, care.showsCard else { return nil }
            begin(id, source)
            return tell(id, .flagged(care))
        }

        /// The queued turn never began (given up, or its caller cancelled): it is closed with nothing more told.
        public mutating func dropped(_ id: String) {
            open[id] = nil
        }

        /// What to tell for turn `id` now, or nil: told flagged or clear already, a second unknown, or not open.
        public mutating func tell(_ id: String, _ result: Screened) -> Tell? {
            guard var entry = open[id] else { return nil }
            switch entry.told {
            case nil:
                noteFlag(id, result)
                entry.told = result
                open[id] = entry
                return Tell(source: entry.source, result: result, first: true)
            case .unknown?:
                guard result != .unknown else { return nil }
                noteFlag(id, result)
                entry.told = result
                entry.awaitingLate = false
                open[id] = entry
                if entry.ended { open[id] = nil }
                return Tell(source: entry.source, result: result, first: false)
            default:
                return nil
            }
        }

        /// Turn `id` was told unknown and its screen still runs: keep it open past `end` for `late`. False (nothing
        /// waits) when the turn is closed or its tell was not unknown.
        @discardableResult
        public mutating func awaitLate(_ id: String) -> Bool {
            guard var entry = open[id], entry.told == .unknown else { return false }
            entry.awaitingLate = true
            open[id] = entry
            return true
        }

        /// Whether turn `id` was told anything yet (a closed turn counts as told).
        public func told(_ id: String) -> Bool { open[id].map { $0.told != nil } ?? true }

        /// The screen of turn `id` really ended (`result` nil: it never did, given up): the second tell when the
        /// first was unknown, and the turn is closed once it has ended.
        public mutating func late(_ id: String, _ result: Screened?) -> Tell? {
            let told = result.flatMap { tell(id, $0) }
            if var entry = open[id] {
                entry.awaitingLate = false
                open[id] = entry
                if entry.ended { open[id] = nil }
            }
            return told
        }

        /// The care turn `id` was told flagged with, by any tell (its own screen's, or the one as it entered a queue),
        /// while the door holds it: a Stop before her reply brings the card with it (R-022).
        public func flaggedCare(_ id: String) -> CareNotice? {
            if case .flagged(let care)? = open[id]?.told { care } else { nil }
        }

        /// Whose turn `id` is while the door holds it.
        public func source(_ id: String) -> Source? { open[id]?.source }

        /// Whose turn `id` is while its late verdict is still waited for, else nil (closed, or told already).
        public func waitsLate(_ id: String) -> Source? {
            guard let entry = open[id], entry.awaitingLate, entry.told == .unknown else { return nil }
            return entry.source
        }

        /// review-62 MUST 3: a screen ended after its wait was given up (the late wait, or a hands wait, whose words may
        /// be an order composed from an earlier turn, so the turn itself may have been told clear), when the turn may be
        /// closed. A flag is told all the same (its card, its undo, the holds), once; nothing else is worth telling by
        /// then. `source`: read before the wait was given up.
        public mutating func veryLate(_ id: String, _ source: Source, _ care: CareNotice?) -> Tell? {
            guard let care, care.showsCard, !flagged.contains(id) else { return nil }
            if let told = tell(id, .flagged(care)) { return told }
            noteFlag(id, .flagged(care))
            open[id]?.told = .flagged(care)
            return Tell(source: source, result: .flagged(care), first: false)
        }

        /// Turn `id` is over: its tell from the line's care when nothing told it (or a card on its line after an
        /// unknown), and it is closed unless a late verdict is still coming.
        public mutating func end(_ id: String, line care: CareNotice?) -> Tell? {
            let told = tell(id, .of(line: care))
            guard var entry = open[id] else { return told }
            entry.ended = true
            open[id] = entry
            if !entry.awaitingLate { open[id] = nil }
            return told
        }

        public var openCount: Int { open.count }

        /// Whether the door still holds turn `id` (begun or queued, not yet closed): ways-in's crisis sheet (round
        /// 42-3) reads a closed flagged turn with no card on screen as dropped.
        public func isOpen(_ id: String) -> Bool { open[id] != nil }
    }
}
