import Foundation

// docs/briefs/remind-me.md item 1: her reminders, in her words. When a reminder she booked comes due, the notification
// is hers: her name, her picture (the app attaches it from the art pack the person imported, never from the repo), and
// her line ("It's 5. You wanted to call the dentist."). The line is written when the reminder is booked, from fixed
// templates with the slots filled in: a notification never waits on a model, and nothing runs in the background.
//
// Care comes first: a reminder booked (or re-written) during a care episode gets the plain line; it still rings.
// Lock Screen: with the words hidden (her reminders' switch, or "Keep her words off the locked screen") the line says
// the time and that it is a reminder, nothing of theirs; with them shown, iOS's own Show Previews still applies
// (the category's hidden-previews placeholder).
//
// Actions on the notification: Done, In 10 minutes, Tonight, Tomorrow morning (NeedsYouNotification). A tap opens her
// with the reminder in context, so "push it to 8" moves it (RemindMeContext).

public enum HerReminder {
    /// Her name, as the notification's title.
    public static let title = "Amika"
    /// iOS shows this in place of the body when Show Previews hides it.
    public static let hiddenPreviewsPlaceholder = "Amika has a reminder for you."
    /// "Her reminders on the Lock Screen: show / hide the words". Absent: shown (D-27853).
    public static let wordsKey = "amika.remindMe.lockScreenWords"
    public static let showWords = "show"
    public static let hideWords = "hide"
    public static let switchTitle = "Her reminders on the Lock Screen: show the words"

    /// How the line is written.
    public struct Style: Sendable, Equatable {
        /// A care episode: the plain line, no flourish.
        public var plain: Bool
        /// The words they asked to be reminded of stay off the notification.
        public var hideWords: Bool

        public init(plain: Bool = false, hideWords: Bool = false) {
            self.plain = plain
            self.hideWords = hideWords
        }
    }

    /// Whether her reminders hide the words: "Keep her words off the locked screen" hides them; else the switch's
    /// value. Ruling D-27853: with no value set they are shown. A reminder they asked for carries its own words; a
    /// person who wants them hidden on a locked phone has iOS's own Show Previews for that (iOS then shows the
    /// category's placeholder in place of the body, whatever the body says), and this switch hides them always.
    /// `iosShowsPreviews` no longer decides (kept for the callers, and for Settings to say what iOS does).
    public static func hidesWords(setting: String?, iosShowsPreviews: Bool?, keepOffAll: Bool) -> Bool {
        if keepOffAll { return true }
        return setting == hideWords
    }

    /// "5", "5:30", "noon", "midnight": the wall time at `date` as she says it (no am/pm: the hour is now).
    public static func spokenTime(_ date: Date, timeZone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute], from: date)
        let hour = c.hour ?? 0
        let minute = c.minute ?? 0
        if minute == 0 && hour == 12 { return "noon" }
        if minute == 0 && hour == 0 { return "midnight" }
        let h = hour % 12 == 0 ? 12 : hour % 12
        return minute == 0 ? "\(h)" : "\(h):\(String(format: "%02d", minute))"
    }

    /// The opening words that make what they said a thing, not a deed: "the meeting", "my keys", "3 things".
    static let thingStart = Set(["the", "a", "an", "my", "your", "his", "her", "our", "their", "this", "that", "these",
                                 "those", "some", "tomorrow's", "today's", "tonight's"])

    /// Their words as hers ("call my mom" -> "call your mom"), and whether they name a deed ("to …") or a thing
    /// ("about …").
    static func what(_ text: String) -> (words: String, deed: Bool)? {
        let t = text.trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?\n\t"))
        guard !t.isEmpty, t.lowercased() != HandsReminder.defaultText else { return nil }
        let words = HandsReminder.you(t)
        let first = words.split(separator: " ").first.map { $0.lowercased() } ?? ""
        let deed = !(thingStart.contains(first) || first.first?.isNumber == true)
        return (words, deed)
    }

    /// Stable across launches and platforms (never Swift's seeded hash): which of her lines a reminder gets.
    static func pick(_ id: String, among count: Int) -> Int {
        var h: UInt32 = 2_166_136_261
        for b in id.utf8 { h = (h ^ UInt32(b)) &* 16_777_619 }
        return Int(h % UInt32(max(count, 1)))
    }

    /// Her line for a reminder of `text` at `fireAt`, written at booking. `id` picks the template (the same reminder
    /// always gets the same line).
    public static func line(id: String, text: String, fireAt: Date, timeZone: TimeZone, style: Style = Style()) -> String {
        let t = spokenTime(fireAt, timeZone: timeZone)
        let now = "It's \(t)."
        if style.hideWords { return "\(now) You asked me to remind you of something." }
        guard let (w, deed) = what(text) else {
            return style.plain ? "\(now) Here's your reminder." : "\(now) Here's the reminder you asked me for."
        }
        if style.plain { return deed ? "\(now) You wanted to \(w)." : "\(now) Your reminder about \(w)." }
        let lines: [String] = deed ? [
            "\(now) You wanted to \(w).",
            "\(now) Time to \(w).",
            "Hey, it's \(t). You asked me to nudge you to \(w).",
            "\(now) This is me reminding you to \(w).",
        ] : [
            "\(now) You wanted a reminder about \(w).",
            "Hey, it's \(t). Don't forget \(w).",
            "\(now) This is me reminding you about \(w).",
        ]
        return lines[pick(id, among: lines.count)]
    }
}

