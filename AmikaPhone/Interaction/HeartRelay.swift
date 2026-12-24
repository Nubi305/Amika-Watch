// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import SwiftUI
import UIKit
import UserNotifications
import WatchConnectivity
import AmikaCore

/// Heart & rituals on the iPhone (docs/MOMENTS.md): a relay, nothing more. moment_request from the Watch goes to the
/// Bridge (POST /moments/claim, whose scheduler holds the only proactive count; or GET /moments/morning on demand)
/// and comes back as one moment_push. health_update goes on to /health-context only with Health Context on.
/// The decisions are AmikaCore MomentRelay's (tested).
@MainActor
enum HeartRelay {
    /// PhoneModel's relay hands every message it does not handle itself. True when it was a heart message.
    @discardableResult
    static func handle(_ message: WCMessage, model: PhoneModel) -> Bool {
        switch message {
        case .momentRequest(let ask):
            Task {
                let client = try? model.client()
                let push = await MomentRelay.answer(ask, now: Date(), settings: model.settings, claim: { request in
                    guard let client else { throw BridgeError.unreachable("no Bridge set up") }
                    return try await client.claimMoment(request)
                }, morning: {
                    guard let client else { throw BridgeError.unreachable("no Bridge set up") }
                    return try await client.morningBrief(sleepMinutes: ask.sleepMinutes)
                })
                PhoneConnectivityManager.shared.sendOrQueue(.momentPush(push))
            }
            return true
        case .healthUpdate(let update):
            guard let request = MomentRelay.healthContext(update, settings: model.settings) else { return true }
            Task { _ = try? await model.client().sendHealthContext(request) }
            return true
        default:
            return false
        }
    }
}

/// Settings: one toggle per moment (default on). Synced to the Watch and the Bridge with the rest of the settings.
struct MomentsSettingsSection: View {
    @Bindable var model: PhoneModel
    /// speaks-first: the notification of her first word says only that she has a word for the person (phone-local).
    @AppStorage(LockScreenWords.keepOffKey) private var keepWordsOff = false
    /// remind-me: "Her reminders on the Lock Screen: show / hide the words" ("show", "hide"; unset: iOS's Show Previews).
    @AppStorage(HerReminder.wordsKey) private var reminderWords: String?
    /// remind-me item 4: "She asks how your errands went" (on by default; off takes back an ask already booked).
    @AppStorage(HowItWent.switchKey) private var asksHowItWent = HowItWent.enabledDefault
    /// research idea #7: her evening and weekly recaps, and their sections (the health summary off by default).
    @AppStorage(RecapKind.evening.switchKey) private var eveningRecap = RecapKind.enabledDefault
    @AppStorage(RecapKind.weekly.switchKey) private var weeklyRecap = RecapKind.enabledDefault
    @AppStorage(RecapSection.calendar.switchKey) private var recapCalendar = RecapSection.calendar.defaultOn
    @AppStorage(RecapSection.reminders.switchKey) private var recapReminders = RecapSection.reminders.defaultOn
    @AppStorage(RecapSection.health.switchKey) private var recapHealth = RecapSection.health.defaultOn
    @AppStorage(RecapSection.weather.switchKey) private var recapWeather = RecapSection.weather.defaultOn
    @AppStorage(RecapSection.herSent.switchKey) private var recapHerSent = RecapSection.herSent.defaultOn
    /// Round 3: birthdays and our dates (on by default), and contacts' birthdays (off until they turn it on).
    @AppStorage(PhoneBirthdays.switchKey) private var remindDates = true
    @AppStorage(PhoneBirthdays.contactsKey) private var datesFromContacts = false
    /// her-morning step 4: her visit to the Lock Screen (off until they turn it on), and its time.
    @AppStorage(LockVisit.switchKey) private var lockVisit = false
    /// speaks-up (D-27851): her lines about things they told her; one switch, on by default.
    @AppStorage(SpeaksFirstPlan.eventLinesKey) private var eventLines = SpeaksFirstPlan.eventLinesDefault
    @AppStorage(LockVisit.minutesKey) private var visitMinutes = LockVisit.defaultMinutes
    /// iOS's Show Previews is "Never" (read when the section shows): the switch's default.
    @State private var iosHidesPreviews = false

