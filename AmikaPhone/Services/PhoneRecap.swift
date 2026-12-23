// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Her evening and weekly recap (research idea #7; AmikaCore Recap builds the words). Each section reads only from what
// is on, and never asks iOS for anything: the calendar (Settings' Calendar switch, AGENT.md's calendar read, iOS
// already allowing it), her reminders (the hands' ledger and the needs-you list), the health summary (its own switch,
// off by default, and AGENT.md's health.read set to run: never "ask" from a recap) and the weather (Settings' Weather
// switch, location already allowed). A source that fails is left out. Booked ahead, written again on each return to
// the front and at the background refresh (the same id replaces it), through the proactive gate, passive.
import Foundation
import UserNotifications
import AmikaCore

@MainActor
enum PhoneRecap {
    /// Books (or takes back) each recap's next ring.
    static func plan(settings: AmikaSettings, now: Date = Date()) async {
        var cal = Calendar.current
        cal.timeZone = .current
        let center = UNUserNotificationCenter.current()
        for kind in RecapKind.allCases {
            let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("amika-recap-\(kind.rawValue)-") }
            guard kind.enabled(UserDefaults.standard.object(forKey: kind.switchKey) as? Bool),
                  let ring = Recap.next(kind, after: now, calendar: cal) else {
                center.removePendingNotificationRequests(withIdentifiers: pending)
                PhoneProactive.forget(pending)
                continue
            }
            let inputs = await read(kind, ring: ring, settings: settings, cal: cal)
            let on: (RecapSection) -> Bool = { $0.enabled(UserDefaults.standard.object(forKey: $0.switchKey) as? Bool) }
            guard let recap = Recap.build(kind, at: ring, on: on, inputs: inputs, calendar: cal,
                                          flagged: PhoneHands.shared.flaggedTurns) else {  // crisis-late (hole 7)
                center.removePendingNotificationRequests(withIdentifiers: pending)
                PhoneProactive.forget(pending)
                continue
            }
            let item = ProactiveItem.recap(kind, text: recap.text, at: ring)
            let stale = pending.filter { $0 != item.id }
            center.removePendingNotificationRequests(withIdentifiers: stale)
            PhoneProactive.forget(stale)
            let verdict = PhoneProactive.admit(item, settings: settings,
                                               careEpisode: SpeaksFirstPhone.book.careEpisode(turn: nil, at: now))
            guard case .pass(_, let level, _) = verdict.decision else {
                center.removePendingNotificationRequests(withIdentifiers: [item.id])
                PhoneProactive.forget([item.id])
                continue
            }
            var note = ReminderNotification(identifier: item.id, fireDate: ring, title: "Amika", body: recap.text)
            note.interruption = level
            note.body = LockScreenWords.body(recap.text, keepOff: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey))
            // Review 52 re-check, MUST 3: committed once iOS took it, released when it did not
            let (content, trigger) = ReminderBooking.request(note)
            let styled = await PhoneMessageFace.styled(content, identifier: note.identifier)  // everywhere 1: her thread, her face
            _ = await PhoneProactive.book(UNNotificationRequest(identifier: note.identifier, content: styled, trigger: trigger))
            if !recap.failed.isEmpty {
                AmikaLog.app.info("recap: \(recap.failed.count, privacy: .public) source(s) left out")  // no words
            }
        }
    }

    /// Delete All: the recaps booked go (their notifications go with the rest of the wipe too).
    static func wipe() async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(RecapKind.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    // MARK: - The sections' sources

    private static func read(_ kind: RecapKind, ring: Date, settings: AmikaSettings, cal: Calendar) async -> RecapInputs {
        let policy = PhoneSoul.policy()
        let on: (RecapSection) -> Bool = { $0.enabled(UserDefaults.standard.object(forKey: $0.switchKey) as? Bool) }
        var inputs = RecapInputs(care: await PhoneTomorrow.sore())
        let day = cal.startOfDay(for: ring)
        let start = kind == .evening ? day : (cal.date(byAdding: .day, value: -6, to: day) ?? day)
        if on(.calendar), settings.calendarContext {
            let ahead = cal.date(byAdding: .day, value: kind == .evening ? 2 : 8, to: day) ?? ring
            inputs.calendar = await PhoneMorningDay.events(from: ring, to: ahead)
        }
        if on(.reminders), policy.gate("reminders") == .run {
            let fired = PhoneHands.shared.firedReminders(now: ring).filter { $0.fireAt >= start.timeIntervalSince1970 }
            let dueYet = PhoneHands.shared.ledger.items.filter {
                $0.kind == .reminder && $0.fireAt >= start.timeIntervalSince1970 && $0.fireAt <= ring.timeIntervalSince1970
            }
            inputs.reminders = .read((fired + dueYet.filter { b in !fired.contains { $0.id == b.id } }).map {
                RecapReminder(text: $0.text, done: PhoneNeedsYou.shared.closedReminder($0.id) || ReminderTapStore.isDone($0.id),
                              turnId: $0.turnId)
            })
        }
        if on(.health), policy.gate("health.read") == .run {
            inputs.health = await PhoneHealth.recap(from: start, to: ring, days: kind == .evening ? 1 : 7)
        }
        if on(.herSent) {  // her-messages step 4: who she texted, read from her log (never the words)
            inputs.herSent = .read(HerMessages.sent(PhoneHerMessages.shared.state.sentLog, for: kind, at: ring, calendar: cal))
        }
        if kind == .evening, on(.weather), settings.weatherContext, policy.gate("weather") == .run {
            let tomorrow = cal.date(byAdding: .day, value: 1, to: day) ?? ring
            inputs.weather = (await PhoneMorningDay.weather(on: tomorrow)).map { .read($0) } ?? .failed
        }
        return inputs
    }
}