extension ReminderPlan {
    /// remind-me item 1: the notification of a reminder she booked on the iPhone, in her words: her name, her line
    /// (written now, at booking), time-sensitive. nil when its time has passed or it is not a reminder (an alarm's or a
    /// timer's notification keeps its own words: HandsBooking.lockScreenText).
    public static func hers(_ booking: HandsBooking, now: Date, timeZone: TimeZone,
                            style: HerReminder.Style = HerReminder.Style()) -> ReminderNotification? {
        let date = Date(timeIntervalSince1970: booking.fireAt)
        guard booking.kind == .reminder, date > now else { return nil }
        let line = HerReminder.line(id: booking.id, text: booking.text, fireAt: date, timeZone: timeZone,
                                    style: style)
        return ReminderNotification(identifier: booking.notificationId, fireDate: date, title: HerReminder.title, body: line,
                                    interruption: .timeSensitive)
    }
}

// MARK: - the reminder in context, after a tap

/// What a word of theirs does to the reminder they opened from its notification.
public enum RemindMeMove: Sendable, Equatable {
    /// "push it to 8": the same reminder at its new time, and her line.
    case move(HandsBooking, line: String)
    /// "done": closed, and her line.
    case done(line: String)
}

/// The reminder they opened from its notification: their next turn may move it ("push it to 8", "in 20 minutes",
/// "tomorrow morning") or close it ("done"). It waits one turn, and at most `lasts`.
public struct RemindMeContext: Sendable, Equatable {
    public static let lasts: TimeInterval = 15 * 60
    public static let doneLine = "Okay, I've marked it done."

    public private(set) var item: String?
    public private(set) var bookingId: String?
    var openedAt: Date?
    var turns = 0

    public init() {}

    /// Their tap on the notification of `item` (a needs-you reminder id, "reminder:<booking>:<time>").
    public mutating func opened(item: String, now: Date) {
        let parts = item.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts[0] == "reminder", !parts[1].isEmpty else { return forget() }
        self.item = item
        bookingId = parts[1...(parts.count - 2)].joined(separator: ":")
        openedAt = now
        turns = 0
    }

    public mutating func forget() { self = RemindMeContext() }

    /// Every turn's start: the context lives for the first turn after the tap only.
    public mutating func began() {
        guard item != nil else { return }
        turns += 1
        if turns > 1 { forget() }
    }

    public func open(now: Date) -> Bool {
        guard let openedAt, item != nil else { return false }
        return now >= openedAt && now.timeIntervalSince(openedAt) <= Self.lasts
    }

