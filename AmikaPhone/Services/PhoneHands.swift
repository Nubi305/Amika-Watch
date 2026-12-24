// docs/briefs/phone-hands.md: her hands on the iPhone, with no Mac. Reminders, timers and alarms booked here, his
// calendar read here (EventKit, read-only, the permission asked when he first asks). AmikaCore Hands decides
// everything (the words, the crisis vet, who does it, the lines); this file only books, cancels and asks iOS.
//
// Who does it: this iPhone when it answers the turn or the Mac is away (Hands.onPhone). With the Mac as her mind and
// reachable, the Bridge still does it (bridge/reminders.py), so that path is as before.
//
// Booked here, on the iPhone: a notification booked on the iPhone also shows on the Watch while the iPhone is locked,
// and only what is booked here can be listed and cancelled. Timers and alarms use AlarmKit where this iOS has it
// (PhoneHandsAlarmKit.swift), else a notification. Delete All: every pending notification goes (wipeThisPhone), the
// ledger's file goes (PhonePrivateFiles, out of backups), and `wipe()` cancels the AlarmKit alarms.
//
// Checked: the decisions, in AmikaCore HandsTests (Linux). The UI test PhoneHandsUITests books a reminder with no
// Bridge. Not measured: a notification or alarm ringing on his iPhone or Watch.
import Foundation
import UserNotifications
import AmikaCore

@MainActor
final class PhoneHands {
    static let shared = PhoneHands()
    /// How long a hands turn waits for the Bridge's crisis verdict when the Mac is there (PhoneCare waits as long).
    static let screenWait: TimeInterval = 2
    /// Round 28: how long she waits for iOS's own answer to a reminder's notification (it was a 1 s look, which a slow
    /// phone could miss while the reminder was booked).
    static let bookWait: TimeInterval = 10

    private let calendar = EventKitCalendarSource()
    private(set) var ledger: HandsLedger
    /// What the hands asked for on the last turn, for two minutes (HandsSlot, D-422): never his words.
    private(set) var slot = HandsSlot()
    /// Round 29: what the hands did last, for the 10 s undo, or the confirm she asked before a cancel of more than one.
    private(set) var after = HandsAfter()
    /// Round 30: her line that reported the act the Undo button takes back (HandsUndoButton shows beside that line only).
    private(set) var undoableLine: String?
    /// Her history line for each turn the hands answered (round 26, 6a): titles quoted; read once by the turn's filing.
    private var histories = HandsHistory()
    /// Round 30 (phone-turn's turn door): what the hands did with each turn they answered, read once by its id.
    private var outcomes = HandsOutcomes()
    /// AGENT.md "ask first": a booking held for the person's next closed yes (AgentHands).
    private var agentHeld = AgentHeld()
    /// place-remind: the address for home or work she asked for, or their yes to her read-back (PlaceRemindWait).
    private var placeWait = PlaceRemindWait()
    /// This turn is the calendar read they said yes to (ask first): it is read now, and not asked again.
    private var approvedRead = false
    /// Turns not spoken or typed by them here (an App Intent's): their "yes" never runs what is held for ask first.
    var notTheirs: Set<String> = []
    /// smart-home: the turns said on the Watch (PhoneModel marks them before the hands): her home's locks and doors
    /// are never changed from there. Read once by `line`, as `notTheirs` is.
    var watchTurns: Set<String> = []
    /// watch-alone: when a turn that reached this iPhone late was said (HandsLate); PhoneModel sets it and takes it out at the turn's end.
    var askedAt: [String: Date] = [:]
    /// remind-me: the reminder they opened from its notification; their next turn may move it ("push it to 8") or
    /// close it ("done").
    private var remindContext = RemindMeContext()
    /// crisis-late (D-67001): turns a crisis flag reached after their 2 s wait. A booking iOS confirms after the flag
    /// is cancelled as it lands.
    private var lateFlagged = LateFlagged()
    /// Whether Stop ended a turn (PhoneModel sets it). A stopped turn does no deed it has not begun; one begun is
    /// finished whole (a move never stops between the new and the old) and said (`stoppedEnd`).
    var stopped: @MainActor (String) -> Bool = { _ in false }
    /// The turns `line` is at work on, and what each did.
    private var working: Set<String> = []
    /// The newest turn that came to `line`: what waits for an answer is its, not an older stopped turn's.
    private var lastWorked: String?
    private var done = HandsDone()
    /// The turn the slot last read (the Fable re-audit, item 7): an order it composes on the next turn is that turn's too.
    private var lastReadTurn: String?
    /// crisis-late: the turns a crisis flag reached (the recap and "Did you …?" leave their reminders out).
    var flaggedTurns: Set<String> { Set(lateFlagged.turns) }
    /// crisis-late: the bookings a late flag took back (a pending "Did you …?" about one goes).
    private(set) var undoneBookings: Set<String> = []
    /// her-skills: her "What I did" log (AmikaCore DidLog), in a private file out of backups; Settings > What I did.
    private(set) var did: DidLog
    /// Where this turn came from, for the log (set at the top of `line`).
    private var turnSource: DidEntry.Source = .phone
    /// The turn the log last filed an act for: the Undo button takes that act back, and its entries with it.
    private var lastFiledTurn: String?

    private init() {
        // What she booked carries his words: a file out of backups (PhonePrivateFiles), moved once from UserDefaults.
        ledger = PhonePrivateFiles.read(PrivateFiles.hands, migrating: HandsLedger.storageKey)
            .flatMap { try? JSONDecoder().decode(HandsLedger.self, from: $0) } ?? HandsLedger()
        did = PhonePrivateFiles.file(PrivateFiles.did).read()
            .flatMap { try? JSONDecoder().decode(DidLog.self, from: $0) } ?? DidLog()
        // the lead's re-review of 8a57bc9: a flagged turn on any path (a late screen, a Mac-answered turn that never
        // reaches line()) drops what is held for their yes, where the episode begins
        SpeaksFirstPhone.book.onFlagged { [weak self] in
            Task { @MainActor in
                self?.agentHeld.forget()
                self?.remindContext.forget()
                self?.placeWait.forget()  // place-remind: an address or a yes she waits for
                PhoneLeaveTime.careBegan()  // review 52, MUST 2: the leave nudges (extras) go; their reminders still ring
                PhoneBirthdays.careBegan()  // round 3: the dates she marks go too (a later pass books them again)
                PhoneHabits.shared.careBegan()  // round 3: and the habits' check-ins (Done still works)
                PhoneHerNotes.careBegan()  // round 3: and her own notes booked (a later pass books them again)
                BedtimePhone.plan()  // review-67: and the nightly wind-down (the gate holds it; a later plan books it again)
                await self?.rewritePending()  // remind-me: care comes first, her pending reminders turn plain
            }
        }
        // crisis audit hole 8 (D-27801): and what waits for their yes in their home, on the same flag
        SpeaksFirstPhone.book.onFlagged { Task { @MainActor in PhoneHome.shared.forgetPending() } }
    }

    // MARK: - remind-me: her reminders, in her words

    /// How her reminder's line is written now: plain in a care episode; without their words when the switch (or
    /// "Keep her words off the locked screen", or iOS's Show Previews with the switch unset) hides them.
    func herStyle(now: Date) async -> HerReminder.Style {
        let defaults = UserDefaults.standard
        // review-62: no answer in time counts as words hidden, never as shown
        let previews = await Deadline.value(within: AwaitBound.settings) { () async -> UNShowPreviewsSetting? in
            await UNUserNotificationCenter.current().notificationSettings().showPreviewsSetting
        } ?? .never
        let hide = HerReminder.hidesWords(setting: defaults.string(forKey: HerReminder.wordsKey),
                                          iosShowsPreviews: previews == .never ? false : true,
                                          keepOffAll: defaults.bool(forKey: LockScreenWords.keepOffKey))
        return HerReminder.Style(plain: SpeaksFirstPhone.book.careEpisode(turn: nil, at: now), hideWords: hide)
    }