/// Her morning line when they are up (AmikaCore MorningTrigger): the sleep data arriving, or "I'm up" from a wake-up or
/// Focus automation in Shortcuts. The morning booked today moves earlier (the same id), through the gate again.
@MainActor
enum PhoneMorningTrigger {
    static func happened(_ event: MorningTrigger.Event, settings: AmikaSettings, now: Date = Date()) async {
        var cal = Calendar.current
        cal.timeZone = .current
        let id = SpeaksFirstPlan.identifier(.morning, on: now, calendar: cal)
        let center = UNUserNotificationCenter.current()
        await SpeaksFirstPhone.refreshMornings(settings: settings, now: now)  // the day as it is now, before it moves
        guard let request = await center.pendingNotificationRequests().first(where: { $0.identifier == id }) else {
            // her-morning step 3: none booked for today: one made now, when the day holds something
            if case .woke = event { await SpeaksFirstPhone.wokeUnbooked(settings: settings, now: now, calendar: cal) }
            return
        }
        guard let trigger = request.trigger as? UNCalendarNotificationTrigger, let fixed = trigger.nextTriggerDate(),
              let ring = MorningTrigger.moved(fixed: fixed, by: event, now: now, calendar: cal) else { return }
        let item = ProactiveItem(id: id, kind: .morning, topic: "morning", text: request.content.body, at: ring, need: .normal)
        // never later than its fixed time (it only moves earlier); a release puts the fixed one back in the count
        let verdict = PhoneProactive.admit(item, settings: settings,
                                           careEpisode: SpeaksFirstPhone.book.careEpisode(turn: nil, at: now), latest: fixed)
        guard case .pass(let at, _, _) = verdict.decision else { return }  // held: it stays at its fixed time
        let moved = UNTimeIntervalNotificationTrigger(timeInterval: max(1, at.timeIntervalSince(now)), repeats: false)
        guard await PhoneProactive.book(UNNotificationRequest(identifier: id, content: request.content, trigger: moved)) else { return }
        _ = SpeaksFirstPhone.book.update { $0.moved(id, to: at) }  // opened at once, it is in Chat, not at its old time
        AmikaLog.app.info("morning moved to their waking")
    }

    /// On each return to the front and at the background refresh: last night's sleep, once it has arrived from the
    /// Watch, moves the morning (only with the health summary on and AGENT.md's health.read set to run).
    static func checkSleep(settings: AmikaSettings, now: Date = Date()) async {
        guard RecapSection.health.enabled(UserDefaults.standard.object(forKey: RecapSection.health.switchKey) as? Bool),
              PhoneSoul.policy().gate("health.read") == .run,
              let ended = await PhoneHealth.lastSleepEnd(before: now) else { return }
        await happened(.sleepEnded(ended), settings: settings, now: now)
    }
}