    static let doneWords = HandsPattern(#"^(?:ok(?:ay)?[, ]+)?(?:done|did it|i did it|i've done it|i have done it|all done|finished|it's done|got it done|mark it done)$"#)
    static let moveVerb = HandsPattern(
        #"^(?:(?:ok(?:ay)?|please|can you|could you|would you|hey amika|amika)[, ]+)*(?:push|move|change|make|put|snooze|shift|bump|set|delay)\s+(?:it|that|this|the reminder)(?:\s+(?:back|forward|off|on|again))?(?:\s+(?:to|till|until|for|at))?\s+(.+)$"#)
    static let againAt = HandsPattern(#"^(?:(?:ok(?:ay)?|please)[, ]+)*(?:remind me\s+)?(?:again\s+)?((?:at|in)\s+.+)$"#)
    static let tail = HandsPattern(#"\s+(?:instead|please|then)$"#)

    /// Their words with the context open: the move or the close, or nil (the turn goes on as any other; the context
    /// is gone after it). `fired`: the hands' fired reminders (HandsLedger.fired), where the opened one is.
    public func reply(to text: String, clock: HandsClock, fired: [HandsBooking]) -> RemindMeMove? {
        guard open(now: clock.now), let bookingId,
              let booking = fired.last(where: { $0.id == bookingId && $0.kind == .reminder }) else { return nil }
        var said = MemoryRules.straight(text).lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?\n\t"))
        while let m = Self.tail.search(said) { said = (said as NSString).replacingCharacters(in: m.range, with: "") }
        if Self.doneWords.matches(said) { return .done(line: Self.doneLine) }
        guard let phrase = Self.moveVerb.search(said)?.group(1) ?? Self.againAt.search(said)?.group(1),
              let at = Self.time(phrase.trimmingCharacters(in: .whitespaces), clock: clock) else { return nil }
        let again = HandsBooking(id: booking.id, kind: .reminder, fireAt: at.timeIntervalSince1970, text: booking.text,
                                 name: booking.name, strength: booking.strength, every: booking.every)
        return .move(again, line: Self.movedLine(again, clock: clock))
    }

    /// The new time: "8", "8pm", "at 8:30", "in 20 minutes", "tonight", "tomorrow (morning)", "later"; nil when it
    /// cannot be read, has passed, or is past what she promises (HandsReminder.maxAhead).
    static func time(_ phrase: String, clock: HandsClock) -> Date? {
        let tz = clock.timeZone
        let moment: Date?
        switch phrase {
        case "later", "a bit later", "later on": moment = NeedsYou.laterTime(.inAnHour, now: clock.now, timeZone: tz)
        case "tonight", "this evening": moment = NeedsYou.laterTime(.thisEvening, now: clock.now, timeZone: tz)
        case "tomorrow", "tomorrow morning", "the morning", "morning":
            moment = NeedsYou.laterTime(.tomorrowMorning, now: clock.now, timeZone: tz)
        default:
            let first = phrase.split(separator: " ").first.map(String.init)
            let bare = phrase.first?.isNumber == true || HandsReminder.hour(first) != nil || first == "noon" || first == "midnight"
            let (found, rest) = HandsReminder.when(HandsReminder.clockWords(bare ? "at " + phrase : phrase), clock)
            // only time words: "2 weeks from now" or "the kitchen" left over is not a time she reads
            guard rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            moment = found == HandsReminder.unclearMoment ? nil : found
        }
        guard let moment, moment > clock.now, moment.timeIntervalSince(clock.now) <= HandsReminder.maxAhead else { return nil }
        return moment
    }

    /// "Okay. I'll remind you at 8pm to call your mom." (tomorrow and a weekday as her booking line says them).
    static func movedLine(_ b: HandsBooking, clock: HandsClock) -> String {
        let moment = Date(timeIntervalSince1970: b.fireAt)
        let (h, m) = clock.hourMinute(moment)
        var when = "at \(HandsReminder.spoken(hour: h, minute: m))"
        let cal = clock.calendar
        switch cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: moment)).day ?? 0 {
        case 1: when = "tomorrow \(when)"
        case 2...: when = "on \(clock.format(moment, "EEEE")) \(when)"
        default: break
        }
        guard let (w, deed) = HerReminder.what(b.text) else { return "Okay. I'll remind you \(when)." }
        return "Okay. I'll remind you \(when) \(deed ? "to" : "about") \(w)."
    }
}

extension NeedsYouList {
    /// Their move of a fired reminder from its context ("push it to 8"): the item closes, as Later closes it.
    public mutating func moved(_ id: String, now: Date) -> Bool {
        guard items.contains(where: { $0.id == id }) else { return false }
        _ = answer(id, .done, now: now, timeZone: TimeZone(secondsFromGMT: 0) ?? .current)
        return true
    }

    /// remind-me item 4: their answer to her "Did you …?" closes the reminder booked as `bookingId` (its listed item).
    public mutating func answeredAsk(_ bookingId: String, now: Date) -> Bool {
        guard let id = items.first(where: { $0.id.hasPrefix("reminder:\(bookingId):") })?.id else { return false }
        return moved(id, now: now)
    }

    /// Whether the reminder booked as `bookingId` was closed (Done, a snooze, a move): she never asks about it.
    public func closedReminder(_ bookingId: String) -> Bool {
        answered.keys.contains { $0.hasPrefix("reminder:\(bookingId):") }
    }
}