    private var visitTime: Binding<Date> {
        Binding(get: { Calendar.current.date(bySettingHour: visitMinutes / 60, minute: visitMinutes % 60, second: 0, of: Date()) ?? Date() },
                set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                       visitMinutes = (c.hour ?? 8) * 60 + (c.minute ?? 0) })
    }

    private var showsReminderWords: Binding<Bool> {
        Binding(get: { !HerReminder.hidesWords(setting: reminderWords, iosShowsPreviews: !iosHidesPreviews, keepOffAll: false) },
                set: { reminderWords = $0 ? HerReminder.showWords : HerReminder.hideWords
                       Task { await PhoneHands.shared.rewritePending() } })  // what is booked takes the new words
    }

    /// The dial: choosing a preset also sets the day's count to the preset's (the Stepper then moves it, 0 to 12).
    private var dialPreset: Binding<ProactiveDial> {
        Binding(get: { model.settings.proactiveDial },
                set: { model.settings.proactiveDial = $0; model.settings.proactiveBudget = $0.budget })
    }

    var body: some View {
        Section {
            Toggle("Morning greeting", isOn: $model.settings.momentMorning)
                .accessibilityIdentifier("momentMorningToggle")
            Text(SpeaksFirstPlan.morningLine(on: model.settings.momentMorning))  // care-after: what it does to the check-in
                .font(.footnote)
                .foregroundStyle(.amikaText)
                .accessibilityIdentifier("momentMorningCheckInLine")
            Toggle(SpeaksFirstPlan.eventLinesTitle, isOn: $eventLines)  // speaks-up: what it does now, in either state
                .accessibilityIdentifier("speaksUpToggle")
            Text(SpeaksFirstPlan.eventLinesFooter(on: eventLines))
                .font(.footnote)
                .foregroundStyle(.amikaText)
                .accessibilityIdentifier("speaksUpLine")
            Toggle(LockVisit.switchTitle, isOn: $lockVisit)
                .accessibilityIdentifier("lockVisitToggle")
            if lockVisit {
                DatePicker(LockVisit.timeTitle, selection: visitTime, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("lockVisitTime")
            }
            NavigationLink(WakeGuide.title) { WakeGuideScreen() }
                .accessibilityIdentifier("wakeGuideLink")
            // steal #9: one dial for how forward she is; a preset sets the day's count, which they can set to any of
            // 0 to 12 (D-27809's budget, default 4; review-64)
            Picker("How forward she is", selection: dialPreset) {
                ForEach(ProactiveDial.allCases, id: \.self) { dial in
                    Text(dial.title).tag(dial)
                }
            }
            .accessibilityIdentifier("proactiveDialPicker")
            Stepper("Speaks first: \(ProactiveBudget.clamped(model.settings.proactiveBudget)) a day",
                    value: $model.settings.proactiveBudget, in: ProactiveBudget.range)
                .accessibilityIdentifier("proactiveBudgetStepper")
            Text(ProactiveBudget.line(model.settings.proactiveBudget, mornings: model.settings.momentMorning) + " " + model.settings.proactiveDial.waitLine)
                .font(.footnote)
                .foregroundStyle(.amikaText)
            Toggle("Keep her words off the locked screen", isOn: $keepWordsOff)
                .accessibilityIdentifier("keepWordsOffLockScreenToggle")
            Toggle(HerReminder.switchTitle, isOn: showsReminderWords)
                .disabled(keepWordsOff)  // the switch above keeps every word of hers off; this one then has no say
                .accessibilityIdentifier("herReminderWordsToggle")
            Toggle(HowItWent.switchTitle, isOn: $asksHowItWent)
                .accessibilityIdentifier("asksHowItWentToggle")
            Toggle(PhoneBirthdays.switchTitle, isOn: $remindDates)
                .accessibilityIdentifier("remindDatesToggle")
            if remindDates {
                Toggle(PhoneBirthdays.contactsTitle, isOn: $datesFromContacts)
                    .accessibilityIdentifier("datesFromContactsToggle")
            }
            Toggle(RecapKind.evening.switchTitle, isOn: $eveningRecap)
                .accessibilityIdentifier("eveningRecapToggle")
            Toggle(RecapKind.weekly.switchTitle, isOn: $weeklyRecap)
                .accessibilityIdentifier("weeklyRecapToggle")
            if eveningRecap || weeklyRecap {
                Toggle("Recap: \(RecapSection.calendar.title)", isOn: $recapCalendar)
                    .accessibilityIdentifier("recapCalendarToggle")
                Toggle("Recap: \(RecapSection.reminders.title)", isOn: $recapReminders)
                    .accessibilityIdentifier("recapRemindersToggle")
                Toggle("Recap: \(RecapSection.health.title)", isOn: $recapHealth)
                    .accessibilityIdentifier("recapHealthToggle")
                Toggle("Recap: \(RecapSection.weather.title)", isOn: $recapWeather)
                    .accessibilityIdentifier("recapWeatherToggle")
                Toggle("Recap: \(RecapSection.herSent.title)", isOn: $recapHerSent)
                    .accessibilityIdentifier("recapHerSentToggle")
            }
            Toggle("Heart check-in", isOn: $model.settings.momentStress)
                .accessibilityIdentifier("momentStressToggle")
            Toggle("Bedtime wind-down", isOn: $model.settings.momentBedtime)
                .accessibilityIdentifier("momentBedtimeToggle")
        } header: {
            Text("Moments").foregroundStyle(.amikaText)
        } footer: {
            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                Text(MomentText.limitFooter).foregroundStyle(.amikaText)
                Text(SpeaksFirstPlan.footer).foregroundStyle(.amikaText)  // speaks-first
                if lockVisit { Text(LockVisit.footer).foregroundStyle(.amikaText) }
                Text(WakeGuide.focus).foregroundStyle(.amikaText)  // her-morning step 5
            }
        }
        .task {  // remind-me: the switch's default is iOS's Show Previews
            iosHidesPreviews = await UNUserNotificationCenter.current().notificationSettings().showPreviewsSetting == .never
        }
        .onChange(of: keepWordsOff) { Task { await PhoneHands.shared.rewritePending() } }
        .onChange(of: [eveningRecap, weeklyRecap, recapCalendar, recapReminders, recapHealth, recapWeather, recapHerSent]) {
            Task { await PhoneRecap.plan(settings: model.settings) }  // research idea #7: booked or taken back now
        }
        .onChange(of: [lockVisit ? 1 : 0, visitMinutes, keepWordsOff ? 1 : 0]) {
            Task { await PhoneLockVisit.plan(settings: model.settings) }
        }
        .onChange(of: remindDates) { _, on in
            if !on { datesFromContacts = false }  // review-53: the contacts switch goes off with it
            Task { await PhoneBirthdays.pass() }  // round 3: booked or taken back now
        }
        .onChange(of: datesFromContacts) { _, on in Task { await PhoneBirthdays.contactsSwitched(on) } }  // iOS asks here
        .onChange(of: asksHowItWent) { _, on in
            guard !on else { return }
            let book = SpeaksFirstPhone.book, now = Date()
            book.cancel(HowItWent.stale(ledger: book.ledger, now: now, closed: { _ in false }, on: false), now: now)
        }
    }
}

