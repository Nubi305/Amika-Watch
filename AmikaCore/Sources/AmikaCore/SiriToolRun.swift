import Foundation

// ways-in take 4 (docs/research/TAKE_SHEETS_2026-12.md): what each of her App Intents' perform() does, here in
// AmikaCore, so a plain `swift test` covers every tool's value checks in seconds, with no simulator and no UI test.
// The app's perform() is one line: its parameters as a SiriTool, then PhoneIntentDoor.perform, which hands this its
// turn door, its crisis card, its navigator and the system's continueInForeground (SiriToolRunTests checks each
// perform() calls it with its own parameters). What stays in the app: the App Intents metadata (titles, phrases, the
// timer's range literal, which SiriToolsTests pins to the door's), the snippet card's view, and Spotlight.
// NOT MEASURED here: which tool Siri chooses and the values it fills on a real iPhone (docs/LAB.md, ways-in).

/// One of her App Intents with the values Siri, Shortcuts or the Action Button filled, before any of them is trusted.
public enum SiriTool: Sendable, Equatable {
    case ask(question: String)
    case tell(thought: String)
    case remember(fact: String)
    case addToList(item: String, list: String?)
    case whatsNext
    case addReminder(what: String, when: String)
    case setTimer(minutes: Int)
    /// "Remind me about this again": the reminder Siri named, by its id only (never the title it saw).
    case remindAgain(reminderId: String, when: String)

    /// The route through IntentDoor.
    public var kind: AmikaIntentKind {
        switch self {
        case .ask: .ask
        case .tell: .tell
        case .remember: .remember
        case .addToList: .listAdd
        case .whatsNext: .whatsNext
        case .addReminder, .remindAgain: .reminder
        case .setTimer: .timer
        }
    }

    /// The App Intent type whose perform() runs it.
    public var intentType: String {
        switch self {
        case .ask: "AskAmikaIntent"
        case .tell: "TellAmikaIntent"
        case .remember: "RememberAmikaIntent"
        case .addToList: "AddToAmikaListIntent"
        case .whatsNext: "WhatsNextAmikaIntent"
        case .addReminder: "AddReminderIntent"
        case .setTimer: "SetTimerIntent"
        case .remindAgain: "RemindAgainIntent"
        }
    }
}

public enum SiriToolRun {
    /// Said when the reminder Siri named is no longer in her list (it rang, or was cancelled).
    public static let reminderGone = "That reminder isn't in Amika's list any more."

    /// The reminder with this id, still waiting in her ledger: never a timer or an alarm with that id, never one that
    /// rang or was cancelled (those leave the ledger).
    public static func reminder(_ id: String, in ledger: [HandsBooking]) -> HandsBooking? {
        ledger.first { $0.id == id && $0.kind == .reminder }
    }

    /// Her reminders still waiting, soonest first (Siri's suggestions and Spotlight's copy).
    /// `now`: one that has rung (its time passed) is no longer waiting (re-review SHOULD 9: it leaves Spotlight).
    public static func upcoming(_ ledger: [HandsBooking], now: TimeInterval? = nil) -> [HandsBooking] {
        ledger.filter { booking in booking.kind == .reminder && (now.map { booking.fireAt > $0 } ?? true) }.sorted { $0.fireAt < $1.fireAt }
    }

    /// The door's arguments for a tool, or the answer when it never reaches the door (a reminder no longer held).
    /// Remind again books the reminder's own words, from the ledger; one she set with no words of theirs asks what.
    enum Request: Equatable {
        case door(words: String?, list: String?, when: String?)
        case answered(IntentAnswer)
    }

    static func request(_ tool: SiriTool, ledger: [HandsBooking]) -> Request {
        switch tool {
        case .ask(let words), .tell(let words), .remember(let words): return .door(words: words, list: nil, when: nil)
        case .addToList(let item, let list): return .door(words: item, list: list, when: nil)
        case .whatsNext: return .door(words: nil, list: nil, when: nil)
        case .addReminder(let what, let when): return .door(words: what, list: nil, when: when)
        case .setTimer(let minutes): return .door(words: String(minutes), list: nil, when: nil)  // plan reads the number again
        case .remindAgain(let id, let when):
            guard let booking = reminder(id, in: ledger) else {
                return .answered(IntentAnswer(spoken: reminderGone, open: nil, flagged: false))
            }
            return .door(words: booking.text == HandsReminder.defaultText ? "" : booking.text, list: nil, when: when)
        }
    }

