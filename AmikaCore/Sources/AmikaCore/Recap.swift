import Foundation

// Her evening and weekly recap (docs/research/REPO_SWEEP_2026-12.md idea #7; the idea from OpenJarvis's
// morning_digest, Apache-2.0, rebuilt here, R-017). A recap is a declared list of sections the person switches on and
// off: the calendar, their reminders (done and still waiting), a health summary (off unless they turn it on) and the
// weather. Each section reads its own source; a source that failed is left out and the rest still go (never one
// failure for all). Each health number says where it came from. Her words are fixed templates: no model runs, and
// with nothing to say there is no recap. It is booked through the proactive gate (ProactiveKind.recap), as a passive
// notification: no sound, no lit screen.

public enum RecapKind: String, Codable, Sendable, CaseIterable {
    /// Every recap's notification identifier starts with this (PhoneRecap.wipe, HerMessage.isHers).
    public static let identifierPrefix = "amika-recap-"
    case evening, weekly

    /// Evening: every day at 20:30. Weekly: Sundays at 18:00 (local wall clock).
    public var hour: Int { self == .evening ? 20 : 18 }
    public var minute: Int { self == .evening ? 30 : 0 }

    public var switchKey: String { "amika.recap.\(rawValue)" }
    public var switchTitle: String { self == .evening ? "Her evening recap" : "Her weekly recap" }
    public static let enabledDefault = true
    public func enabled(_ stored: Bool?) -> Bool { stored ?? Self.enabledDefault }

    /// The gate's topic: one evening recap a day, one weekly recap a week.
    public var topic: String { "recap-" + rawValue }
}

public enum RecapSection: String, Codable, Sendable, CaseIterable {
    case calendar, reminders, health, weather
    /// her-messages step 4: who she texted for them, and how often (never the words).
    case herSent

    public var switchKey: String { "amika.recap.section.\(rawValue)" }
    public var title: String {
        switch self {
        case .calendar: "Calendar"
        case .reminders: "Reminders done and waiting"
        case .health: "Health summary"
        case .weather: "Weather"
        case .herSent: "Who she texted for you"
        }
    }
    /// The health summary is off until they turn it on; the rest are on.
    public var defaultOn: Bool { self != .health }
    public func enabled(_ stored: Bool?) -> Bool { stored ?? defaultOn }
}

/// One source's answer: read (possibly empty), failed (left out, the rest go), or off (never asked).
public enum RecapRead<Value: Sendable & Equatable>: Sendable, Equatable {
    case read(Value)
    case failed
    case off

    public var value: Value? { if case .read(let v) = self { v } else { nil } }
}

/// A health number and where it came from ("iPhone", "Apple Watch"), said with it.
public struct RecapHealthNumber: Sendable, Equatable {
    public enum Metric: String, Sendable { case steps, sleepMinutes }
    public var metric: Metric
    public var value: Double
    public var source: String

    public init(_ metric: Metric, _ value: Double, source: String) {
        self.metric = metric
        self.value = value
        self.source = source
    }
}

/// What the recap's sections read.
public struct RecapInputs: Sendable, Equatable {
    /// The events of the next day (evening) or the next 7 days (weekly).
    public var calendar: RecapRead<[CalendarEvent]> = .off
    /// The person's reminders that came due in the period, and whether each was marked done.
    public var reminders: RecapRead<[RecapReminder]> = .off
    /// Steps and sleep: of today (evening) or a daily average over the week (weekly).
    public var health: RecapRead<[RecapHealthNumber]> = .off
    /// Tomorrow's weather (evening only).
    public var weather: RecapRead<MorningWeather> = .off
    /// What is sore for them (her memory): named in none of it.
    public var care: CareSubjects = .none
    /// What she sent today (evening) or this week (weekly): her-messages' "She sent" log.
    public var herSent: RecapRead<[HerMessages.SentEntry]> = .off

    public init(calendar: RecapRead<[CalendarEvent]> = .off, reminders: RecapRead<[RecapReminder]> = .off,
                health: RecapRead<[RecapHealthNumber]> = .off, weather: RecapRead<MorningWeather> = .off,
                care: CareSubjects = .none, herSent: RecapRead<[HerMessages.SentEntry]> = .off) {
        self.care = care
        self.herSent = herSent
        self.calendar = calendar
        self.reminders = reminders
        self.health = health
        self.weather = weather
    }
}

public struct RecapReminder: Sendable, Equatable {
    public var text: String
    public var done: Bool
    /// crisis-late (audit hole 7): the turn that booked it (HandsBooking.turnId); nil: none known.
    public var turnId: String?
    public init(text: String, done: Bool, turnId: String? = nil) {
        self.turnId = turnId
        self.text = text
        self.done = done
    }
}

public struct RecapText: Sendable, Equatable {
    public var text: String
    /// The sections that said something, in order.
    public var said: [RecapSection]
    /// The sections whose source failed (left out).
    public var failed: [RecapSection]
}

public enum Recap {
    public static let maxChars = 320