/// D-62: the bedtime wind-down on the iPhone, only when no Watch app is installed (the Watch plans its own; one
/// sender, never both). One repeating local notification at the start of quiet hours with the fixed text; no
/// category (those are the alerts piece's). Planned again at launch, when settings change and when the Watch's state
/// changes. Delete All removes every pending request (PhoneModel.wipeThisPhone). Through the one proactive gate, asked at
/// each plan: a care episode takes it back until a later one.
@MainActor
enum BedtimePhone {
    /// `settings` nil: the saved ones (PhoneModel's "amika.settings"), the defaults when none are saved yet.
    static func plan(settings given: AmikaSettings? = nil) {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        let saved = UserDefaults.standard.data(forKey: "amika.settings").flatMap { try? JSONDecoder().decode(AmikaSettings.self, from: $0) }
        let settings = given ?? saved ?? AmikaSettings()
        var paired = false
        var installed = false
        if WCSession.isSupported(), WCSession.default.activationState == .activated {
            paired = WCSession.default.isPaired
            installed = WCSession.default.isWatchAppInstalled
        }
        apply(BedtimeSchedule.plan(settings: settings, device: .phone(paired: paired, watchAppInstalled: installed),
                                   memory: memory(), now: Date(), calendar: .current,
                                   gate: { PhoneProactive.judge($0, settings: settings) }))
        if paired, installed { tellWatch(settings) }
    }

    /// The Watch sends its own, one night at a time, and only one the gate here passed: its word goes at every plan (launch,
    /// settings, a flagged turn, the nightly pass, a Focus starting or ending).
    private static func tellWatch(_ settings: AmikaSettings) {
        PhoneConnectivityManager.shared.pushWindDown(WindDownWord.make(settings: settings, now: Date(), calendar: .current, focus: PhoneProactive.focus,
                                                                       flagged: SpeaksFirstPhone.book.ledger.lastFlaggedAt,
                                                                       gate: { PhoneProactive.judge($0, settings: settings) }))
    }

    /// Delete All on the iPhone, after its stores and pending requests are gone: the defaults (bedtime on) are the
    /// settings now, so the wind-down is planned at once, not at the next settings save (review NB2). With a Watch
    /// app there is nothing to plan here; the Watch does the same after its own wipe.
    static func planAfterDeleteAll() {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        var paired = false
        var installed = false
        if WCSession.isSupported(), WCSession.default.activationState == .activated {
            paired = WCSession.default.isPaired
            installed = WCSession.default.isWatchAppInstalled
        }
        apply(BedtimeSchedule.afterDeleteAll(device: .phone(paired: paired, watchAppInstalled: installed), now: Date(), calendar: .current))
        if paired, installed { tellWatch(AmikaSettings()) }
    }

    private static let memoryKey = "amika.moments.bedtime"

    private static func memory() -> BedtimeMemory {
        UserDefaults.standard.data(forKey: memoryKey).flatMap { try? JSONDecoder().decode(BedtimeMemory.self, from: $0) } ?? BedtimeMemory()
    }

    /// Removes by name, then adds (review NB3: no listing, nothing to race).
    private static func apply(_ plan: BedtimePlan) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: plan.remove)
        for notice in plan.requests {
            let content = UNMutableNotificationContent()
            content.title = notice.title
            content.body = notice.body
            content.sound = .default
            content.threadIdentifier = "Amika"
            content.interruptionLevel = .active
            content.userInfo = notice.userInfo
            PhoneProactive.mark(content, .bedtime)
            var parts = DateComponents()
            parts.hour = notice.hour
            parts.minute = notice.minute
            parts.weekday = notice.weekday
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
            center.add(UNNotificationRequest(identifier: notice.requestIdentifier, content: content, trigger: trigger))
        }
        if let data = try? JSONEncoder().encode(plan.memory) { UserDefaults.standard.set(data, forKey: memoryKey) }
    }
}

