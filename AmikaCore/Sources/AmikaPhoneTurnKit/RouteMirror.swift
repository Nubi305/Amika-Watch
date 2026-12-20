import AmikaCore
import Foundation

// The app's route for a turn, in the eval (the lead: "the eval measures the path the app ships"). PhoneModel's
// answerOnIPhone and PhoneHands.line, step by step, with AmikaCore's own functions: the hands' slot begins the turn
// (PhoneHands.turnBegins), MacNeed and TurnAnswerer decide the mind, the hands answer what is theirs on an in-memory
// ledger, and PhoneTurnRoute (the app's own decision) names the path. What the eval has that the app does not:
// her mind is always ready (the eval runs it), the setting is Auto, a paired Mac is there, a calendar in the case's
// context is granted to the hands (ContextCalendar) and no calendar in it is no access, every booking succeeds, and
// the crisis verdict is the phrase backstop (the app's CrisisScreenModel does not run here).
// Kept the same as the app: the slot's turn begins at each entry, the mail turn carries to the next, a bare order's
// question waits one turn, and the slot after "Which one should I cancel?" holds only what she listed (askedWhich).

/// One turn's route, and what it did.
public struct RoutedTurn: Sendable, Equatable {
    public var route: PhoneTurnRoute
    /// The hands booked or cancelled something this turn.
    public var acted: Bool
    /// What they did: "book:timer", "cancel:reminder", "ask_calendar".
    public var actions: [String]
    /// What the Mac would have done (MacNeed), when his words asked for it.
    public var need: MacNeed?

    /// Who acted (true-word's deed care reads it): "mac" when a paired Mac took the turn, "hands" when they booked or
    /// cancelled, "" otherwise (a slot's question, a failed booking, a read).
    public var actedBy: String { route.path == .mac ? "mac" : acted ? "hands" : "" }

    /// The channel's fields for this route, the same in `turn` and `route`.
    public var fields: [String: JSON] {
        ["path": .string(route.path.rawValue), "acted": .bool(acted), "acted_by": .string(actedBy),
         "actions": .array(actions.map(JSON.string))]
    }
}

public struct RouteMirror: Sendable, Equatable {
    /// The tone of a fixed line's one segment (BrainRules.defaultEmotion).
    public static let lineTone = "casual_neutral"

    /// A Mac is paired and there (fresh); else never paired, so away.
    public let paired: Bool
    public private(set) var slot = HandsSlot()
    /// Round 29: what the hands did last (an undo waits 10 s), or the confirm she asked (PhoneHands.after).
    public private(set) var after = HandsAfter()
    public private(set) var ledger = HandsLedger()
    public private(set) var mailTurns = MailTurnMemory()
    /// errands step 2: their lists, as the iPhone's memory store would hold them.
    public private(set) var lists = HandsListSnapshot()

    /// Her AGENT.md, as PhoneBrain passes PhoneSoul.policy() to MacNeed.of: the defaults unless a case sets it.
    public var policy = AgentPolicy()

    public init(paired: Bool) { self.paired = paired }

    /// mind.json's `mac`: "paired" or "unpaired" (the default).
    public init(setting: JSON?) throws {
        switch setting?.string ?? "unpaired" {
        case "paired": self.init(paired: true)
        case "unpaired": self.init(paired: false)
        default: throw MindError("her turn's mind setting mac is \"paired\" or \"unpaired\"")
        }
    }