    /// The recap's next ring after `now` on the local wall clock, or nil when the calendar cannot say.
    public static func next(_ kind: RecapKind, after now: Date, calendar: Calendar) -> Date? {
        var parts = DateComponents()
        parts.hour = kind.hour
        parts.minute = kind.minute
        if kind == .weekly { parts.weekday = 1 }  // Sunday
        return calendar.nextDate(after: now, matching: parts, matchingPolicy: .nextTime)
    }

    /// The recap's text, from the sections that are on and read; nil when there is nothing to say.
    /// `flagged` (crisis-late, audit hole 7): turns a crisis flag reached: their reminders are left out, words and count.
    public static func build(_ kind: RecapKind, at ring: Date, on: (RecapSection) -> Bool, inputs: RecapInputs,
                             calendar cal: Calendar, fahrenheit: Bool = false, flagged: Set<String> = []) -> RecapText? {
        var parts: [String] = []
        var said: [RecapSection] = []
        var failed: [RecapSection] = []
        func add(_ section: RecapSection, _ line: String?) {
            guard let line, !line.isEmpty else { return }
            parts.append(line)
            said.append(section)
        }
        for section in RecapSection.allCases where on(section) {
            switch section {
            case .reminders:
                switch inputs.reminders {
                case .read(let r): add(section, reminders(r.filter { !flagged.contains($0.turnId ?? "") }, kind: kind, care: inputs.care))
                case .failed: failed.append(section)
                case .off: break
                }
            case .calendar:
                switch inputs.calendar {
                case .read(let e): add(section, events(e, kind: kind, ring: ring, cal: cal, care: inputs.care))
                case .failed: failed.append(section)
                case .off: break
                }
            case .health:
                switch inputs.health {
                case .read(let h): add(section, health(h, kind: kind))
                case .failed: failed.append(section)
                case .off: break
                }
            case .weather:
                guard kind == .evening else { continue }
                switch inputs.weather {
                case .read(let w): add(section, weather(w, fahrenheit: fahrenheit))
                case .failed: failed.append(section)
                case .off: break
                }
            case .herSent:
                switch inputs.herSent {
                case .read(let sent): add(section, HerMessages.recapLine(sent, kind: kind))
                case .failed: failed.append(section)
                case .off: break
                }
            }
        }
        guard !parts.isEmpty else { return nil }
        let opening = kind == .evening ? "Your day, wrapped up." : "Your week, wrapped up."
        var text = opening
        for p in parts {
            guard text.count + 1 + p.count <= maxChars else { break }
            text += " " + p
        }
        return RecapText(text: text, said: said, failed: failed)
    }

    // MARK: - Sections

    static func reminders(_ r: [RecapReminder], kind: RecapKind, care: CareSubjects) -> String? {
        let done = r.filter(\.done).count
        let left = r.filter { !$0.done }
        let first = left.lazy.compactMap { OutsideWords.own($0.text, care: care) }.first  // one that is sore, or not everyday, is only counted
        let span = kind == .evening ? "today" : "this week"
        switch (done, left.count) {
        case (0, 0): return nil
        case (_, 0): return done == 1 ? "You got 1 reminder done \(span)." : "You got \(done) reminders done \(span)."
        case (0, 1): return "1 reminder still waits\(first.map { ": " + $0 } ?? "")."
        case (0, let n): return "\(n) reminders still wait\(first.map { ", one of them: " + $0 } ?? "")."
        default:
            return "You got \(done) done \(span); \(left.count) still \(left.count == 1 ? "waits" : "wait")"
                + (first.map { ": \($0)\(left.count > 1 ? ", and more" : "")" } ?? "") + "."
        }
    }

    static func events(_ e: [CalendarEvent], kind: RecapKind, ring: Date, cal: Calendar, care: CareSubjects) -> String? {
        switch kind {
        case .evening:
            guard let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: ring)),
                  let line = MorningDay.events(e, on: tomorrow, cal: cal, limit: 2, care: care) else { return nil }
            return "Tomorrow" + String(line.dropFirst("Today".count))
        case .weekly:
            let start = cal.startOfDay(for: ring)
            guard let end = cal.date(byAdding: .day, value: 8, to: start) else { return nil }
            let week = e.filter { $0.start > ring && $0.start < end }.sorted { $0.start < $1.start }
            guard let first = week.first else { return nil }
            let f = DateFormatter()
            f.calendar = cal
            f.timeZone = cal.timeZone
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "EEEE"
            let when = first.isAllDay ? "on \(f.string(from: first.start))"
                : "on \(f.string(from: first.start)) at \(MorningDay.time(first.start, cal))"
            return week.count == 1 ? "Next week: \(OutsideWords.event(first.title, care: care)) \(when)."
                : "Next week: \(week.count) events, the first \(OutsideWords.plan(first.title, care: care).map { $0 + " " } ?? "")\(when)."
        }
    }

    /// Each number with its source: "8,214 steps (iPhone)." / "7 h 10 min asleep (Apple Watch)."
    static func health(_ h: [RecapHealthNumber], kind: RecapKind) -> String? {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.groupingSize = 3
        var bits: [String] = []
        for n in h where n.value > 0 && !n.source.isEmpty {
            let source = String(n.source.prefix(30))
            switch n.metric {
            case .steps:
                let count = f.string(from: NSNumber(value: WholeNumber.of(n.value))) ?? "\(WholeNumber.of(n.value))"
                bits.append(kind == .evening ? "\(count) steps today (\(source))" : "\(count) steps a day on average (\(source))")
            case .sleepMinutes:
                let m = WholeNumber.of(n.value)
                let t = m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
                bits.append(kind == .evening ? "\(t) asleep last night (\(source))" : "\(t) asleep a night on average (\(source))")
            }
        }
        guard !bits.isEmpty else { return nil }
        let joined = bits.count == 1 ? bits[0] : bits.dropLast().joined(separator: ", ") + " and " + bits.last!
        return joined.prefix(1).uppercased() + joined.dropFirst() + "."
    }

    static func weather(_ w: MorningWeather, fahrenheit: Bool) -> String {
        if let notable = MorningDay.weather(w, fahrenheit: fahrenheit) { return "Tomorrow: " + notable }
        let lo = WholeNumber.of(fahrenheit ? w.minC * 9 / 5 + 32 : w.minC)
        let hi = WholeNumber.of(fahrenheit ? w.maxC * 9 / 5 + 32 : w.maxC)
        return "Tomorrow: \(lo) to \(hi) degrees."
    }
}