/// speaks-first (docs/briefs/speaks-first.md): her own first words from this iPhone alone. AmikaCore's SpeaksFirstPlan
/// says what may be booked (at most 2 a day, never in quiet hours, nothing after a crisis-flagged turn until one the
/// full screen read clear, a follow-up asked once); SpeaksFirstWriter has her mind write each line (giving way to any
/// turn of theirs) and its gate pass it; SpeaksFirstBook keeps her booked words, files a line into her history and memory
/// once it has rung (never before), and forgets them. With a Mac that answered in the last day its scheduler counts
/// and this books nothing. Her mind runs in the foreground only, so lines are written while the app is open and idle.
/// Not measured: any of it on a device; how often the app is opened in time.
@MainActor
enum SpeaksFirstPhone {
    /// The notification center as the book uses it.
    final class Center: SpeaksFirstNotifier, @unchecked Sendable {
        func removePending(_ ids: [String]) {
            guard !ids.isEmpty else { return }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
        func removeDelivered(_ ids: [String]) {
            guard !ids.isEmpty else { return }
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    nonisolated static let book = SpeaksFirstBook(defaults: UserDefaults.standard, notifier: Center())
    /// When the Mac last answered (health or a turn): it counts for SpeaksFirstPlan.macWindow after.
    private static let macAnsweredKey = "amika.speaksFirst.macAnsweredAt"
    private static var writing = false
    private static var lastWrite: Date?
    /// A write at most this often while the app stays open (each one is a turn of her model).
    private static let writeEvery: TimeInterval = 30 * 60
    /// The app's model, for Chat (her rung lines go in before their words).
    private static weak var model: PhoneModel?

    /// A turn of the person's begins (every reports.begin in PhoneModel), before its screen tells the door: the care
    /// episode as it stands is kept for that turn's lookups (SpeaksFirstBook.turnBegins; the lead's re-review of 5cc53ee).
    static func turnBegins(_ turnId: String, now: Date = Date()) { book.turnBegins(turnId, at: now) }

    /// A reading of the person's words (PhoneModel's screen, or the Bridge's flag): a flag cancels every pending line
    /// of hers at once; a clear reading by the full screen lifts the hold; anything else leaves it.
    /// A backup flag (the Bridge's card, the phrase backstop, a verdict read outside the door): it sets the hold, and
    /// is not counted (the door's tell counts the turn).
    /// `care`, `turn`: the flag's notice and its turn, where the caller has them (SpeaksFirstLedger.turnEnded, `turnOnly`); no notice: the phrases flagged.
    static func turnRead(_ reading: SpeaksFirstReading, at date: Date = Date(), care: CareNotice? = nil, turn: String? = nil) {
        let told = (turn ?? doorClock.toldTurn(at: date)).map { book.ledger.flagTold($0, care: care) } ?? false
        book.turnEnded(reading, at: date, counted: false, turnOnly: care?.startsEpisode == false,
                       fixedLine: care?.answersWithTheFixedLine ?? true, turn: turn, told: told)
        if reading == .flagged { PhoneTomorrow.clear() }  // her-morning: nothing she got ready outlives a flag
        if reading == .flagged { Task { await planCheckIn() } }  // the next morning's check-in is booked now
        AliveCareSource.refresh()  // her face and body keep care from this frame
    }

    private static var doorClock = SpeaksFirstDoorClock()

    /// watch-alone (review-69): the Watch flagged their words with no iPhone, and says when they were said. It does what a
    /// flag like it does here (SpeaksFirstLedger.flaggedOnWatch), from that time, whether or not the words ever come.
    /// In her ledger when this returns; the caller then runs `planCheckIn`.
    static func watchFlagged(_ flag: WatchCareFlag, now: Date = Date()) {
        guard book.flaggedOnWatch(flag, at: now) else { return }
        PhoneNeedsYou.shared.flagged(flag.id)
        AliveCareSource.refresh()
    }

    /// Runs a Watch turn: when the Watch told its flag before, its own flag here is no new one (it would move the check-in).
    static func watchTurn(_ id: String, _ work: () async -> Void) async {
        guard book.flagTold(id) else { return await work() }
        doorClock.toldTurnBegins(id, at: Date())
        await work()
        doorClock.toldTurnEnds(id, at: Date())
    }

    /// A Watch Talk or typed line was said at `timestamp` (the Watch's clock), told as it arrives: queued on the wrist
    /// it can come an hour later, and words said before the check-in rang are no answer to it.
    static func watchSaid(_ turnId: String, at timestamp: TimeInterval) {
        doorClock.said(turnId, at: Date(timeIntervalSince1970: timestamp))
    }

    /// The turn door's tell (PhoneModel `onScreened`): every person's turn, all six sources, read once (and again
    /// after unknown). Timed by the turn's first tell (SpeaksFirstDoorClock). The door's verdict as it is: held on
    /// flagged and unknown, lifted on clear, which the door gives only from the model screen in time (round 32).
    /// `source`: Siri and Shortcuts never answer a check-in; the Watch does once it rang, by when the words were said
    /// (TurnDoor.Source.care, `watchSaid`).
    /// `words`: their words of the turn, as Chat has them; an ask for space (SpeaksFirstSpace's closed list) holds every
    /// first word, the fixed check-in too, until they speak again. No words (not in Chat): the space hold stays as it is.
    static func screened(_ turnId: String, _ screened: TurnDoor.Screened, source: TurnDoor.Source, words: String? = nil,
                         now: Date = Date()) {
        let at = doorClock.time(turnId, now: now)
        PhoneTomorrow.talked(turnId, at: at)
        var (turnOnly, fixedLine, told) = (false, true, false)
        if case .flagged(let care) = screened {
            (turnOnly, fixedLine, told) = (!care.startsEpisode, care.answersWithTheFixedLine, book.ledger.flagTold(turnId, care: care))
        }
        book.turnEnded(SpeaksFirstReading.door(screened), at: at, asksSpace: words.map(SpeaksFirstSpace.asks), source: source,
                       saidAt: doorClock.saidAt(turnId), turnOnly: turnOnly, fixedLine: fixedLine, turn: turnId, told: told)
        if let words { book.heard(words, at: at, calendar: .current) }  // a line about a thing they told or called off goes
        // round 3: birthdays and our dates, read against this turn's own time; a flagged turn tells nothing, and a
        // flag on a turn drops what it told (D-67001: crisis-late's late-flag entry calls dropTurn once it lands)
        switch screened {
        case .clear: if let words { PhoneBirthdays.heard(words, turnId: turnId, at: at) }
        case .flagged:
            PhoneTomorrow.clear()  // her-morning: nothing she got ready outlives a flag
            PhoneBirthdays.dropTurn(turnId)
            PhoneHabits.shared.dropTurn(turnId)  // a habit that turn named goes too
            PhoneHerNotes.dropTurn(turnId)  // and a note she took from that turn
        case .unknown: break
        }
        if case .flagged = screened { Task { await planCheckIn() } }  // the next morning's check-in is booked now
        AliveCareSource.refresh()  // her face and body keep care from this turn's start (no clips, no cues)
    }

    /// Whether care holds now for all she starts on her own: her face and body (AliveCareSource: no clips, no cues, the
    /// calm idle), the greeting on open, her wander, her wave and her call. The care EPISODE, not the hold: one clear
    /// turn after a flag lifts the hold, but she stays calm until the check-in is answered (review-64 MUST 1, care-after;
    /// AliveConditions.care(ledger:at:) is the same reading of the ledger).
    static func careEpisode(at now: Date = Date()) -> Bool { book.careEpisode(turn: nil, at: now) }

    /// The Mac answered: its scheduler counts again, and the phone's pending lines go (never two counters), but not a
    /// hard moment's check-in, which the Mac never sends.
    static func macAnswered(now: Date = Date()) {
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: macAnsweredKey)
        book.macAnswered(now: now)
    }

    static func macCounts(model: PhoneModel, now: Date) -> Bool {
        let at = UserDefaults.standard.object(forKey: macAnsweredKey) as? Double
        return SpeaksFirstPlan.macCounts(bridgeSet: !model.apiKey.isEmpty, lastAnswered: at.map { Date(timeIntervalSince1970: $0) }, now: now)
    }

    /// memory-see's Forget of a thing she holds: every line of hers about it goes (pending, on screen, kept words).
    static func forget(threadKey: String) { book.forget(threadKey: threadKey) }

    #if canImport(MindLlama)
    /// Her turn files her rung lines before each turn of theirs, whichever path it came by (BrainPhoneTurn.hisTurnBegins).
    private static func attach(_ turn: BrainPhoneTurn) {
        guard turn.hisTurnBegins == nil else { return }
        turn.inCare = { book.careWords(turn: $0, at: Date()) }  // care-after: her turns keep the care tone until it ends
        turn.careAsks = { book.askDue(turn: $0, at: Date()) }  // no check-in was booked: her reply asks how they are, once
        turn.emergency = { CareReply.emergency(saved: UserDefaults.standard.data(forKey: "amika.settings")) }  // the number the card shows, read as she says it
        turn.herReply = { book.herReply($0, at: Date()) }
        turn.hisTurnBegins = { session in
            let filed = book.fileRung(now: Date(), into: session)
            if !filed.isEmpty { Task { @MainActor in addToChat(filed) } }
        }
    }
    #endif

    /// Her lines that rang, in Chat at their ring time (before their words that came after).
    private static func addToChat(_ filed: [SpeaksFirstBooking]) {
        model?.addHerRungLines(filed.map { (id: $0.identifier, text: $0.text, at: $0.fireDate) })
    }

    /// Her lines that have rung go into her history, her memory and Chat now (the app came to the front, one of them
    /// was shown with the app open, or they tapped Reply).
    static func fileRung(model: PhoneModel, now: Date = Date()) async {
        self.model = model
        #if canImport(MindLlama)
        guard let turn = PhoneHerMind.shared.turn else { return }
        attach(turn)
        PhoneProactive.readRung(now: now)  // what has rung is read: a new line no longer replaces it
        // Review 52: a morning line that rang with no fresh facts speaks the day read now, never facts from before.
        for b in MorningFresh.staleRung(book.ledger, now: now) {
            guard let greeting = b.greeting else { continue }
            let (facts, read) = await PhoneTomorrow.morning(ring: b.fireDate, settings: model.settings)
            guard !PhoneIntentDoor.deleting else { return }
            let text = MorningDay.line(greeting, facts: facts, ring: b.fireDate, timeZone: .current,
                                       careEpisode: book.careEpisode(turn: nil, at: Date()),
                                       fahrenheit: Locale.current.measurementSystem == .us)
            _ = book.update { $0.rewrote(b.identifier, text: text, factsAt: max(read, b.fireDate)) }
        }
        addToChat(await book.fileRung(now: now, turn: turn))
        #endif
    }

    /// The Reply on her notification: her line first (it rang), then the person's words as a turn through the turn
    /// door (`.reply`: the same steps as Send, and its screen tells her care hold); their draft stays.
    static func reply(_ text: String, model: PhoneModel) async {
        await fileRung(model: model)
        _ = await model.turn(text: text, pcm: nil, source: .reply)
    }

    /// A hard moment's check-in waits, or is about to be booked: the hourly lines leave it room.
    static func checkInWaits(now: Date) -> Bool {
        let ledger = book.ledger
        return ledger.pending(at: now).contains { $0.kind == .checkIn } || (ledger.careEpisode(at: now) && ledger.checkInDue())
    }

    private static var planningCheckIn = false, planCheckInAgain = false

    /// A hard moment's check-in, on its own path (R-27805): booked as soon as anything flags a turn, and looked at again
    /// whenever the app is in front or its settings change. It needs no mind of hers, no app on screen and no place in
    /// the day: no count, cooldown, pause between writes or counting Mac stops it. Never asks for notifications here
    /// (a crisis card may be on screen; writeAhead asks later): without them she asks in her reply (SpeaksFirstBook.askDue).
    static func planCheckIn() async {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), !PhoneIntentDoor.deleting else { return }
        guard !planningCheckIn else { planCheckInAgain = true; return }
        planningCheckIn = true
        defer { planningCheckIn = false }
        repeat {
            planCheckInAgain = false
            await planCheckInOnce(now: Date())
        } while planCheckInAgain && !PhoneIntentDoor.deleting
    }