    /// Her pending reminders, written again with today's style (a care episode began, or the Lock Screen switch
    /// changed): the same id replaces each, at the same time. What they booked still rings.
    /// Review 52, MUST 1: its own path (AmikaCore ReminderRewrite), never `notify`: the new line goes under the
    /// reminder's other id and the old one is removed only once iOS confirms the new; with no answer in time, or a
    /// refusal, the reminder they set stays pending as it was, as the ledger says.
    func rewritePending() async {
        let now = Date()
        let style = await herStyle(now: now)
        // Review 52 re-check, MUST 1: a persistent reminder's follow-ups ("Still waiting: …") are written again too,
        // also after it first rang (they go on until Done): none keeps her playful words or theirs in a care episode
        // or once the Lock Screen switch hides them. Each by the same confirm-then-remove.
        let reminders = ledger.items.filter { b in
            b.kind == .reminder && !b.rings && (b.fireAt > now.timeIntervalSince1970 || !b.followUpIds.isEmpty)
        }
        for booking in reminders {
            guard !PhoneIntentDoor.deleting else { return }  // review 52: Delete All races
            let notes = ReminderRewrite.notes(booking, style: style, timeZone: .current)
            guard let main = notes.first else { continue }
            let tag = NeedsYouNotification.tag(booking)
            var outcomes: [ReminderRewrite.Outcome] = []
            outcomes += await ReminderRewrite.runAll([main], center: PhoneRewriteCenter(tag: tag, picture: PhoneHerPicture.copyForNotification()))
            outcomes += await ReminderRewrite.runAll(Array(notes.dropFirst()), center: PhoneRewriteCenter(tag: tag, picture: nil))
            if PhoneIntentDoor.deleting {
                // Delete All began while iOS answered: whatever this pass booked goes with the rest
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: booking.allNotificationIds)
                return
            }
            if outcomes.contains(where: { if case .kept = $0 { true } else { false } }) {
                AmikaLog.app.info("reminder rewrite not confirmed; the one set stays")
            }
        }
    }

    /// A tap on her reminder's notification (NotificationRouter .reminderOpened): she opens with it in context.
    func reminderOpened(item: String) {
        slot.forget()
        remindContext.opened(item: item, now: Date())
    }

    /// Their turn with an opened reminder in context: her line for the move or the close, or nil (not about it; the
    /// context is gone after this turn either way). The same crisis vet as every booking: a flagged turn books
    /// nothing (D-138), and the context is dropped.
    private func contextLine(_ text: String, macAway: Bool, bridge: BridgeClient?, screened: CareNotice?, turnId: String?) async -> String? {
        let now = Date()
        guard remindContext.open(now: now),
              let move = remindContext.reply(to: text, clock: HandsClock(now: now, timeZone: .current), fired: ledger.fired(now: now)) else {
            return nil
        }
        let item = remindContext.item
        remindContext.forget()
        var bridgeCare: StreamCare?
        if !macAway, let bridge {
            let screen = await Deadline.value(within: Self.screenWait) { try? await bridge.brainScreen(text) }
            bridgeCare = screen?.screened == true ? screen?.care : nil
        }
        guard HandsVet.care(bridge: bridgeCare, screened: screened) == nil else { return nil }
        // crisis-late (the Fable audit, item 3): "done" closes it for good, so it waits for the turn's own verdict
        switch await verdictClears(LateFlag.waitsForVerdict(move), turnId: turnId, text: text) {
        case .go: break
        case .flagged: return nil
        case .unfinished: return unfinished(turnId)
        }
        let line: String
        switch move {
        case .done(let said):
            if let item { PhoneNeedsYou.shared.closeReminder(item, now: now) }
            line = said
            outcomes.record(turnId, .acted)
            done.record(turnId, said)
        case .move(let again, let said):
            let again = LateFlag.stamped(again, turn: turnId)  // crisis-late: the move is this turn's, undone with it
            let result = await book(again)
            if lateFlagged.contains(turnId) { return nil }  // item 4: flagged while iOS confirmed; cancelled as it landed
            if result == .booked {
                if let item { PhoneNeedsYou.shared.closeReminder(item, now: now) }
                line = HandsRing.said(said, booked: [again], alarmKit: PhoneHandsAlarms.available != nil)
                outcomes.record(turnId, .acted)
                done.record(turnId, line)
            } else {
                line = HandsLine.acted([(again, result)], cancelRefused: [], cancelledToo: 0, ifNotAllowed: nil,
                                       clock: HandsClock(now: Date(), timeZone: .current)) ?? HandsLine.notAllowed
                outcomes.record(turnId, .refused)
            }
        }
        if let turnId { histories.answered(turnId, HandsReply(text: line)) }
        return line
    }

    /// Her fixed line for this turn, after booking or cancelling what it asks; nil when the hands do not take the
    /// turn (not a hands request, the Mac does it, or the crisis screening flagged it: D-138, nothing is booked and
    /// her brain answers). `bridge`: the Bridge while the Mac is there, for its crisis verdict on his words.
    /// `screened`: the phone's own verdict on his words, made once for the turn before the hands (CrisisScreenChoice,
    /// with the card on whatever his switch says): with the Mac away it is the only one, and a crisis it saw holds the
    /// hands even when the Bridge saw none (HandsVet.care). No default: every caller passes the turn's verdict.
    /// `fullScreen`: the turn's full screen on other words (TurnVerdicts, never cut short): the crisis audit's holes 3
    /// and 10 (HandsFullScreen): an order the slot composed from an earlier turn, and a compose or cancel, wait for it.
    func line(for text: String, choice: BrainChoice, macAway: Bool, bridge: BridgeClient?,
              fullScreen: @escaping HandsFullScreen.Screen, screened: CareNotice?,
              turnId: String? = nil) async -> String? {
        if let turnId { working.insert(turnId) }
        lastWorked = turnId
        defer { if let turnId { working.remove(turnId) } }
        if isStopped(turnId) { return nil }
        // Round 29: what waits from the last act (a confirm she asked, an act he can undo) reads the turn first; every
        // turn passes it and the slot: what is not the answer they wait for empties them.
        // AGENT.md: a booking held for "ask first" is done by this turn's closed yes only (never on a flagged turn)
        let notTheirsTurn = turnId.map { notTheirs.remove($0) != nil } ?? false  // read once, never kept
        let fromWatch = turnId.map { watchTurns.remove($0) != nil } ?? false  // read once, never kept
        turnSource = notTheirsTurn ? .siri : fromWatch ? .watch : .phone
        // smart-home: what her home asked waits for their next turn only. A turn that ends before the home's turn (a
        // held booking's answer, another hands ask) ends it too; the home's own turn ends it itself.
        var homeRead = false
        defer { if !homeRead { PhoneHome.shared.forgetPending() } }
        // round 3: a habit they name ("new habit: drink water at 9am"), her fixed line; never an App Intent's turn or a
        // flagged one (crisis care answers that)
        if !notTheirsTurn, HandsVet.care(bridge: nil, screened: screened) == nil,
           let said = PhoneHabits.shared.line(for: text, turnId: turnId) {
            done.record(turnId, said, plain: true)
            return finish((nil, nil), HandsReply(text: said), intent: nil, turnId: turnId)
        }
        // round 3: they ask her to bring something up later ("ask me tomorrow how the interview went"), her fixed
        // line; the same doors as the habit above ("remind me" stays theirs: a reminder, not her note)
        if !notTheirsTurn, HandsVet.care(bridge: nil, screened: screened) == nil,
           let said = PhoneHerNotes.line(for: text, turnId: turnId) {
            done.record(turnId, said, plain: true)
            return finish((nil, nil), HandsReply(text: said), intent: nil, turnId: turnId)
        }
        // remind-me: the reminder they just opened from its notification reads their turn first
        if !notTheirsTurn, let said = await contextLine(text, macAway: macAway, bridge: bridge, screened: screened, turnId: turnId) {
            return said
        }
        if agentHeld.waiting {
            // the lead's re-review of 8a57bc9: a held place or fact lookup is not run on a yes in a care episode
            let held = agentHeld.answer(text, now: Date(),
                                        flagged: HandsVet.care(bridge: nil, screened: screened) != nil || notTheirsTurn,
                                        careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date()))
            if held.episodeHeld { return HandsVet.heldLine }
            // the care episode holds a held shortcut too: their yes runs nothing during it, by the episode as this turn
            // began (the review of hands-more 007cc07, MUST 1: its own clear verdict never ends it for this turn)
            if let reply = held.reply,
               let careHeld = AgentHands.episodeHeld(reply, careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date())) {
                return finish((nil, nil), careHeld, intent: nil, turnId: turnId)
            }
            if let reply = held.reply {
                let reply = LateFlag.stamped(reply, turn: turnId)  // crisis-late: what the yes books is the yes turn's
                // the same Delete All guard and couldNot note as every booking below
                triedLast = []
                let wipes = PhoneNeedsYou.shared.wipes
                defer { noteCouldNot(turn: turnId ?? UUID().uuidString, asked: text, byTheirWords: true, ifNotAllowed: reply.ifBookingFails, wipes: wipes) }
                switch await waitsCleared(reply, turnId: turnId, text: text) {
                case .go: break
                case .flagged: return nil
                case .unfinished: return unfinished(turnId)
                }
                let acted = await act(reply)
                if lateFlagged.contains(turnId) { after.forget(); return nil }  // item 4: the flag came while iOS confirmed
                return finish(acted, reply, intent: nil, turnId: turnId)
            }
            if let words = held.read {  // their yes to a calendar read held for ask first: read it now
                approvedRead = true
                defer { approvedRead = false }
                return await line(for: words, choice: choice, macAway: macAway, bridge: bridge,
                                  fullScreen: fullScreen, screened: screened, turnId: turnId)
            }
            if held.had, Soul.no.contains(Soul.normalise(text)) { return AgentHands.droppedLine }
        }
        // her-messages step 2: the person's order about the people she answers for them ("tell Sam I'm busy until 5",
        // "be warm with Mom", "reply to Alex for me today"), on this iPhone only, Mac or not. A flagged turn keeps nothing
        // (her brain answers, with the card); an order changes what she will send later, so it waits for the turn's own
        // verdict (one late-flag path, D-27801/D-27802: kept only once cleared, never kept and then undone).
        // review-65 MUST 8: never an App Intent's turn (it cannot add a contact or an order for them)
        if !notTheirsTurn, let order = PhoneHerMessages.shared.command(text) {
            after.forget()
            slot.forget()
            guard HandsVet.care(bridge: nil, screened: screened) == nil else { return nil }
            switch await verdictClears(true, turnId: turnId, text: text) {
            case .go: break
            case .flagged: return nil
            case .unfinished: return unfinished(turnId)
            }
            guard !PhoneIntentDoor.deleting else { return nil }
            let said = PhoneHerMessages.shared.take(order)
            outcomes.record(turnId, .acted)
            if let turnId { histories.answered(turnId, HandsReply(text: said)) }
            return said
        }
        // her-messages step 3: "text Sam I'm on my way", "text Mom at 6 that …", with She Sends for Me on: sent through
        // their Amika Send shortcut with no second tap (off, the message sheet below takes it). A text cannot be taken
        // back: it waits for the turn's own verdict, bounded, like every deed here (D-27801/D-27802).
        // review-65 MUST 8: never an App Intent's turn (it cannot queue a text)
        if !notTheirsTurn, let send = PhoneHerMessages.shared.sendOrder(text) {
            after.forget()
            slot.forget()
            guard HandsVet.care(bridge: nil, screened: screened) == nil else { return nil }
            switch await verdictClears(true, turnId: turnId, text: text) {
            case .go: break
            case .flagged: return nil
            case .unfinished: return unfinished(turnId)
            }
            guard !PhoneIntentDoor.deleting else { return nil }
            let said = await PhoneHerMessages.shared.queueSend(send)
            outcomes.record(turnId, .acted)
            if let turnId { histories.answered(turnId, HandsReply(text: said)) }
            return said
        }
        // place-remind: the address she asked for, or their yes to her read-back, is this turn's when it is one (never
        // an App Intent's turn, never a flagged one). Gated by AGENT.md as any place reminder; a map lookup is held in
        // a care episode as every place lookup is.
        if placeWait.waiting != nil {
            if notTheirsTurn { placeWait.forget() }
            let flagged = HandsVet.care(bridge: nil, screened: screened) != nil
            if !notTheirsTurn, let answered = placeWait.answer(text, now: Date(), flagged: flagged) {
                slot.forget()
                after.forget()
                if let careHeld = AgentHands.episodeHeld(answered, careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date())) {
                    return finish((nil, nil), careHeld, intent: .placeReminder, turnId: turnId)
                }
                let answered = LateFlag.stamped(answered, turn: turnId)  // crisis-late: the turn that answered owns it
                let gated = AgentHands.gate(answered, intent: .placeReminder, policy: PhoneSoul.policy())
                switch await waitsCleared(gated.now, turnId: turnId, text: text) {  // item 3: a place lookup waits
                case .go: break
                case .flagged: return nil
                case .unfinished: return unfinished(turnId)
                }
                if let held = gated.held { agentHeld.hold(held, now: Date()) }
                let acted = await act(gated.now)
                if lateFlagged.contains(turnId) { after.forget(); placeWait.forget(); return nil }  // item 4
                return finish(acted, gated.now, intent: .placeReminder, turnId: turnId)
            }
        }
        // The re-review of c61a7a5: an App Intent's turn never answers what waits for their yes (a read-back, a confirm,
        // an undo, a "which one?"): what waited is gone, as after any turn that does not answer it.
        if notTheirsTurn { after.forget(); slot.forget() }
        // smart-home (docs/briefs/smart-home.md): their Apple Home, on this iPhone, Mac or not, for a turn her other
        // hands do not read. The turn's crisis verdict, made before the hands, comes first: a flagged turn reads and
        // changes nothing (HomeHands answers nil and her brain answers). AmikaCore HomeHands decides the rest.
        if Hands.intent(text) == nil {
            let source: HomeTurnSource = notTheirsTurn ? .siri : fromWatch ? .watch : .phone
            homeRead = true
            var flagged = HandsVet.care(bridge: nil, screened: screened) != nil
            // Crisis audit hole 8 (D-27801): every home ask, read with their home's names ("unlock the yale"), also
            // asks the Bridge's crisis screen when the Mac is there, like the other hands; within the same wait.
            if !flagged, !macAway, let bridge, PhoneHome.shared.ask(text) != nil {
                let screen = await Deadline.value(within: Self.screenWait) { try? await bridge.brainScreen(text) }
                flagged = HandsVet.care(bridge: screen?.screened == true ? screen?.care : nil, screened: screened) != nil
            }
            // crisis-late (D-67002): a turn that may change their home waits for the model's own verdict, never the
            // 2 s fallback (bounded, failing closed: nothing is written)
            // (the Fable re-audit, item 1: no turn id or no verdict wired: not cleared, nothing is written)
            let homeWaits = LateFlag.homeWaits(ask: PhoneHome.shared.ask(text), answersYes: PhoneHome.shared.answersYes(text))
            var homeVerdict: (@Sendable () async -> CareNotice?)?
            if let turnId, let full = fullVerdict { homeVerdict = { await full(turnId, text) } }
            switch await LateFlag.homeFlag(flagged: flagged, waits: homeWaits, homeVerdict) {
            case .go: break
            case .flagged: flagged = true
            case .unfinished: PhoneHome.shared.forgetPending(); return unfinished(turnId)
            }
            if isStopped(turnId) { return nil }  // Stop: their home is not touched
            if let home = await PhoneHome.shared.turn(text, flagged: flagged,
                                                      source: source,
                                                      careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date())) {
                after.forget()
                slot.forget()
                outcomes.record(turnId, home.handsOutcome)
                file(DidLog.entries(skill: "home", outcome: home.handsOutcome, source: turnSource, turn: turnId, now: Date()), turn: turnId)
                if !home.reports.isEmpty { done.record(turnId, home.line, plain: home.outcome != .verified) }
                if let turnId { histories.answered(turnId, HandsReply(text: home.line)) }
                return home.line
            }
        }
        let waited = notTheirsTurn ? nil : after.reply(to: text, clock: HandsClock(now: Date(), timeZone: .current))
        if waited != nil { slot.forget() }
        let read = waited == nil ? slot.turn(text, now: Date()) : nil
        // the Fable re-audit, item 7: an order the slot composed is also the turn's that started it (LateFlag.undo)
        let startedBy = LateFlag.startedBy(heard: text, said: read?.1, previous: lastReadTurn, turn: turnId)
        lastReadTurn = turnId
        guard waited != nil || read != nil else { return nil }
        // hands-more: their Shortcuts and their Health are this iPhone's alone, Mac or not (Hands.phoneOnly).
        guard Hands.onPhone(choice, macAway: macAway, intent: read?.0) else { slot.forget(); after.forget(); return nil }
        var bridgeCare: StreamCare?
        if !macAway, let bridge {
            let screen = await Deadline.value(within: Self.screenWait) { try? await bridge.brainScreen(text) }
            bridgeCare = screen?.screened == true ? screen?.care : nil
        }
        // The crisis audit's hole 3: an order the slot composed from an earlier turn ("send the goodbye letters" with
        // "tonight at 11") is read whole by the turn's full screen before anything is booked (HandsFullScreen.care).
        guard case .care(let care) = await HandsFullScreen.boundedCare(
            heard: text, said: read?.1, care: HandsVet.care(bridge: bridgeCare, screened: screened),
            pastBound: turnId.flatMap { pastBound?($0) }, screen: fullScreen) else {
            slot.forget()  // review-62: no reading in time: nothing is booked, and she says so
            after.forget()
            return LateFlag.couldNotFinish
        }
        let id = UUID().uuidString
        // AGENT.md before anything is read: a calendar turn with calendar.read off or ask first touches no EventKit
        // (no permission asked, nothing read) until their yes
        if let intent = read?.0, intent == .calendar || intent == .calendarChange, !approvedRead,
           !AgentHands.readsCalendar(intent, policy: PhoneSoul.policy()) {
            slot.forget()
            guard care == nil else { return nil }  // flagged: crisis care's turn, nothing waits
            if PhoneSoul.policy().gate("calendar.read") == .refuse { return AgentPolicy.offReply }
            // her-skills: a change with calendar.add off is refused before anything is read
            if intent == .calendarChange, PhoneSoul.policy().gate("calendar.add") == .refuse { return AgentPolicy.offReply }
            if notTheirsTurn { return AgentHands.askInAmikaLine }  // an App Intent's turn never leaves a hold
            agentHeld.holdRead(text, now: Date())
            return AgentHands.askLine
        }
        let lists = PhoneMemoryLists.snapshot()  // errands step 2: their lists, from her memory store (PhoneLists.swift)
        // The lead's re-reviews of MUST 1: during a care episode every place and fact lookup is held, by the episode as
        // this turn found it when it began (SpeaksFirstPhone.turnBegins, before its screen) or as it is now. This turn's
        // own clear verdict (a typed turn awaits it) lifts the hold and cancels a pending check-in; it never ends the
        // episode for this turn's lookups, only for a later turn's (SpeaksFirstBook.careEpisode(turn:at:)).
        let careEpisode = SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date())
        func decide() async -> HandsReply? {
            if let waited { return care == nil ? waited : nil }  // flagged: nothing is undone or confirmed (D-138)
            guard let (intent, said, among) = read else { return nil }
            // "What can you do?": from what works on this iPhone now, and what was proven here (HandsCan)
            let can = intent == .abilities
                ? HandsCan.answer(await PhoneHandsDevice.current(), proofs: PhoneCheckupFiles.store.proofs) : nil
            let now = Date()
            // watch-alone: "in 20 minutes" is from when they said it, for an order for a time only
            let late = turnId.flatMap { askedAt[$0] }.flatMap { HandsLate.takes(said, askedAt: $0, now: now) ? $0 : nil }
            let asked = late ?? now
            let log: DidLog = self.did  // her-skills: "what have you done for me today"
            let ledger = ledger, calendar = calendar, places = PhonePlaceReminders.shared.anchors
            let placeAskFirst = PhoneSoul.policy().gate("places.remind") != .run
            let make: @Sendable () -> HandsReply? = {
                Hands.reply(to: said, intent: intent, clock: HandsClock(now: asked, timeZone: .current), ledger: ledger,
                            lists: lists, careEpisode: careEpisode,
                            calendar: calendar, bridge: care, id: id, among: among,
                            places: places, placeAskFirst: placeAskFirst, did: log, can: can)
                    .map { HandsLate.settled($0, askedAt: asked, now: now, timeZone: .current) }
            }
            guard intent == .calendar || intent == .calendarChange else { return make() }
            // their calendar is read inside: off the main thread, and bounded
            if ProcessInfo.processInfo.arguments.contains("-AmikaUITestSlowHands") {  // StreamingUITests: time to press Stop
                try? await Task.sleep(for: .seconds(20))
            }
            return await OffMain.read(within: AwaitBound.personalRead, make) ?? HandsReply(text: HandsLine.calendarSlow)
        }
        guard var reply = await decide() else { slot.forget(keep: care == nil); after.forget(); return nil }  // flagged: nothing waits; his answer to her mind: the question waits a turn
        if isStopped(turnId) { return nil }  // Stop while it was read: no prompt of iOS's comes up after it
        if reply.actions.contains(.askCalendar) {
            _ = await calendar.requestAccess()  // in context: he just asked about his calendar
            reply = await decide() ?? reply
        }
        // A lookup held for the episode is not flagged again: that would cancel the episode's pending check-in and
        // could book it 8 h or more later (D-443). Nothing is looked up; the episode itself keeps the hold.
        // AGENT.md (AgentHands): off books and reads nothing; ask first holds the reply for their yes
        let gated = AgentHands.gate(reply, intent: approvedRead ? nil : read?.0, policy: PhoneSoul.policy(),
                                    notTheirs: notTheirsTurn)  // an App Intent's turn never leaves a hold
        if let held = gated.held { agentHeld.hold(held, now: Date()) }
        reply = gated.now
        // ...and never leaves anything waiting for their next turn (AgentHands.intentWaitsForNothing)
        if notTheirsTurn, let nothing = AgentHands.intentWaitsForNothing(reply) { reply = nothing }
        // needs-you: a booking iOS did not take lists a couldNot item, with the hands' own line for it (from `act`'s tries).
        triedLast = []
        let wipes = PhoneNeedsYou.shared.wipes  // a Delete All while a booking waits on iOS: nothing is noted after it
        defer { noteCouldNot(turn: turnId ?? id, asked: text, byTheirWords: read != nil, ifNotAllowed: reply.ifBookingFails, wipes: wipes) }
        // crisis-late: what cannot be taken back waits for the turn's own verdict (bounded, failing closed). D-67002:
        // the one wait, real-tasks' hole 10 with it: the order the slot composed is read too (hole 3), and a flag
        // holds the whole reply (every part of a two-part ask).
        reply = LateFlag.stamped(reply, turn: turnId, startedBy: startedBy)  // each booking and place reminder carries its turn (LateFlag.undo)
        switch await waitsCleared(reply, turnId: turnId, text: text, said: read?.1) {
        case .go: break
        case .flagged: slot.forget(); after.forget(); return nil
        case .unfinished: slot.forget(); after.forget(); return unfinished(turnId)
        }
        // place-remind: the address, or their yes (item 3: asked back only once the verdict cleared the turn)
        if let waits = reply.placeWaits { placeWait.wait(waits, now: Date()) }
        let acted = await act(reply)
        // item 4: the flag came while iOS confirmed: `book` cancelled what landed, and act's defer armed an undo for it
        if lateFlagged.contains(turnId) { slot.forget(); after.forget(); placeWait.forget(); return nil }
        if acted.failed == nil, let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: Date()) }  // round 6
        // review-48 re-check: one half booked, the other's time asked; their next turn may answer it
        if acted.failed == nil, let kind = reply.asksTime { slot.askedTime(kind, day: reply.asksDay, now: Date()) }
        let said = finish(acted, reply, intent: read?.0, turnId: turnId)
        undoableLine = acted.failed == nil && after.canUndo(now: Date()) ? said : nil
        return said
    }

    /// The lead's review, SHOULD 2: what `act` gave, filed. A refusal is refused and filed as her own line; an errand's
    /// answer is acted, said as it came and filed with what it fetched quoted and marked (HandsErrandResult); else the
    /// reply as it was.
    private func finish(_ acted: (failed: String?, answered: HandsErrandResult?), _ reply: HandsReply, intent: HandsIntent?,
                        turnId: String?) -> String {
        if let failed = acted.failed {
            outcomes.record(turnId, .refused)
            file(DidLog.entries(for: reply, intent: intent, outcome: .acted, failed: true, source: turnSource, turn: turnId,
                                now: Date()), turn: turnId)
            if didSome { done.record(turnId, failed, plain: true) }  // her line says which part went
            if let turnId { histories.answered(turnId, HandsReply(text: failed)) }
            return failed
        }
        outcomes.record(turnId, HandsOutcome.of(reply, intent: intent))
        file(DidLog.entries(for: reply, intent: intent, outcome: HandsOutcome.of(reply, intent: intent), failed: false,
                            source: turnSource, turn: turnId, now: Date()), turn: turnId)
        // Real tasks round 3: a two-part ask with one errand: her line for the other part, then the errand's answer.
        // care-after: in the episode a booking her yes made is said by its time alone too (AmikaCore HandsCare)
        let reply = SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date())
            ? HandsCare.plain(reply, clock: HandsClock(now: Date(), timeZone: .current)) : reply
        var filed = acted.answered?.reply() ?? reply
        if acted.answered != nil, let before = reply.before {
            filed.text = before + " " + filed.text
            filed.history = filed.history.map { before + " " + $0 }
        }
        filed.text = Self.ringsAs(filed.text, reply)
        if let turnId { histories.answered(turnId, filed) }
        if HandsDone.changes(reply, answered: acted.answered) { done.record(turnId, filed.text) }
        return filed.text
    }

    /// Books and cancels what the reply asks, then notes what was done for an undo or the confirm (HandsAfter.after).
    /// `failed`: her true line for what the system refused, nil when all of it was done. `answered`: an errand's answer
    /// (the weather, places, music, a page, the sheet), said in place of the reply's placeholder.
    private func act(_ reply: HandsReply) async -> (failed: String?, answered: HandsErrandResult?) {
        var booked: [HandsBooking] = []
        var cancelledNow: [HandsBooking] = []
        var tried: [(HandsBooking, HandsBookResult)] = []
        var refusedCancels: [HandsBooking] = []
        var addFailed: String?  // errands steps 1 and 2: her own line, when iOS did not save the event or the list
        var errand: HandsErrandResult?  // errands steps 3 to 7: what the errand gave (SHOULD 2: an answer is not a failure)
        defer { after.after(reply, booked: booked, cancelled: cancelledNow, now: Date()) }
        var listChanged = false
        // an event iOS did not answer for in time may be saved: said too
        defer { didSome = !booked.isEmpty || !cancelledNow.isEmpty || listChanged || addFailed == HandsCalendarAdd.unconfirmed
            || addFailed == HandsCalendarChange.unconfirmed }
        defer { triedLast = tried }  // needs-you: what was tried, read by `noteCouldNot`
        // Round 30b (33-9): every action is tried, a refused one does not stop the rest; her line says which went.
        for action in reply.actions {
            switch action {
            case .book(let booking):
                let result = await book(booking)
                tried.append((booking, result))
                if result == .booked { booked.append(booking) }
            case .cancel(let bookings):
                // Real tasks step 2, changes: the old one goes only once the system took the new one.
                if reply.moves && booked.isEmpty { continue }
                // Round 28: "cancelled" only for what the system cancelled; the rest stays set and in her list.
                let refused = await cancel(bookings)
                cancelledNow += bookings.filter { b in !refused.contains { $0.id == b.id } }
                refusedCancels += refused
            case .askCalendar:
                break
            case .addEvent(let draft):
                // errands step 1: their yes to her read-back (PhoneCalendarWrite.swift).
                addFailed = await calendar.add(draft)
            case .changeEvent(let change):
                // her-skills: their yes to her read-back: this one event moved or taken off (PhoneCalendarWrite.swift).
                addFailed = await calendar.change(change)
            case .contact(let ask):
                // her-skills: a number from their contacts on this iPhone, said and never filed (HandsContacts.result).
                errand = await PhoneCompose.number(ask)
            case .listAdd, .listRemove, .listClear:
                // errands step 2: their list, changed in her memory store (PhoneLists.swift).
                if PhoneMemoryLists.apply(action) { listChanged = true } else { addFailed = HandsLists.unavailable }
            case .weather(let ask):
                // errands step 3: the weather where they are, from Open-Meteo (PhoneWeather.swift); her line is its answer.
                errand = await PhoneWeather.result(ask)
            case .places(let ask):
                // errands step 4: places near them or a travel time, from MapKit (PhonePlaces.swift).
                errand = await PhonePlaces.result(ask)
            case .music(let order):
                // errands step 5: the Music app's player, their library (PhoneMusic.swift).
                errand = await PhoneMusic.result(order)
            case .facts(let ask):
                // errands step 6: a quick fact from Wikipedia (PhoneFacts.swift), said as "Wikipedia says…".
                errand = await PhoneFacts.result(ask)
            case .compose(let order):
                // errands step 7: the message sheet or the call prompt, prefilled (PhoneCompose.swift). Never sent by her.
                errand = await PhoneCompose.result(order)
                if order.kind == .message, errand?.failed == false { PhoneHerMessages.shared.wrote(to: order.to) }
            case .shortcut(let order):
                // hands-more item 1: Shortcuts opened by name (PhoneShortcuts.swift); she says opened, never ran.
                errand = await PhoneShortcuts.result(order)
            case .health(let ask):
                // hands-more item 2: a read of Health on this iPhone (PhoneHealth.swift); filed without the numbers.
                errand = await PhoneHealth.result(ask)
            case .placeLookup(let lookup):
                // place-remind: the place found with Maps and read back; their yes (the next turn) watches it.
                let (result, order) = await PhonePlaceReminders.shared.lookup(lookup)
                errand = result
                if let order { placeWait.wait(.confirm(order), now: Date()) }
            case .placeRemind(let order):
                // place-remind: watched (PhonePlaceReminders.swift), or her line for why not (also shown in Settings).
                if let failed = await PhonePlaceReminders.shared.set(order) { addFailed = failed }
                // crisis-late: the turn was flagged while iOS answered: not watched after all
                else if lateFlagged.contains(order.turnId) || lateFlagged.contains(order.startedBy) {
                    await PhonePlaceReminders.shared.remove(order.id)
                }
                // review-53: Precise Location on only for now is said after her "okay" (PlaceReminders.takeNote).
                else if let note = PhonePlaceReminders.shared.note() { errand = .answered("\(reply.text) \(note)") }
            }
        }
        let failed = HandsLine.acted(tried, cancelRefused: refusedCancels, cancelledToo: cancelledNow.count,
                                     ifNotAllowed: reply.ifBookingFails, clock: HandsClock(now: Date(), timeZone: .current)) ?? addFailed
        if let failed {
            // Real tasks step 2, changes: the new one was not set, so the old one was kept: she says so.
            if reply.moves, booked.isEmpty, let kept = reply.actions.lazy.compactMap({ a -> HandsBooking? in
                if case .cancel(let b) = a { return b.first }
                return nil
            }).first {
                return (HandsChange.keptLine(failed, kept: kept, clock: HandsClock(now: Date(), timeZone: .current)), nil)
            }
            return (failed, nil)
        }
        if let errand, errand.failed { return ((reply.before.map { $0 + " " } ?? "") + errand.line, nil) }
        return (nil, errand)
    }

    /// Round 29 (talk-flow): something of the hands waits for his next words: "Which one should I cancel?", the
    /// confirm before a cancel of more than one, a booking a whole "cancel" or "never mind" takes back, or the 10 s
    /// undo. Called after turnBegins and before `line`, on the same turn: while true, a whole "cancel" / "never mind"
    /// is the hands' (the lead's ruling); "stop" stays the stop rule's.
    func awaitsAnswer(now: Date) -> Bool { slot.awaitsAnswer(now: now) || after.awaitsAnswer(now: now) }

    /// Round 29: the Undo button on her last reply shows while this is true (10 s, until his next turn).
    func canUndo(now: Date) -> Bool { after.canUndo(now: now) }

    /// Round 29: the Undo button. Her line for what was taken back (cancelled what was booked, booked again what was
    /// cancelled); round 30: after the 10 s, her line that it is too late; nil when she did nothing lately. The ChatLine's owner shows the line as her reply.
    func undo() async -> String? {
        guard let last = after.undo(now: Date()) else { return after.lateLine(now: Date()) }  // round 30: too late, said so
        slot.forget()
        undoableLine = nil
        let reply = HandsAfter.reply(undoing: last, clock: HandsClock(now: Date(), timeZone: .current))
        let acted = await act(reply)
        // her-skills: what the Undo took back is no longer in "What I did"
        if acted.failed == nil, let turn = lastFiledTurn, did.forget(turn: turn) { saveDid() }
        return acted.failed ?? acted.answered?.line ?? Self.ringsAs(reply.text, reply)
    }

    /// With no AlarmKit here what she set is a notification, quiet on Silent: her line says so in one clause.
    private static func ringsAs(_ line: String, _ reply: HandsReply) -> String {
        HandsRing.said(line, booked: reply.bookings, alarmKit: PhoneHandsAlarms.available != nil)
    }

    /// her-skills: files a turn's entries in "What I did" (none on a flagged turn: `line` returns before `finish`).
    private func file(_ entries: [DidEntry], turn: String?) {
        guard !entries.isEmpty else { return }
        if entries.contains(where: { $0.result == .done }) { lastFiledTurn = turn }
        did.add(entries, now: Date())
        saveDid()
    }

    private func saveDid() {
        PhonePrivateFiles.write(PrivateFiles.did, did.isEmpty ? nil : try? JSONEncoder().encode(did))
    }

    typealias Booked = HandsBookResult  // round 30b: AmikaCore's, for HandsLine.acted

    /// iOS's side of `book`: AlarmKit or a notification, and its answer. Nothing goes into her list here, so the checkup
    /// (PhoneHandsDevice) books a made-up one by the code her real ones use.
    func system(_ booking: HandsBooking) async -> Booked {
        let booked: Booked
        // research idea #3: an urgent reminder (they asked for alarm strength) rings through AlarmKit, like an alarm
        if booking.rings, let alarms = PhoneHandsAlarms.available {
            switch await alarms.schedule(booking) {
            case true?: booked = .booked
            case false?: booked = alarms.allowed ? .refused : .notAllowed  // allowed: iOS itself said no
            case nil: booked = .unconfirmed  // round 30: no answer from AlarmKit within bookWait; withdrawn
            }
        } else {
            booked = await notify(booking)
        }
        return booked
    }

    /// Takes back what `system` booked, by iOS alone. True: iOS says it is gone.
    @discardableResult
    func withdraw(_ booking: HandsBooking) -> Bool {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: booking.allNotificationIds)
        PhoneReminderCountdown.end(booking.id)
        guard booking.rings, let alarms = PhoneHandsAlarms.available, alarms.allowed else { return true }
        return alarms.cancel(booking)
    }

    /// .booked once it is booked: never her "Okay" for something that will not ring.
    private func book(_ booking: HandsBooking) async -> Booked {
        let booked = await system(booking)
        guard booked == .booked else { return booked }
        ledger.add(booking, now: Date())
        save()
        AmikaLog.app.info("hands booked")
        // crisis-late: its turn was flagged while iOS answered: cancelled as it lands
        if lateFlagged.contains(booking.turnId) || lateFlagged.contains(booking.startedBy) { _ = await cancel([booking]) }
        return .booked
    }

    /// The notification for `booking` as it is written now, and her picture; nil when its time has passed.
    private func draft(_ booking: HandsBooking) async -> (ReminderNotification, URL?)? {
        let push = ReminderPush(id: booking.id, fireAt: booking.fireAt, text: booking.text, timestamp: Date().timeIntervalSince1970)
        guard var draft = ReminderPlan.notification(for: push, now: Date()) else { return nil }
        draft.identifier = booking.notificationId
        if booking.kind != .reminder { draft.body = booking.lockScreenText }  // an alarm's label is his words: "Alarm"
        // remind-me item 1: a reminder's notification is hers: her name, her line written now, time-sensitive, and
        // her picture from the imported art pack when there is one
        let style = await herStyle(now: Date())
        if booking.kind == .reminder, let hers = ReminderPlan.hers(booking, now: Date(), timeZone: .current, style: style) {
            return (hers, PhoneHerPicture.copyForNotification())
        }
        return (draft, nil)
    }

    private func notify(_ booking: HandsBooking) async -> Booked {
        guard await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return .notAllowed }
        guard let drafted = await draft(booking) else { return .refused }
        let (note, attach) = drafted
        // Round 28: iOS's own answer to the booking, awaited (bookWait at most). With no answer in time it is withdrawn,
        // and an answer that comes after withdraws what it booked: what rings is what is in her list.
        let wait = HandsWait()
        let id = note.identifier
        let tag = NeedsYouNotification.tag(booking)  // needs-you: a reminder's Done and Later (1 hour); nil for the rest
        let answer = await Deadline.value(within: Self.bookWait) { () async -> Bool? in
            let took = await ReminderBooking.bookWaiting(note, tag: tag, picture: attach)
            if took, wait.gaveUp { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }
            return took
        }
        switch answer {
        case true?:
            // a rewrite of an earlier booking under the same id may still be pending under the other id (ReminderRewrite)
            if booking.kind == .reminder {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [booking.rewriteNotificationId])
            }
            // research idea #3: a persistent reminder comes back until it is marked done (capped); Done takes them back
            // review-62: the reminder itself is booked, so it goes into her list however long iOS takes over these; one
            // that lands after that, for a reminder cancelled meanwhile, is taken back.
            let again = booking.followUps(of: note), late = HandsWait(), bookingId = booking.id
            let done = await Deadline.value(within: AwaitBound.followUps) { @MainActor [weak self] () async -> Bool? in
                for next in again {
                    let took = await ReminderBooking.bookWaiting(next, tag: tag, picture: nil)
                    guard took, late.gaveUp, let self, !self.ledger.items.contains(where: { $0.id == bookingId }) else { continue }
                    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [next.identifier])
                }
                return true
            }
            if done == nil { late.giveUp() }
            if booking.strength == .firm { PhoneReminderCountdown.start(booking, now: Date()) }
            return .booked
        case false?: return .refused
        case nil:
            wait.giveUp()
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
            return .unconfirmed
        }
    }

    /// Cancels them; returns those the system refused to cancel, which stay set and in her list (round 28).
    private func cancel(_ bookings: [HandsBooking]) async -> [HandsBooking] {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: bookings.flatMap(\.allNotificationIds))
        for booking in bookings { PhoneReminderCountdown.end(booking.id) }
        var refused: [HandsBooking] = []
        if let alarms = PhoneHandsAlarms.available {
            for booking in bookings where booking.rings && !alarms.cancel(booking) { refused.append(booking) }
        }
        ledger.remove(ids: Set(bookings.map(\.id)).subtracting(refused.map(\.id)))
        save()
        return refused
    }

    private func save() {
        // needs-you: the reminders that fired stay in the ledger 7 days, so an empty `items` no longer means no file.
        PhonePrivateFiles.write(PrivateFiles.hands, ledger.isEmpty ? nil : try? JSONEncoder().encode(ledger))
    }

    /// Every turn's entry, whichever path answers it (PhoneModel; round 4): the slot waits one turn only, so a turn the
    /// Mac's path takes (it never reaches `line`) still uses up the slot's one turn, and what AGENT.md holds for a yes
    /// (AgentHeld.began: only the next turn may answer it).
    /// crisis-late (D-67001; audit hole 1): turn `turn` was flagged after its 2 s wait. What it booked is cancelled
    /// (reminders, timers, alarms with their follow-ups and their Lock Screen countdown; place reminders), and nothing
    /// waits for their next turn any more (the slot, the undo or confirm, a yes held for ask first, an opened
    /// reminder, an address or read-back). True when something it booked was taken back. PhoneModel tells her learner,
    /// the Watch and the recap.
    /// The Fable re-audit, item 4: what iOS would not cancel (an alarm AlarmKit kept) comes back in `refused`, so her
    /// line says what is still set (LateFlag.line(undone:refused:)), never that she stopped it.
    @discardableResult
    func undo(turn: String) async -> (undone: Bool, refused: [HandsBooking.Kind]) {
        lateFlagged.flag(turn)
        slot.forget()
        after.forget()
        undoableLine = nil
        agentHeld.forget()
        remindContext.forget()
        placeWait.forget()
        PhoneTomorrow.clear()  // her-morning: the pack may hold what the turn added
        PhoneHome.shared.forgetPending()  // smart-home: a question of hers about their home waits for no yes (HomeYesWait)
        let undo = LateFlag.undo(turn: turn, ledger: ledger, places: PhonePlaceReminders.shared.orders)
        // item 8: what already rang leaves Notification Centre and the Lock Screen too (the re-audit, item 3: also
        // what rang before the flag, and every delivered notification that carries the turn: a place reminder's)
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: LateFlag.notificationIds(turn: turn, ledger: ledger)
                                            + undo.placeReminders.map(LateFlag.placeNotificationId))
        let delivered = await center.deliveredNotifications()
        center.removeDeliveredNotifications(withIdentifiers: LateFlag.delivered(turn: turn, delivered.map {
            ($0.request.identifier, $0.request.content.userInfo[LateFlag.turnKey] as? [String] ?? [])
        }))
        let refusedBookings = undo.bookings.isEmpty ? [] : await cancel(undo.bookings)
        // hole 7: what rang already leaves too (needs-you, the recap, "Did you …?"); a refused cancel stays listed
        let refused = Set(refusedBookings.map(\.id))
        let left = ledger.forget(turn: turn, keeping: refused)
        undoneBookings.formUnion(left)
        if !left.isEmpty { save() }
        for id in undo.placeReminders { await PhonePlaceReminders.shared.remove(id) }
        // remind-me round 3 (D-67001, crisis-late's entry): a habit, a note to raise or a date that turn told goes, with
        // its lines booked (each also drops on the turn's flagged screen, so a second call finds nothing)
        let datesGone = PhoneBirthdays.dropTurn(turn)
        let habitsGone = PhoneHabits.shared.dropTurn(turn)
        let notesGone = PhoneHerNotes.dropTurn(turn)
        let undid = !undo.isEmpty || datesGone || habitsGone || notesGone
        if undid { AmikaLog.app.info("hands: a late crisis flag took back what its turn booked") }
        if did.forget(turn: turn) { saveDid() }  // her-skills: "What I did" keeps nothing of a flagged turn
        let kinds = refusedBookings.map(\.kind)
        histories.replace(turn, with: LateFlag.line(undone: undid, refused: kinds))  // item 5: never her earlier "Okay. …"
        return (undid, kinds)
    }

    /// review 67 A: "Forget that." took these turns: what they booked goes with them, the notification and the words. What
    /// iOS would not cancel (an alarm AlarmKit kept) stays listed under Reminders. No crisis line, no flag.
    func forgot(turns: [String]) async {
        for turn in turns {
            let undo = LateFlag.undo(turn: turn, ledger: ledger, places: PhonePlaceReminders.shared.orders)
            UNUserNotificationCenter.current().removeDeliveredNotifications(
                withIdentifiers: LateFlag.notificationIds(turn: turn, ledger: ledger) + undo.placeReminders.map(LateFlag.placeNotificationId))
            let refused = undo.bookings.isEmpty ? [] : await cancel(undo.bookings)
            if !ledger.forget(turn: turn, keeping: Set(refused.map(\.id))).isEmpty { save() }
            for id in undo.placeReminders { await PhonePlaceReminders.shared.remove(id) }
        }
    }

    /// crisis-late: false when `reply` holds a deed that cannot be taken back and the turn's own verdict, awaited with
    /// no limit, flags it. Nothing then runs, and the turn is her brain's with the card.
    /// The turn's own screen, with no time limit (PhoneModel.turnVerdict: once per turn id), set by the model at launch.
    var fullVerdict: (@MainActor (_ turnId: String, _ text: String) async -> CareNotice?)?

    /// What is told a flag that comes after a wait here was given up (LateFlag.PastBound), for a turn; set with fullVerdict.
    var pastBound: (@MainActor (_ turnId: String) -> LateFlag.PastBound?)?

    private func waitsCleared(_ reply: HandsReply, turnId: String?, text: String, said: String? = nil) async -> LateFlag.Cleared {
        await verdictClears(LateFlag.waitsForVerdict(reply), turnId: turnId, text: text, said: said)
    }

    /// The Fable audit, item 9: the wait is bounded (LateFlag.verdictBound) and fails closed.
    /// The Fable re-audit, item 1: with no turn id (or no verdict wired) a deed that waits is not cleared: it fails closed.
    private func verdictClears(_ waits: Bool, turnId: String?, text: String, said: String? = nil) async -> LateFlag.Cleared {
        var verdict: (@Sendable (String, String) async -> CareNotice?)?
        if let full = fullVerdict { verdict = { id, words in await full(id, words) } }
        let cleared = await LateFlag.verdictClears(waits: waits, turnId: turnId, words: LateFlag.words(heard: text, said: said),
                                                   pastBound: turnId.flatMap { pastBound?($0) }, verdict: verdict)
        // Every deed passes here just before it is done. Stop: as a flag, nothing runs and nothing waits.
        return isStopped(turnId) ? .flagged : cleared
    }

    private func isStopped(_ turnId: String?) -> Bool {
        guard let turnId else { return false }
        return stopped(turnId)
    }

    /// The turn this task runs for was stopped (an errand about to open or play something asks).
    var stoppedHere: Bool { isStopped(TurnAtWork.id) }

    /// Something else turn `id` did before Stop (a change of her soul they said yes to), said by `stoppedEnd`.
    func did(_ id: String, _ line: String) { done.record(id, line) }

    /// Her hands are on turn `id` now (the Watch's Stop asks).
    func isWorking(_ id: String) -> Bool { working.contains(id) }

    /// Turn `id` was stopped and its work has ended: her line for what she had already done, nil when nothing. What
    /// it asked them was never shown, so no answer is waited for; an act done keeps its undo.
    func stoppedEnd(_ id: String) -> String? {
        let newest = lastWorked == id  // a later turn's question or Undo is not this one's to take back
        if newest {
            slot.forget()
            agentHeld.forget()
            placeWait.forget()
            PhoneHome.shared.forgetPending()
        }
        guard let did = done.take(id) else {
            if newest {
                after.forget()
                undoableLine = nil
            }
            return nil
        }
        if undoableLine == did.line { undoableLine = did.said }  // the Undo button sits beside the line shown
        return did.said
    }

    /// No verdict within the bound: nothing was done, and she says so plainly (filed as a refusal).
    private func unfinished(_ turnId: String?) -> String {
        outcomes.record(turnId, .refused)
        if let turnId { histories.answered(turnId, HandsReply(text: LateFlag.couldNotFinish)) }
        return LateFlag.couldNotFinish
    }

    func turnBegins() { slot.began(); after.began(); agentHeld.began(); remindContext.began(); placeWait.began() }

    /// The line to file in her history for `turnId` (titles quoted), once; nil when the hands did not answer it or
    /// `line` was called without the turn's id. The filing falls back to the spoken line.
    func history(turnId: String) -> String? { histories.take(turnId) }

    /// Round 30: what the hands did with `turnId` (acted, asked, refused, nothing), once; nil when the hands did not
    /// answer that turn or `line` was called without its id.
    func outcome(turnId: String) -> HandsOutcome? { outcomes.take(turnId) }

    /// needs-you: the bookings the last `act` tried, and iOS's answer to each.
    private var triedLast: [(HandsBooking, HandsBookResult)] = []
    /// Whether the last `act` booked or cancelled anything, though another part failed.
    private var didSome = false

    /// needs-you: when a booking their own words asked for (not a confirm or an undo) was not taken, it waits on them.
    private func noteCouldNot(turn: String, asked text: String, byTheirWords asked: Bool, ifNotAllowed: String?, wipes: Int) {
        defer { triedLast = [] }
        guard asked, triedLast.contains(where: { $0.1 != .booked }),
              let line = HandsLine.acted(triedLast.filter { $0.1 != .booked }, cancelRefused: [], cancelledToo: 0,
                                         ifNotAllowed: ifNotAllowed, clock: HandsClock(now: Date(), timeZone: .current)) else { return }
        PhoneNeedsYou.shared.couldNot(turn: turn, asked: text, line: line, wipes: wipes)
    }

    /// research idea #3: a persistent reminder they closed (Done, a snooze, a move, their answer to her ask) stops coming
    /// back: its follow-ups go, pending and delivered. The close is saved first (NeedsYouList); this only takes back.
    func stopFollowUps(closed: (String) -> Bool, now: Date = Date()) {
        let ids = ledger.fired(now: now).filter { !$0.followUpIds.isEmpty && closed($0.id) }.flatMap(\.followUpIdsEither)
        guard !ids.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
        PhoneReminderCountdown.endAll(closed: closed)
    }

    /// needs-you: the reminders whose time passed, still in the ledger (HandsLedger.fired), read when the list is read.
    /// research idea #3: one marked done on the Lock Screen before it was due stays done (a Done is never rolled back).
    func firedReminders(now: Date) -> [HandsBooking] { ledger.fired(now: now).filter { !ReminderTapStore.isDone($0.id) } }

    /// research idea #3: a Done or Snooze tapped on the Lock Screen countdown (saved first, ReminderTapStore). Due: it is
    /// answered in her needs-you list, as from its notification. Not yet due: Done takes it back; Snooze moves it 10
    /// minutes later through `book` (the same id replaces it; not taken by iOS, it stays as it was).
    func tapped(_ tap: ReminderTap, now: Date = Date()) async {
        if let fired = ledger.fired(now: now).last(where: { $0.id == tap.bookingId }) {
            let item = NeedsYouList.reminderId(fired)
            await PhoneNeedsYou.shared.answer(item, tap.action == .done ? .done : .later(.inTenMinutes), now: now)
        } else if let booking = ledger.pending(now: now).first(where: { $0.id == tap.bookingId }) {
            switch tap.action {
            case .done:
                _ = await cancel([booking])
            case .snooze:
                // Review 52, MUST 1: moved through the rewrite path, never `book` (which withdraws the original on no
                // answer): the reminder they set stays as it was unless iOS confirms the later one.
                var later = booking
                later.fireAt = booking.fireAt + 10 * 60
                guard let drafted = await draft(later) else { break }
                let (note, picture) = drafted
                let center = PhoneRewriteCenter(tag: NeedsYouNotification.tag(later), picture: picture)
                guard case .replaced = await ReminderRewrite.run(booking, note: note, center: center) else { break }
                ledger.add(later, now: now)
                save()
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: booking.followUpIdsEither)
                for again in later.followUps(of: note) { _ = await ReminderBooking.bookWaiting(again, tag: center.tag, picture: nil) }
                if later.strength == .firm { PhoneReminderCountdown.start(later, now: now) }
            }
        }
    }

    /// needs-you's Later: the fired reminder `source` booked again at `at`, through `book` and the ledger (the same
    /// path as any reminder she books). False when it is not among the fired ones or iOS did not take it.
    @discardableResult
    func rebook(source: String, at: TimeInterval, now: Date) async -> Bool {
        guard let again = NeedsYouList.rebooked(source: source, at: at, fired: ledger.fired(now: now), now: now) else { return false }
        return await book(again) == .booked
    }

    /// Round 30: Delete All's sweep of the private files (PhonePrivateFiles.deleteAll) runs after `wipe` and takes the
    /// ledger's file: called after it, this writes back the ledger of what iOS refused to cancel (nothing when all went).
    func keepRefused() { if !ledger.items.isEmpty { save() } }

    /// Delete All: the AlarmKit alarms she set (notifications and the ledger go with the rest of the wipe). Round 30:
    /// those iOS refused to cancel stay set, so they stay in her list (the ledger keeps only them); her line names them
    /// (HandsLine.notWiped), nil when all went. The Delete All flow shows the line.
    @discardableResult
    func wipe() -> String? {
        var kept: [HandsBooking] = []
        if let alarms = PhoneHandsAlarms.available {
            for booking in ledger.items where booking.rings && !alarms.cancel(booking) { kept.append(booking) }
        }
        ledger = HandsLedger()
        for booking in kept { ledger.add(booking, now: Date()) }
        slot.forget()
        after.wipe()
        undoableLine = nil
        histories = HandsHistory()
        PhoneCompose.dismissAll()  // the lead's review, SHOULD 4: a message sheet shown for them does not outlive Delete All
        agentHeld.forget()  // a booking or read held for their yes does not outlive Delete All
        lateFlagged.forget()
        done = HandsDone()
        lastReadTurn = nil
        undoneBookings = []
        watchTurns = []
        askedAt = [:]
        remindContext.forget()  // remind-me: nor the reminder they opened
        PhoneReminderCountdown.wipe()  // research idea #3: nor a countdown or a Lock Screen tap
        placeWait.forget()  // place-remind: an address or a yes she waits for does not outlive Delete All
        outcomes = HandsOutcomes()
        did = DidLog()  // her-skills: "What I did" (its file goes with PhonePrivateFiles.deleteAll)
        lastFiledTurn = nil
        PhonePrivateFiles.file(PrivateFiles.did).remove()
        UserDefaults.standard.removeObject(forKey: HandsLedger.storageKey)
        PhonePrivateFiles.file(PrivateFiles.hands).remove()
        guard !kept.isEmpty else { return nil }
        save()
        return HandsLine.notWiped(kept, clock: HandsClock(now: Date(), timeZone: .current))
    }
}

/// Review 52, MUST 1: the center a rewrite books through (AmikaCore ReminderRewriteCenter). iOS's answer is awaited
/// `PhoneHands.bookWait` at most; one that comes after withdraws what it booked, by the new id only.
private struct PhoneRewriteCenter: ReminderRewriteCenter {
    let tag: (category: String, userInfo: [String: String])?
    let picture: URL?

    func pendingIds() async -> Set<String> {
        Set(await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier))
    }

    func book(_ note: ReminderNotification) async -> Bool? {
        let wait = HandsWait()
        let id = note.identifier, tag = tag, picture = picture
        let answer = await Deadline.value(within: PhoneHands.bookWait) { () async -> Bool? in
            let took = await ReminderBooking.bookWaiting(note, tag: tag, picture: picture)
            if took, wait.gaveUp { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }
            return took
        }
        if answer == nil { wait.giveUp() }
        return answer
    }

    func remove(_ ids: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