// MARK: - The morning line, on their waking

/// Her morning line rings when they are up, not only at the fixed time: when last night's sleep data arrives from the
/// Watch (its last asleep sample ends), or on a wake-up or Focus trigger (a Shortcuts automation runs "I'm up"). It
/// moves only earlier, on the same local day, never before `earliestHour`, and never once the fixed time has passed;
/// the proactive gate still decides (quiet hours, budget, care).
public enum MorningTrigger {
    public static let earliestHour = 4
    /// After the sleep data arrives: a few minutes, so a short wake in the night that ends a sample is not taken for
    /// the morning (a sample ending before `earliestHour` never moves it).
    public static let afterSleep: TimeInterval = 10 * 60
    /// The soonest a moved morning rings after the trigger (iOS needs a moment to book it).
    public static let lead: TimeInterval = 60

    public enum Event: Sendable, Equatable {
        case sleepEnded(Date)
        case woke(Date)
    }

    /// The new ring time for the morning booked at `fixed`, or nil to leave it where it is.
    public static func moved(fixed: Date, by event: Event, now: Date, calendar cal: Calendar) -> Date? {
        let at: Date
        switch event {
        case .sleepEnded(let end): at = end.addingTimeInterval(afterSleep)
        case .woke(let t): at = t
        }
        guard now < fixed, cal.isDate(at, inSameDayAs: fixed), cal.component(.hour, from: at) >= earliestHour else { return nil }
        let ring = max(at, now).addingTimeInterval(lead)
        return ring < fixed ? ring : nil
    }

    /// Past this hour "I'm up" is no longer a morning.
    public static let latestHour = 12

    /// Whether an alarm at `date` wakes them (its second button then says "I'm up").
    public static func wakes(at date: Date, calendar cal: Calendar) -> Bool {
        (earliestHour..<latestHour).contains(cal.component(.hour, from: date))
    }

    /// her-morning step 3: they are up at `now` and no morning line is booked for today: the slot for one said now, or
    /// nil. Nil too when today had one, their mornings are off, in a care episode, when they asked for space, when the Mac
    /// counts, and outside the morning. The gate still decides (budget, quiet hours, care).
    public static func unbooked(now: Date, calendar cal: Calendar, settings: AmikaSettings, ledger: SpeaksFirstLedger,
                                macCounts: Bool, spaceAsked: Bool) -> SpeaksFirstSlot? {
        let id = SpeaksFirstPlan.identifier(.morning, on: now, calendar: cal)
        guard settings.momentMorning, wakes(at: now, calendar: cal), !ledger.careEpisode(at: now, calendar: cal), !macCounts,
              ledger.spaceAskedAt == nil, !spaceAsked, !ledger.bookings.contains(where: { $0.identifier == id }),
              // a hard moment's check-in is that morning's word (R-27805)
              !ledger.bookings.contains(where: { $0.kind == .checkIn && cal.isDate($0.fireDate, inSameDayAs: now) }) else { return nil }
        return SpeaksFirstSlot(kind: .morning, fireDate: now.addingTimeInterval(lead), identifier: id, thread: nil)
    }

    /// Its greeting. Said only with something of the day after it: a bare one is not worth a notification.
    public static let greeting = "Good morning."
}

extension ProactiveItem {
    /// A recap for the gate: recurring (a held one is skipped, never sent late), passive.
    public static func recap(_ kind: RecapKind, text: String, at: Date) -> ProactiveItem {
        ProactiveItem(id: "\(RecapKind.identifierPrefix)\(kind.rawValue)-\(Int(at.timeIntervalSince1970))", kind: .recap, topic: kind.topic,
                      text: text, at: at, recurring: true, need: .low)
    }
}
