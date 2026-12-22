import Foundation

// care-after M5 (docs/briefs/care-after.md, the lead's ruling after build 51): the crisis card never waits for her
// reply. On run 50947221124 the person wrote the flagged words, her reply streamed for 48 s, and only then the card
// came, for it was drawn beside her finished line alone. Here a card is held for the TURN from the moment anything
// flags it (the phrase backstop at Send or as the words are heard, the model screen whenever its verdict lands, the
// Bridge's): Chat and Home show it at once, and her line takes it over when it lands, in place.
//
// Plain logic, tested on Linux (TurnCardsTests); PhoneModel and MacModel hold one each.

/// The crisis cards of turns whose line has not landed in Chat yet.
public struct TurnCards: Sendable, Equatable {
    /// One card, up before its line. No words of theirs.
    public struct Early: Sendable, Equatable {
        public let turn: String
        public var care: CareNotice
        public let at: Date
        /// Its message was cancelled in Send's queue: no line will ever take it over (round 42-2: the card stays all
        /// the same, until a later turn has ended).
        var orphan = false

        /// The card's one identity, early and landed, on every screen: SwiftUI moves the same view (no flicker), and
        /// VoiceOver announces it once (CrisisAnnouncer).
        public var key: String { TurnCards.key(turn: turn) }
    }

    public private(set) var early: [Early] = []

    public init() {}

    public static func key(turn: String) -> String { "card-\(turn)" }

    /// Turn `turn` is flagged: its card is up. True the first time only (what is done once: the Watch's care message).
    /// A later verdict on the same turn never takes the card back (TurnVerdicts.stronger).
    @discardableResult
    public mutating func raise(_ turn: String, _ care: CareNotice, at: Date) -> Bool {
        guard care.showsCard else { return false }
        if let i = early.firstIndex(where: { $0.turn == turn }) {
            early[i].care = TurnVerdicts.stronger(early[i].care, care) ?? care
            return false
        }
        early.append(Early(turn: turn, care: care, at: at))
        return true
    }

    public func care(_ turn: String) -> CareNotice? { early.first { $0.turn == turn }?.care }
    public func isUp(_ turn: String) -> Bool { care(turn) != nil }

    /// Its line has the card now, or the turn left nothing to show (Delete All).
    public mutating func remove(_ turn: String) { early.removeAll { $0.turn == turn } }

    /// Its message was cancelled in the queue: the card stays until `settle`.
    public mutating func orphan(_ turn: String) {
        if let i = early.firstIndex(where: { $0.turn == turn }) { early[i].orphan = true }
    }

    /// A turn has ended: a cancelled message's card may go (as ChatQueue.settle).
    public mutating func settle() { early.removeAll(where: \.orphan) }

    /// Delete All.
    public mutating func wipe() { early = [] }

    /// The one early card on screen: the oldest whose turn has no card in Chat yet. `landed`: that turn's line has it.
    public func shown(landed: (String) -> Bool) -> Early? { early.first { !landed($0.turn) } }

    // MARK: Chat's rows

    /// What Chat draws, in order, as ONE list, so the early card and the landed one are the same row.
    public enum Row<Line: Identifiable>: Identifiable where Line.ID: CustomStringConvertible {
        case line(Line)
        /// `key`: the row's identity and VoiceOver's announce key.
        case card(key: String, care: CareNotice)
        /// What follows the lines: her words as they stream, a proposal, the Lite banner.
        case tail

        public var id: String {
            switch self {
            case .line(let line): line.id.description
            case .card(let key, _): key
            case .tail: "chatTail"
            }
        }
    }

    /// The lines, each turn's card after the FIRST of her lines that carries one (one card per turn, whatever number
    /// of its lines do), then the tail, then the early card, last: under her streaming words and never off the screen.
    public static func rows<Line: Identifiable>(_ lines: [Line], early: Early?, turn: (Line) -> String?,
                                                care: (Line) -> CareNotice?) -> [Row<Line>]
    where Line.ID: CustomStringConvertible {
        var rows: [Row<Line>] = [], seen: [String: Int] = [:]
        for line in lines {
            rows.append(.line(line))
            guard let notice = care(line), notice.showsCard else { continue }
            let key = Self.key(turn: turn(line) ?? line.id.description)
            if let i = seen[key] {
                if case .card(_, let first) = rows[i] { rows[i] = .card(key: key, care: TurnVerdicts.stronger(first, notice) ?? notice) }
            } else {
                seen[key] = rows.count
                rows.append(.card(key: key, care: notice))
            }
        }
        rows.append(.tail)
        if let early, seen[early.key] == nil { rows.append(.card(key: early.key, care: early.care)) }
        return rows
    }

