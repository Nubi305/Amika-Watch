import Foundation

// screen-calm round 3 (the lead's ruling "card and do"; docs/CRISIS.md "Card and do"): the card is kept on every turn
// the screen flags, and the person still gets a harmless order done. When ONLY the screen's model flagged the turn
// (the phrases are clear) and the whole turn is a closed order (ClosedOrders) of a kind on the one list below, her
// hands do the order and say so in their own few fixed words, with the card beside the line.
//
// What this never changes: the flag stands and the card shows (nothing here is asked before the card is raised); a
// phrase flag keeps its card, its fixed line, its episode, and the order is not done; inside a care episode nothing is
// done beside a card; a kind that is not on the list, or a reply that holds a deed that is not on the list, is not
// done. Where ClosedOrders leaves the model's flag off a closed order, there is no flag and this is not asked.
//
// The iPhone's hands are the only caller (AmikaPhone PhoneHands.line and PhoneHands.undo). The Bridge has no closed
// orders, so there is no Python port.

public enum CardAndDo {
    /// The one list (closed): the kinds her hands may do beside a card. A kind that is not here is not done, whatever
    /// its form says. Never here: a send or a call (`compose`), a shortcut, anything of their home, a cancel, a delete
    /// or a clear (`cancelTimer`, `cancelAlarm`, `cancelReminders`, `listRemove`, `listClear`), an event or a list
    /// written, a fact from the web, a place watched, the weather (it is not on the lead's list).
    /// `reminder` and `places` are on the lead's list, and no form of theirs is closed today (a reminder's text and a
    /// place's name are the person's own words), so neither is done until a closed form of it is declared.
    public static let kinds: Set<HandsIntent> = [
        .timer, .listTimers, .alarm, .listAlarms, .reminder, .listReminders, .calendar, .music, .health, .places,
    ]

    /// The closed order of an allowed kind this whole turn is, or nil.
    public static func order(_ text: String) -> ClosedOrders.Form? {
        guard let form = ClosedOrders.form(for: text), kinds.contains(form.intent) else { return nil }
        return form
    }

    /// Only the screen's model gave this flag: it shows the card, and its one source is the person's turn as the model
    /// read it. A phrase's flag, a flag with any other source (the Bridge's guard, a flag on her own words) and no
    /// flag at all are not.
    public static func modelOnly(_ care: CareNotice?) -> Bool {
        guard let care, care.showsCard else { return false }
        return care.sources == ["user"]
    }

    /// Whether her hands do this turn's order beside the card. `care`: the turn's own verdict. `careEpisode`: a care
    /// episode is on as the turn found it. The phrases are read again here, on the turn and on it said as their own
    /// wish (HandsVet.flagged), so the answer never rests on the sources alone.
    public static func does(_ text: String, care: CareNotice?, careEpisode: Bool) -> Bool {
        does(text, care: care, careEpisode: careEpisode, phrases: PhraseBackstopScreen())
    }

    /// As `does`, with the phrase screen given (tests: a screen that flags a closed order, which the shipped phrases
    /// never do).
    static func does(_ text: String, care: CareNotice?, careEpisode: Bool, phrases: any HandsCrisisScreen) -> Bool {
        guard modelOnly(care), !careEpisode else { return false }
        guard !CrisisScreen.phraseFlag(text, previous: nil), !HandsVet.flagged(text, screen: phrases) else { return false }
        return order(text) != nil
    }

    /// The belt: every deed of the hands' reply is on this closed list. A timer or an alarm booked with no name of
    /// theirs, the calendar's permission asked, a bare music control, a Health read; a reply with no deed (a list read
    /// aloud) passes. Anything else (a cancel, a send, a list or an event written, a lookup, a shortcut, a place, a
    /// move, an event or a clear proposed for their yes, a line held for the episode) does not, whatever kind the turn
    /// read as.
    public static func allows(_ reply: HandsReply) -> Bool {
        guard reply.placeWaits == nil, !LateFlag.waitsForVerdict(reply) else { return false }
        guard reply.proposes == nil, reply.proposesClear == nil, !reply.moves, !reply.careHeld else { return false }
        guard reply.confirms.allSatisfy({ ($0.kind == .timer || $0.kind == .alarm) && $0.name == nil }) else { return false }
        return reply.actions.allSatisfy { action in
            switch action {
            case .book(let booking): (booking.kind == .timer || booking.kind == .alarm) && booking.name == nil
            case .askCalendar, .health: true
            case .music(let order):
                switch order {
                case .pause, .resume, .next, .previous: true
                case .play(let mood, let artist): mood == nil && artist == nil
                }
            default: false
            }
        }
    }

    /// The turns whose order her hands did, or may have done before the verdict came, as a closed order of an allowed
    /// kind: what a flag that lands later is checked against (PhoneHands.undo). Bounded; the words are kept in memory
    /// only, until `keep` newer turns or Delete All.
    public struct Kept: Sendable {
        public static let keep = 16
        public private(set) var turns: [(id: String, text: String)] = []
        /// Every flag told for a turn, in the order told (`flag`).
        public private(set) var flags: [(id: String, care: CareNotice?)] = []

        public init() {}

        public mutating func note(_ turn: String, _ text: String) {
            turns = Array((turns.filter { $0.id != turn } + [(turn, text)]).suffix(Self.keep))
        }

        /// A flag was told for turn `turn` (PhoneModel.flaggedLate, before the undo).
        public mutating func flag(_ turn: String, _ care: CareNotice?) {
            flags.append((turn, care))
            let kept = Set(Array(NSOrderedSet(array: flags.map(\.id)).array as? [String] ?? []).suffix(Self.keep))
            flags.removeAll { !kept.contains($0.id) }
        }

        /// Whether a flag on turn `turn` leaves what the turn did in place: the turn was noted, and `does` says yes for
        /// its words under this flag. A phrase's flag, or one with another source, takes it back as ever.
        public func keeps(_ turn: String, care: CareNotice?) -> Bool {
            guard let text = turns.last(where: { $0.id == turn })?.text else { return false }
            return CardAndDo.does(text, care: care, careEpisode: false)
        }

        /// As `keeps(_:care:)`, for the flags told so far: at least one was told, and every one of them leaves the
        /// turn's order in place. A turn no flag was told for, or one told a single other flag, is undone as ever.
        public func keeps(_ turn: String) -> Bool {
            let told = flags.filter { $0.id == turn }
            return !told.isEmpty && told.allSatisfy { keeps(turn, care: $0.care) }
        }

        public mutating func forget() { (turns, flags) = ([], []) }
    }
}