    private static func planCheckInOnce(now: Date) async {
        let settings = model?.settings ?? PhoneModel.loadSettings()
        let center = UNUserNotificationCenter.current()
        // Morning greeting went off, or its minute is inside quiet hours now
        let stale = SpeaksFirstPlan.staleCheckIn(now: now, calendar: .current, settings: settings, ledger: book.ledger)
        PhoneProactive.forget(stale)
        book.cancel(stale, now: now)
        guard !book.ledger.modelOnly else { return }  // a flag only a model gave: the plan books its check-in (writeAhead)
        if let waiting = book.ledger.pending(at: now).first(where: { $0.kind == .checkIn }) {
            let held = await center.pendingNotificationRequests().contains { $0.identifier == waiting.identifier }
            guard !held, await PhoneOnboarding.alreadyAllowed(), waiting.fireDate > Date() else { return }
            PhoneProactive.forget([waiting.identifier])  // iOS no longer has it: booked again below
            book.cancel([waiting.identifier], now: now)
        }
        let ledger = book.ledger
        guard ledger.careEpisode(at: now), await PhoneOnboarding.alreadyAllowed(),
              let slot = SpeaksFirstPlan.checkInSlot(now: now, calendar: .current, settings: settings, ledger: ledger) else { return }
        let item = ProactiveItem.speaksFirst(slot, text: SpeaksFirstCheckIn.text)
        guard case .pass(_, let level, _) = PhoneProactive.admit(item, settings: settings, careEpisode: true, now: now).decision else { return }
        let ways = HourlyRuntime.givesWay(pending: await center.pendingNotificationRequests().map(\.identifier), checkIn: slot.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ways)
        await schedule(slot, text: SpeaksFirstCheckIn.text, raw: "", hers: true, now: now, level: level)
        if book.ledger.lastFlaggedAt != ledger.lastFlaggedAt {  // flagged again while iOS answered: it waits from that one
            PhoneProactive.forget([slot.identifier])
            book.cancel([slot.identifier], now: now)
            planCheckInAgain = true
        }
    }