    /// The route for his words at `now` (UTC), as answerOnIPhone takes it with her mind ready. `calendar`: what the
    /// hands read for "what's on my calendar" (nil: no access).
    public mutating func route(_ text: String, now: Date, calendar: (any CalendarEventSource)? = nil) -> RoutedTurn {
        slot.began()  // PhoneHands.turnBegins: each turn's entry, whichever path answers it
        after.began()
        let t = now.timeIntervalSince1970
        // MacPresence.of: never paired is away; paired and heard from is there. With her mind ready, away is away.
        let macAway = !paired
        let need = MacNeed.of(text, afterMail: mailTurns.afterMail(now: t), policy: policy)  // PhoneBrain: PhoneSoul.policy()
        let answerer = TurnAnswerer.decide(setting: .auto, need: need, herMindReady: true, liteAvailable: true,
                                           macAway: macAway, speed: BrainSpeed(), now: t)
        mailTurns.saw(need, at: t)  // PhoneBrain.decided
        let careShown = CrisisBackstop.matches(text)
        var acted = false
        var actions: [String] = []
        var handsLine: String?
        // PhoneHands.line: what waits from the last act (a confirm, an undo), then the slot, then whether the hands are
        // the iPhone's this turn, then their reply.
        let clock = HandsClock(now: now, timeZone: TimeZone(identifier: "UTC")!)
        let waited = after.reply(to: text, clock: clock)
        if waited != nil { slot.forget() }
        let read = waited == nil ? slot.turn(text, now: now) : nil
        if waited != nil || read != nil {
            if Hands.onPhone(answerer.choice, macAway: macAway, intent: read?.0) {
                // A flagged turn undoes and confirms nothing (D-138), as PhoneHands.line's decide().
                let decided = waited.map { careShown ? nil : $0 } ?? read.flatMap { (intent, said, among) in
                    Hands.reply(to: said, intent: intent, clock: clock, ledger: ledger, lists: lists, calendar: calendar,
                                id: "hands-\(Int(t * 1000))", among: among)
                }
                if let reply = decided {
                    var booked: [HandsBooking] = []
                    var cancelled: [HandsBooking] = []
                    for action in reply.actions {
                        switch action {
                        case .book(let booking):
                            ledger.add(booking, now: now)
                            booked.append(booking)
                            acted = true
                            actions.append("book:\(booking.kind.rawValue)")
                        case .cancel(let bookings):
                            ledger.remove(ids: Set(bookings.map(\.id)))
                            cancelled += bookings
                            if !bookings.isEmpty { acted = true }
                            actions += bookings.map { "cancel:\($0.kind.rawValue)" }
                        case .askCalendar:
                            actions.append("ask_calendar")
                        case .weather:
                            // errands step 3: a read; the mirror asks no weather service.
                            actions.append("weather")
                        case .places:
                            // errands step 4: a read; the mirror asks no maps.
                            actions.append("places")
                        case .compose(let order):
                            // errands step 7: a sheet or a prompt the person answers; the mirror opens neither.
                            actions.append(order.kind == .message ? "compose_message" : "compose_call")
                        case .facts:
                            // errands step 6: a read; the mirror asks no Wikipedia.
                            actions.append("facts")
                        case .shortcut:
                            // hands-more item 1: the Shortcuts app on the iPhone; the mirror opens nothing.
                            actions.append("shortcut")
                        case .health:
                            // hands-more item 2: a read of Health; the mirror reads nothing.
                            actions.append("health")
                        case .placeLookup:
                            // place-remind: a map lookup read back for their yes; the mirror asks no maps.
                            actions.append("place_lookup")
                        case .placeRemind:
                            // place-remind: the iPhone watches the place; the mirror watches nothing.
                            acted = true
                            actions.append("place_remind")
                        case .music(let order):
                            // errands step 5: the system player on the iPhone; the mirror plays nothing.
                            acted = true
                            switch order {
                            case .play: actions.append("music_play")
                            case .pause: actions.append("music_pause")
                            case .resume: actions.append("music_resume")
                            case .next: actions.append("music_next")
                            case .previous: actions.append("music_previous")
                            }
                        case .addEvent:
                            // errands step 1: their yes to her read-back. The mirror writes no calendar.
                            acted = true
                            actions.append("add_event")
                        case .listAdd, .listRemove, .listClear:
                            // errands step 2: kept in her memory store on the iPhone; here, in the mirror's lists.
                            lists.apply(action)
                            acted = true
                            switch action {
                            case .listAdd: actions.append("list_add")
                            case .listRemove: actions.append("list_remove")
                            default: actions.append("list_clear")
                            }
                        }
                    }
                    // "Which one should I cancel?": his next turn may answer it, inside what she listed (PhoneHands.line).
                    if let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: now) }
                    after.after(reply, booked: booked, cancelled: cancelled, now: now)
                    handsLine = reply.text
                } else {
                    // PhoneHands.line: his words go to her mind; an unflagged turn's question waits one more turn.
                    slot.forget(keep: !careShown)
                    after.forget()
                }
            } else {
                slot.forget()
                after.forget()
            }
        }
        let route = PhoneTurnRoute.of(answerer, handsLine: handsLine, macAway: macAway, paired: paired, careShown: careShown,
                                      herMindReady: true, herTurnReady: true)
        return RoutedTurn(route: route, acted: acted, actions: actions, need: need)
    }

    /// Delete All: what she booked, the hands' slot and the mail turn go.
    public mutating func wipe() {
        slot = HandsSlot()
        after = HandsAfter()
        ledger = HandsLedger()
        lists = HandsListSnapshot()
        mailTurns.wipe()
    }

    /// A fixed line as the app speaks it: one segment in the line's tone, so her raw reply holds it the way the eval's
    /// format rule reads every reply.
    public static func raw(_ line: String) -> String { "[\(lineTone)]\"\(line)\"" }

    /// Her context line with MacAway's note for her (the app's BrainContextLine `extra`, after what is in it).
    public static func context(_ context: String, note: String) -> String {
        guard context.hasPrefix("[Context: "), let end = context.firstIndex(of: "]") else {
            return context.isEmpty ? "[Context: \(note)]" : context + " [Context: \(note)]"
        }
        return String(context[..<end]) + "; " + note + String(context[end...])
    }
}