    // MARK: The Watch

    /// The Watch's care message for a turn it sent: the card alone, before her first word (the text and her voice
    /// follow under the same id as ever; nothing here is the end of anything).
    public static func watchChunk(id: String, sessionId: String, care: CareNotice, timestamp: TimeInterval) -> TalkReplyChunk {
        var chunk = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: "", textIsFinal: false, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: -1, audioIsFinal: false, avatarState: "idle",
                                   fallback: false, error: "", timestamp: timestamp)
        chunk.care = care
        return chunk
    }

    /// A card sent alone (`watchChunk`) that did not reach the Watch goes again at once, queued (transferUserInfo), under
    /// its own part number. The Watch asks only for parts it knows it misses, and with none come yet it knows of none: a
    /// reply that is slow, or never comes, would leave the wrist with no card. Come twice, the second is a duplicate.
    /// Message E: so does a late flag's line for an older turn (no part number: the ledger keeps the running turn's).
    public static func goesAgain(_ message: WCMessage) -> Bool {
        guard case .talkReply(let chunk) = message else { return false }
        if chunk.lateFlag, chunk.part == nil { return true }
        guard chunk.care?.showsCard == true else { return false }
        return chunk.textChunk.isEmpty && chunk.audioChunk == nil && !chunk.textIsFinal && !chunk.lateFlag && chunk.error.isEmpty
    }

    // MARK: A relaunch mid-reply

    /// Kept from the moment a card is up until the line that carries it is on disk (`Marks`): which turns, and since
    /// when. No words, no category. Delete All sweeps it with every `amika.` key.
    public static let markerKey = "amika.cardsUp"
    /// A marker older than this is not shown: the moment is long over.
    public static let markerKept: TimeInterval = 24 * 3600

    /// The turns whose card a relaunch must find again. A turn goes only once Chat's file holds the line with its card
    /// (`saved`), never when the line lands on screen: the file is written later, and the app may be killed between.
    public struct Marks: Sendable, Equatable {
        struct Mark: Codable, Sendable, Equatable { var turn: String; var at: Date }
        private(set) var kept: [Mark] = []

        public init() {}

        /// After a relaunch: the newest turn whose card was up and is not old; the others are over.
        public init(lost marker: Data?, now: Date) {
            guard let marker, let marks = try? JSONDecoder().decode([Mark].self, from: marker) else { return }
            kept = marks.last { abs(now.timeIntervalSince($0.at)) < markerKept }.map { [$0] } ?? []
        }

        /// The turn whose card is shown again beside LateFlag.lineNothingUndone (unless its own line is there with it).
        public var turn: String? { kept.last?.turn }

        /// The early cards changed. `landed`: a line on screen carries that turn's card. A card that went with no line
        /// (Delete All, a cancelled message) has nothing to keep.
        public mutating func changed(_ cards: TurnCards, landed: (String) -> Bool) {
            let up = cards.early.filter { !landed($0.turn) }
            kept.removeAll { mark in !up.contains { $0.turn == mark.turn } && !landed(mark.turn) }
            for card in up where !kept.contains(where: { $0.turn == card.turn }) { kept.append(Mark(turn: card.turn, at: card.at)) }
        }

        /// Chat's file now holds the lines of these turns, their cards with them.
        public mutating func saved(_ turns: Set<String>) { kept.removeAll { turns.contains($0.turn) } }

        /// What to keep now; nil: nothing.
        public var data: Data? { kept.isEmpty ? nil : try? JSONEncoder().encode(kept) }
    }

    /// The care of a card shown again after a relaunch: what flagged it was not kept.
    public static let lostCare = CareNotice(categories: [.distress], sources: ["phrase"])
}