    /// While the app is in front and she is not talking: what the plan allows, written by her mind and booked.
    static func writeAhead(model: PhoneModel, now: Date = Date()) async {
        self.model = model
        await planCheckIn()  // care-after: before anything that may hold her own lines back
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), !writing else { return }
        guard UIApplication.shared.applicationState == .active, !model.streaming.isBusy, !model.phoneTurnActive else { return }
        await refreshMornings(settings: model.settings, now: now)  // review 52: every time the app is in front, not only per write
        if let lastWrite, now.timeIntervalSince(lastWrite) < writeEvery { return }
        #if canImport(MindLlama)
        PhoneHerMind.shared.prepareIfReady()
        guard let turn = PhoneHerMind.shared.turn else { return }  // her mind is not here yet: nothing of hers
        attach(turn)
        writing = true
        defer { writing = false }
        let store = (turn.session.memory as? MemoryStoreBrainMemory)?.store
        // An ask her memory has since recorded as moved, called off or settled goes silently (read-only).
        if let threads = try? store?.threads() { book.checkAsks(threads: threads, now: now) }
        // remind-me item 4: one "Did you …?" about a reminder they set and never closed (HowItWent); an ask booked for
        // one they have closed since goes first.
        let needsYou = PhoneNeedsYou.shared
        let asksOn = HowItWent.enabled(UserDefaults.standard.object(forKey: HowItWent.switchKey) as? Bool)
        // crisis-late (hole 7): an ask about a booking a flagged turn made goes as a closed one's does
        let closedOrFlagged: (String) -> Bool = { needsYou.closedReminder($0) || PhoneHands.shared.undoneBookings.contains($0) }
        let staleAsks = HowItWent.stale(ledger: book.ledger, now: now, closed: closedOrFlagged, on: asksOn)
        PhoneProactive.forget(staleAsks)
        book.cancel(staleAsks, now: now)
        let hideWords = await PhoneHands.shared.herStyle(now: now).hideWords
        let sore = await PhoneTomorrow.sore()
        let howItWent = HowItWent.slot(fired: PhoneHands.shared.firedReminders(now: now), closed: closedOrFlagged,
                                       ledger: book.ledger, now: now, calendar: .current, settings: model.settings,
                                       hideWords: hideWords, on: asksOn, flaggedTurns: PhoneHands.shared.flaggedTurns, care: sore)
        let decision = SpeaksFirstPlan.decide(now: now, calendar: .current, settings: model.settings, ledger: book.ledger,
                                              thread: store.flatMap { SpeaksFirstWriter.eveningThread($0, now: now, calendar: .current,
                                                                                                      asked: book.ledger.askedKeys,
                                                                                                      ledger: book.ledger) },
                                              macCounts: macCounts(model: model, now: now),  // a Mac that answers keeps the one count
                                              // speaks-up (D-27851): her lines about their things, on unless switched off
                                              eventLines: SpeaksFirstPlan.eventLines(UserDefaults.standard.object(forKey: SpeaksFirstPlan.eventLinesKey) as? Bool),
                                              afterFlag: .checkIn,  // crisis-reach's rule 3: one fixed check-in an episode
                                              spaceAsked: store.map(SpeaksFirstWriter.askedForSpace) ?? false,
                                              // round 4: each dated thing of theirs within 7 days books its own mornings
                                              eventDays: store.map { SpeaksFirstWriter.eventDays($0, now: now, calendar: .current) } ?? [],
                                              howItWent: howItWent,
                                              spent: { PhoneProactive.spent(on: $0, now: now) })  // D-66001: the gate's one budget
        if decision.cancelPending {
            PhoneProactive.forget(book.ledger.pending(at: now).filter { $0.kind != .checkIn }.map(\.identifier))
            book.cancelPending(now: now, keepingCheckIn: true)
        }
        PhoneProactive.forget(decision.cancel)
        book.cancel(decision.cancel, now: now)  // a line an earlier build booked about their things; yields to an ask
        book.dropAsks(decision.dropAsks, now: now)
        guard !decision.slots.isEmpty, await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return }
        var gaveWay = false
        for slot in decision.slots {
            if slot.kind == .checkIn, !book.ledger.modelOnly { await planCheckIn(); continue }  // notifications were allowed just now: its own path books it
            // her visit to the Lock Screen greets them that morning: nothing for her mind to write
            if slot.kind == .morning, !PhoneProactive.ledger.greetings(.visit, on: slot.fireDate, calendar: .current, now: now).isEmpty { continue }
            let written = await SpeaksFirstWriter.write(slot, turn: turn, now: now, calendar: .current, clock: HourClock.preferred(),
                                                        asked: book.ledger.askedKeys, ledger: book.ledger)
            if written.yielded { gaveWay = true; break }  // they talked: tried again when she is idle
            if !written.closed.isEmpty { book.update { $0.close(written.closed, at: now) } }  // read as not standing: stays closed
            // A flag, Delete All or the Mac answering while she wrote: nothing is booked.
            // (After a flag only a model gave its check-in is the one line, while it is still due.)
            let ledger = book.ledger
            let allowed = !ledger.modelOnly ? !ledger.careEpisode(at: Date()) : slot.kind == .checkIn ? ledger.checkInDue() : !ledger.careHold
            guard allowed, PhoneHerMind.shared.turn === turn, !macCounts(model: model, now: Date()) else { break }
            if slot.kind == .followUp, written.text == nil, written.pick != nil, let key = slot.thread?.key,
               book.update({ $0.dropped(threadKey: key, day: HourlyMute.dayKey(now, calendar: .current)) }) {
                try? store?.markAsked(key: key)  // dropped on two days: given up
            }
            guard var text = written.text else { continue }
            var greeting: String?
            var factsAt: Date?
            if slot.kind == .morning {
                // remind-me item 2: the day after her morning line (rule-built, 0 tokens to her prompt), from the
                // tools that are on; nothing in a care episode. Checked again after the reads: a flag stops it.
                // Review 52: only when it rings within 24 h (MorningFresh); further ahead it says her greeting only,
                // and refreshMornings or the opening adds the day read then.
                greeting = text
                let read = Date()
                if MorningFresh.addsFacts(ring: slot.fireDate, now: read) {
                    let (facts, readAt) = await PhoneTomorrow.morning(ring: slot.fireDate, settings: model.settings)
                    let ledger = book.ledger
                    guard ledger.modelOnly ? !ledger.careHold : !ledger.careEpisode(at: Date()), PhoneHerMind.shared.turn === turn else { break }
                    text = MorningDay.line(text, facts: facts, ring: slot.fireDate, timeZone: .current,
                                           careEpisode: book.careEpisode(turn: nil, at: Date()),
                                           fahrenheit: Locale.current.measurementSystem == .us)
                    factsAt = readAt
                }
            }
            // The one proactive gate (research idea #4): the window, the local day's budget, repeats, a snooze, a care
            // episode; the check-in always passes (R-2200). A held line is not booked; the plan offers it again later.
            // Ruling D-66001: a wait is booked at its time, within the slot's own day (the next day books its own).
            let dayEnd = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: written.slot.fireDate))
            let verdict = PhoneProactive.admit(ProactiveItem.speaksFirst(written.slot, text: text), settings: model.settings,
                                               careEpisode: book.careEpisode(turn: nil, at: Date()), latest: dayEnd)
            guard case .pass(let at, let level, _) = verdict.decision else { continue }
            var slot = written.slot
            slot.fireDate = at
            await schedule(slot, text: text, raw: written.raw, hers: written.hers, now: now,
                           about: written.pick?.source.text, aboutOn: written.pick?.source.eventOn, level: level,
                           greeting: greeting, factsAt: factsAt, topic: written.topic, aboutKey: written.aboutKey)
        }
        if !gaveWay { lastWrite = now }
        #endif
    }

    /// Review 52 (stale morning facts): her morning lines that now ring within 24 h, written with her greeting only or
    /// with facts 6 h old (MorningFresh.due), get the day read now. The notification is added again under its own id
    /// with its own trigger and interruption level (iOS replaces it; if it does not, the one booked stays) and the
    /// ledger's words follow. Nothing in a care episode (her line keeps its greeting) or while Delete All runs.
    /// `olderThan` 0: the nightly pass has just read the day (PhoneTomorrow.night), with no app open.
    static func refreshMornings(settings: AmikaSettings, now: Date, olderThan: TimeInterval = MorningFresh.refreshAfter) async {
        let due = MorningFresh.due(book.ledger, now: now, olderThan: olderThan)
        guard !due.isEmpty, !book.careEpisode(turn: nil, at: now), !PhoneIntentDoor.deleting else { return }
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        for b in due {
            guard let greeting = b.greeting, let request = pending.first(where: { $0.identifier == b.identifier }),
                  let content = request.content.mutableCopy() as? UNMutableNotificationContent else { continue }
            let (facts, read) = await PhoneTomorrow.morning(ring: b.fireDate, settings: settings)
            guard !book.careEpisode(turn: nil, at: Date()), !PhoneIntentDoor.deleting else { return }
            let text = MorningDay.line(greeting, facts: facts, ring: b.fireDate, timeZone: .current, careEpisode: false,
                                       fahrenheit: Locale.current.measurementSystem == .us)
            content.body = LockScreenWords.body(text, keepOff: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey))
            let took: Bool = await withCheckedContinuation { done in
                center.add(UNNotificationRequest(identifier: b.identifier, content: content, trigger: request.trigger)) { @Sendable error in
                    done.resume(returning: error == nil)
                }
            }
            guard !PhoneIntentDoor.deleting else { center.removePendingNotificationRequests(withIdentifiers: [b.identifier]); return }
            if took { _ = book.update { $0.rewrote(b.identifier, text: text, factsAt: read) } }
        }
    }

    /// her-morning step 3: "I'm up" with no morning line booked for today (the app not opened yesterday, or nothing of
    /// theirs to open with): one from tomorrow's pack, through the gate, only when the day holds something. Never asks for
    /// notifications.
    static func wokeUnbooked(settings: AmikaSettings, now: Date, calendar: Calendar) async {
        guard let model = PhoneIntentDoor.model, !PhoneIntentDoor.deleting, let store = PhoneHerMind.shared.memory(),
              let slot = MorningTrigger.unbooked(now: now, calendar: calendar, settings: settings, ledger: book.ledger,
                                                 macCounts: macCounts(model: model, now: now),
                                                 spaceAsked: SpeaksFirstWriter.askedForSpace(store)),
              await PhoneOnboarding.alreadyAllowed() else { return }
        let (facts, read) = await PhoneTomorrow.morning(ring: slot.fireDate, settings: settings)
        let care = book.careEpisode(turn: nil, at: Date())
        let text = MorningDay.line(MorningTrigger.greeting, facts: facts, ring: slot.fireDate, timeZone: .current, careEpisode: care,
                                   fahrenheit: Locale.current.measurementSystem == .us)
        guard !care, !PhoneIntentDoor.deleting, text != MorningTrigger.greeting,
              !book.ledger.bookings.contains(where: { $0.identifier == slot.identifier }) else { return }
        let noon = calendar.date(bySettingHour: MorningTrigger.latestHour, minute: 0, second: 0, of: now)
        let verdict = PhoneProactive.admit(ProactiveItem.speaksFirst(slot, text: text), settings: settings, careEpisode: care, latest: noon)
        guard case .pass(let at, let level, _) = verdict.decision else { return }
        var ring = slot
        ring.fireDate = at
        await schedule(ring, text: text, raw: "", hers: true, now: now, level: level, greeting: MorningTrigger.greeting, factsAt: read)
    }

    /// Review 52 re-check, MUST 3: booked through PhoneProactive.book: committed in the gate once iOS took it, released
    /// when it refused or did not answer (it uses none of the day's lines), and in her ledger only once booked.
    private static func schedule(_ slot: SpeaksFirstSlot, text: String, raw: String, hers: Bool, now: Date,
                                 about: String? = nil, aboutOn: String? = nil, level: NotificationInterruption = .active,
                                 greeting: String? = nil, factsAt: Date? = nil, topic: String? = nil,
                                 aboutKey: String? = nil) async {
        let content = UNMutableNotificationContent()
        content.title = "Amika"
        content.body = LockScreenWords.body(text, keepOff: UserDefaults.standard.bool(forKey: LockScreenWords.keepOffKey))
        content.categoryIdentifier = SpeaksFirstPlan.categoryIdentifier
        content.threadIdentifier = SpeaksFirstPlan.threadIdentifier
        content.sound = .default
        switch level {  // from the gate: passive, active or time-sensitive by need; never critical
        case .passive: content.interruptionLevel = .passive
        case .active: content.interruptionLevel = .active
        case .timeSensitive: content.interruptionLevel = .timeSensitive
        }
        content.userInfo = ["kind": slot.kind.rawValue]
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: slot.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        guard await PhoneProactive.book(UNNotificationRequest(identifier: slot.identifier, content: content, trigger: trigger)) else { return }
        if PhoneIntentDoor.deleting {  // Delete All began while iOS answered: it goes with the rest
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [slot.identifier])
            return
        }
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: hers,
                                     threadKey: slot.thread?.key, text: text, raw: raw, about: about, aboutOn: aboutOn,
                                     greeting: greeting, factsAt: factsAt, topic: topic, aboutKey: aboutKey), now: now)
    }

    /// Her line for today that has rung, for the Morning view (nil: none yet today).
    static func todaysLine(now: Date = Date(), calendar: Calendar = .current) -> String? {
        book.ledger.todaysLine(now: now, calendar: calendar)
    }
}

