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
// Routines (the week-sim round): RoutineDoor reads the turn before the hands, as PhoneHands.line has it, on an in-memory
// book; a flagged turn and the care episode after it say and keep nothing. No alarm or nudge is booked here.

/// One turn's route, and what it did.
public struct RoutedTurn: Sendable, Equatable {
    public var route: PhoneTurnRoute
    /// The hands booked or cancelled something this turn.
    public var acted: Bool
    /// What they did: "book:timer", "cancel:reminder", "ask_calendar".
    public var actions: [String]
    /// What the Mac would have done (MacNeed), when his words asked for it.
    public var need: MacNeed?
    /// The hands' intent for this turn (the slot's read), when the hands read one (evals/real_tasks reads it).
    public var intent: HandsIntent?
    /// The words the hands read this turn (the slot's order for an answer or a follow-up), for evals/real_tasks.
    public var handsText: String?
    /// What each action carried, in `actions`' order (evals/real_tasks scores the slots): the booking's kind, time,
    /// words and name; the list and items; the weather's day; the place, song, topic or person. Nothing is sent.
    public var details: [[String: String]] = []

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

    /// Their routines, as the iPhone's private file would hold them.
    public private(set) var routines = RoutineBook()
    /// The care episode after a flagged turn (SpeaksFirstPhone.book on the iPhone).
    private var episode = SpeaksFirstLedger()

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
        var details: [[String: String]] = []
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.timeZone = TimeZone(identifier: "UTC")
        stamp.dateFormat = "yyyy-MM-dd HH:mm"
        func at(_ seconds: TimeInterval) -> String { stamp.string(from: Date(timeIntervalSince1970: seconds)) }
        // PhoneHands.line: what waits from the last act (a confirm, an undo), then the slot, then whether the hands are
        // the iPhone's this turn, then their reply.
        let clock = HandsClock(now: now, timeZone: TimeZone(identifier: "UTC")!)
        let held = episode.careEpisode(at: now)
        episode.turnEnded(careShown ? .flagged : .clear, at: now)
        if let (line, did) = routineTurn(text, flagged: careShown, held: held, now: now) {
            slot.forget()
            after.forget()
            let route = PhoneTurnRoute.of(answerer, handsLine: line, macAway: macAway, paired: paired, careShown: careShown,
                                          herMindReady: true, herTurnReady: true)
            return RoutedTurn(route: route, acted: did.contains { $0 != "routine_line" && $0 != "routine_draft" }, actions: did,
                              need: need, details: did.map { _ in [:] })
        }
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
                            details.append(["kind": booking.kind.rawValue, "id": booking.id, "at": at(booking.fireAt),
                                            "what": booking.text, "name": booking.name ?? "",
                                            "secs": String(Int((booking.lasts ?? (booking.fireAt - t)).rounded()))])
                            booked.append(booking)
                            acted = true
                            actions.append("book:\(booking.kind.rawValue)")
                        case .cancel(let bookings):
                            ledger.remove(ids: Set(bookings.map(\.id)))
                            for b in bookings { details.append(["kind": b.kind.rawValue, "id": b.id]) }
                            cancelled += bookings
                            if !bookings.isEmpty { acted = true }
                            actions += bookings.map { "cancel:\($0.kind.rawValue)" }
                        case .askCalendar:
                            details.append([:])
                            actions.append("ask_calendar")
                        case .weather(let ask):
                            details.append(["day": String(ask.day), "kind": ask.kind.rawValue, "part": ask.part ?? ""])
                            // errands step 3: a read; the mirror asks no weather service.
                            actions.append("weather")
                        case .places(let ask):
                            details.append(["kind": ask.kind.rawValue, "what": ask.what])
                            // errands step 4: a read; the mirror asks no maps.
                            actions.append("places")
                        case .compose(let order):
                            details.append(["kind": order.kind.rawValue, "to": order.to, "body": order.body ?? ""])
                            // errands step 7: a sheet or a prompt the person answers; the mirror opens neither.
                            actions.append(order.kind == .message ? "compose_message" : "compose_call")
                        case .facts(let ask):
                            details.append(["topic": ask.topic])
                            // errands step 6: a read; the mirror asks no Wikipedia.
                            actions.append("facts")
                        case .shortcut(let order):
                            details.append(["name": order.name])
                            // hands-more item 1: the Shortcuts app on the iPhone; the mirror opens nothing.
                            actions.append("shortcut")
                        case .health(let ask):
                            details.append(["kind": ask.kind.rawValue, "span": ask.span.rawValue])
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
                            case .play(let mood, let artist):
                                details.append(["order": "play", "mood": mood ?? "", "artist": artist ?? ""])
                            case .pause: details.append(["order": "pause"])
                            case .resume: details.append(["order": "resume"])
                            case .next: details.append(["order": "next"])
                            case .previous: details.append(["order": "previous"])
                            }
                            switch order {
                            case .play: actions.append("music_play")
                            case .pause: actions.append("music_pause")
                            case .resume: actions.append("music_resume")
                            case .next: actions.append("music_next")
                            case .previous: actions.append("music_previous")
                            }
                        case .addEvent(let draft):
                            details.append(["title": draft.title, "at": at(draft.start.timeIntervalSince1970)])
                            // errands step 1: their yes to her read-back. The mirror writes no calendar.
                            acted = true
                            actions.append("add_event")
                        case .listAdd, .listRemove, .listClear:
                            // errands step 2: kept in her memory store on the iPhone; here, in the mirror's lists.
                            lists.apply(action)
                            switch action {
                            case .listAdd(let list, let items), .listRemove(let list, let items):
                                details.append(["list": list, "items": items.joined(separator: "|")])
                            case .listClear(let list): details.append(["list": list])
                            default: details.append([:])
                            }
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
                    if let kind = reply.asksTime { slot.askedTime(kind, day: reply.asksDay, now: now) }  // review-48 re-check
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
        return RoutedTurn(route: route, acted: acted, actions: actions, need: need, intent: read?.intent, handsText: read?.text, details: details)
    }

    /// RoutineDoor on this turn, as PhoneRoutines.line: her line and what changed in the book.
    private mutating func routineTurn(_ text: String, flagged: Bool, held: Bool, now: Date) -> (String, [String])? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let id = "routine-\(Int(now.timeIntervalSince1970 * 1000))"
        let before = routines
        guard let line = RoutineDoor.turn(text, flagged: flagged, held: held, book: &routines, id: id, now: now, turnId: id,
                                          calendar: calendar, quiet: QuietHours()) else { return nil }
        var did: [String] = []
        if let draft = routines.draft, draft != before.draft { did.append("routine_draft") }
        func bare(_ book: RoutineBook) -> [[RoutineStep]] { book.routines.map(\.steps) }
        func alarms(_ book: RoutineBook) -> [RoutineAlarm] { book.routines.compactMap(\.alarm) }
        if bare(routines) != bare(before) || routines.routines.map(\.days) != before.routines.map(\.days) { did.append("routine_keep") }
        if alarms(routines).count > alarms(before).count { did.append("routine_alarm") }
        if alarms(routines).count < alarms(before).count { did.append("routine_alarm_off") }
        if routines.off != before.off || alarms(routines).flatMap(\.skips) != alarms(before).flatMap(\.skips),
           alarms(routines).count >= alarms(before).count { did.append("routine_day_off") }
        return (line, did.isEmpty ? ["routine_line"] : did)
    }

    /// Delete All: what she booked, the hands' slot and the mail turn go.
    public mutating func wipe() {
        slot = HandsSlot()
        after = HandsAfter()
        ledger = HandsLedger()
        lists = HandsListSnapshot()
        routines = RoutineBook()
        episode = SpeaksFirstLedger()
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