    /// A tool's whole perform(): its values read again (IntentDoor.plan), one turn through the one door (never
    /// retried), the answer shown where it belongs (`show`: the tab, or this turn's crisis card), the app brought to
    /// the front only when the answer asks (IntentAnswer.foreground: never on a flagged turn), and the spoken line
    /// made true about whether it opened. `ledger`: her bookings, for Remind again. Runs on its caller's executor.
    nonisolated(nonsending)
    public static func perform(_ tool: SiriTool, ledger: [HandsBooking] = [],
                               door: (String) async -> IntentTurnStart?, card: (CareNotice) -> CrisisCard?,
                               screen: (@Sendable (String) async -> CareNotice?)? = nil,
                               within: TimeInterval = LateFlag.verdictBound,
                               flaggedDoor: ((_ said: String, _ care: CareNotice) -> Void)? = nil, show: (AmikaLink, CareNotice?) -> Void, foreground: () async throws -> Void) async -> IntentAnswer {
        let answer: IntentAnswer
        switch request(tool, ledger: ledger) {
        case .answered(let early):
            // crisis-audit round 5 MUST: Remind again's `when` is words Siri filled from what was said: read through the
            // door's pre-check (screen and phrases) before the reminder-gone line, as any question back is.
            if case .remindAgain(_, let when) = tool,
               let crisis = await IntentDoor.precheck(.reminder, .askBack(early.spoken), words: nil, list: nil, when: when,
                                                      card: card, screen: screen, within: within, flaggedDoor: flaggedDoor) {
                answer = crisis
            } else {
                answer = early
            }
        case .door(let words, let list, let when):
            answer = await IntentDoor.run(tool.kind, words: words, list: list, when: when, door: door, card: card, screen: screen,
                                         within: within, flaggedDoor: flaggedDoor)
        }
        let opened = await open(answer, show: show, foreground: foreground)
        return IntentDoor.afterOpening(answer, opened: opened)
    }

    /// Where the app shows the answer, then, only when the answer asks for the front, the intent's
    /// continueInForeground. True when the app was brought to the front; false when it was not asked, or the system
    /// did not allow it.
    nonisolated(nonsending)
    public static func open(_ answer: IntentAnswer, show: (AmikaLink, CareNotice?) -> Void,
                            foreground: () async throws -> Void) async -> Bool {
        guard let link = answer.open else { return false }
        show(link, answer.care)  // the tab (or this turn's card) first
        guard answer.foreground else { return false }
        do {
            try await foreground()
            return true
        } catch {
            return false
        }
    }
}

/// Spotlight's copy of her reminders (the app's ReminderIndex), as a plan the app runs (re-review SHOULD 9): what is in
/// the index is only what a change that succeeded put there. Until one has, and after any that failed, the next change
/// clears the whole index first, so nothing a failed delete left behind stays.
public struct ReminderIndexState: Equatable, Sendable {
    /// The reminders' ids the index holds, as far as a change that succeeded says.
    public private(set) var indexed: Set<String> = []
    /// The index holds exactly `indexed` (a clear or a change succeeded since launch, and none failed since).
    public private(set) var known = false

    public struct Plan: Equatable, Sendable {
        public var clearAll: Bool
        public var remove: [String]
        public var add: [String]
    }

    public init() {}

    /// The change that makes the index hold `upcoming` (their ids, soonest first).
    public func plan(upcoming: [String]) -> Plan {
        guard known else { return Plan(clearAll: true, remove: [], add: upcoming) }
        return Plan(clearAll: false, remove: indexed.subtracting(upcoming).sorted(), add: upcoming)
    }

    /// A plan ran: `ok`, every step succeeded.
    public mutating func ran(_ plan: Plan, ok: Bool) {
        if ok { (indexed, known) = (Set(plan.add), true) } else { known = false }
    }

    /// Delete All's clear ran: `ok`, the index is empty.
    public mutating func wiped(ok: Bool) {
        indexed = []
        known = ok
    }

    /// Said with Delete All's outcome when Spotlight's copy could not be cleared.
    public static let notCleared = "Spotlight may still show her reminders until it next updates."
}