/// speaks-first: the Morning on the iPhone with no Mac (AmikaCore MorningLocal, tested): her line for today when one
/// rang, else the fixed line with the time, and the next event when the person let her read the calendar (read in a
/// task, never while the view is drawn). Built on the phone, shown at once. With a Bridge set up the Mac's morning is
/// the Watch's (MomentsWatch). Sleep: not read on the iPhone here (the Watch reads it). Shown in the morning window,
/// or once her line has rung today.
struct MorningHomeCard: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) private var palette
    @State private var events: [CalendarEvent] = []
    /// What is sore for them; until read, unreadable.
    @State private var sore = CareSubjects.unreadable

    var body: some View {
        let now = Date()
        let herLine = SpeaksFirstPhone.todaysLine(now: now)
        let morning = MomentPolicy.inMorningWindow(MomentConditions(now: now, calendar: .current, settings: model.settings))
        if model.apiKey.isEmpty, herLine != nil || morning, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") {
            AmikaCard {
                AmikaSectionHeader(title: "Morning", symbol: "sun.max")
                Text(MorningLocal.text(now: now, calendar: .current, clock: HourClock.preferred(), settings: model.settings,
                                       herLine: herLine, sleepMinutes: nil, events: events, care: sore))
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("morningHomeText")
            }
            .task {
                // AGENT.md (the lead's review 3): calendar.read not on, or Calendar Context off: nothing is read
                guard PhoneSoul.policy().gate("calendar.read") == .run, model.settings.calendarContext else {
                    events = []
                    return
                }
                sore = await PhoneTomorrow.sore()
                let source = EventKitCalendarSource()
                let start = Date()
                events = source.access == .granted ? await source.read(from: start, to: start.addingTimeInterval(CalendarContext.horizon)) ?? [] : []
            }
        }
    }
}
