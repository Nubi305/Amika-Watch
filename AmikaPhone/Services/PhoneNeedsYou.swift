// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Needs you (docs/briefs/needs-you.md, docs/NEEDS_YOU.md): the one list of what waits on the person, on this iPhone.
// AmikaCore NeedsYouList decides everything (what lists, for how long, what each answer does); this file reads the
// sources at read time, keeps the list in the private files and does what an answer asks.
//
// Sources, each read when the list is read (no timer of ours, so nothing depends on the app being awake):
// - reminderFired: the hands' ledger (PhoneHands.firedReminders) and the clock;
// - couldNot: the hands' refusal outcome (PhoneHands.line calls `couldNot`);
// - didNotKnow: her fixed honest line at the end of a turn (PhoneModel.screenEnds calls `turnEnded`);
// - approval: SparksModel's approvals as fetched, only with a Mac paired.
//
// Kept: Application Support/Private/needs-you.json (PhonePrivateFiles: out of backups; Delete All removes the folder,
// and `wipe` empties the list first). The quiet hour after a crisis-flagged turn is kept in memory only, never on disk.
// Not measured: any of it on a real iPhone.
import Foundation
import AmikaCore

@MainActor
@Observable
final class PhoneNeedsYou {
    static let shared = PhoneNeedsYou()

    /// What lists now, newest first (a snapshot of `list`, read by Home's row and the list screen).
    private(set) var items: [NeedsYouItem] = []
    /// Tell her: their question, shown above Chat's field until they send a turn or close it. Never sent by itself.
    var askedAbove: String?

    @ObservationIgnored private var list: NeedsYouList
    @ObservationIgnored private weak var phone: PhoneModel?
    /// When the crisis screen last flagged a turn: no didNotKnow is written for the hour after (NeedsYou.quietAfterFlag).
    @ObservationIgnored private var lastFlagged: Date?
    @ObservationIgnored private var flaggedTurns: Set<String> = []
    /// How many Delete Alls this run has seen: what began before one writes nothing after it.
    @ObservationIgnored private(set) var wipes = 0

    private init() {
        // A UI test starts from nothing and leaves no file: one test's items never reach the next (Compile 49053342535).
        list = Self.uiTest ? NeedsYouList() : PhonePrivateFiles.file(PrivateFiles.needsYou).read()
            .flatMap { try? JSONDecoder().decode(NeedsYouList.self, from: $0) } ?? NeedsYouList()
        if Self.uiTestSeeded { seed(now: Date()) }
        items = list.visible(now: Date())
    }

    // MARK: - UI tests (made-up items only; never in a normal launch)

    /// `-AmikaUITestNeedsYou` (with `-AmikaUITest`, whose seeded approvals join): one item of each kind and an
    /// expired approval. `-AmikaUITestNeedsYouEmpty`: nothing at all, the seeded approvals left out.
    private static let arguments = ProcessInfo.processInfo.arguments
    static let uiTest = arguments.contains("-AmikaUITest")
    static let uiTestSeeded = arguments.contains("-AmikaUITestNeedsYou")
    static let uiTestEmpty = arguments.contains("-AmikaUITestNeedsYouEmpty")

    private func seed(now: Date) {
        list = NeedsYouList()
        let t = now.timeIntervalSince1970
        list.add(NeedsYouItem(id: "reminder:ui-b1:\(Int(t) - 60)", kind: .reminderFired, title: "Water the made-up fern",
                              at: t - 60, source: "ui-b1"), now: now)
        list.couldNot(turn: "ui-t1", title: "Remind me to call Pim", line: "I couldn't set that reminder.",
                      asked: "Remind me to call Pim", now: now.addingTimeInterval(-50))
        list.didNotKnow(turn: "ui-t2", question: "What's my sister's dog called?", now: now.addingTimeInterval(-40), lastFlagged: nil)
        list.add(NeedsYouItem(id: "approval:oc-ui-old", kind: .approval, title: "Let Amika send a made-up note?",
                              detail: "to: pim@example.com", at: t - 7200, source: "oc-ui-old", state: .expired,
                              expiresAt: t - 60), now: now)
    }

    func attach(_ phone: PhoneModel) { self.phone = phone }

    var count: Int { items.count }

    // MARK: - Reading the sources

    /// Reads every source now: fired reminders from the hands' ledger, the approvals as fetched (Mac paired and the
    /// last fetch fine; else approval items stay as they are), and what they told her since a didNotKnow.
    func refresh(now: Date = Date()) {
        guard !DeleteAll.Unfinished.pending(.standard) else { return }  // nothing is read back in while Delete All runs
        let sparks = SparksModel.shared
        let paired = ((phone?.macPaired ?? false) || sparks.uiTestMode) && !Self.uiTestEmpty  // a UI test seeds approvals with no Bridge
        let approvals: [Approval]? = paired && sparks.error == nil ? sparks.approvals : nil
        let known = knownQuestions()
        list.sync(fired: PhoneHands.shared.firedReminders(now: now), approvals: approvals, now: now,
                  held: { known.contains($0) })
        save(now: now)
    }

    /// The didNotKnow questions they have answered since (NeedsYouAnswered: recall holds it AND a value of the asked
    /// slot is in what they said), from their own lines in Chat after the item's turn.
    private func knownQuestions() -> Set<String> {
        guard let chat = phone?.chat else { return [] }
        var known: Set<String> = []
        for item in list.items where item.kind == .didNotKnow {
            let question = item.detail ?? item.title
            let said = chat.filter { !$0.fromAmika && $0.at.timeIntervalSince1970 > item.at }.map(\.text)
            if !said.isEmpty, NeedsYouAnswered.answered(question, said: said) { known.insert(question) }
        }
        return known
    }

    // MARK: - Hooks at the sources

    /// The hands could not set what they asked (HandsOutcome.refused). `line`: the hands' own fixed line.
    /// `wipes`: `wipes` when the hands began; a Delete All since (a booking waiting on iOS across it) writes nothing
    /// (fable-review-app 66-2). A flagged turn, or one in the hour after a flag, writes nothing (66-1).
    func couldNot(turn: String, asked: String, line: String, wipes: Int, now: Date = Date()) {
        guard !DeleteAll.Unfinished.pending(.standard), wipes == self.wipes, !flaggedTurns.contains(turn) else { return }
        list.couldNot(turn: turn, title: NeedsYou.oneLine(asked), line: line, asked: asked, now: now, lastFlagged: lastFlagged)
        save(now: now)
    }

    /// The crisis screen flagged turn `id` (PhoneModel.deliver): the quiet hour starts, and that turn lists nothing.
    func flagged(_ id: String, now: Date = Date()) {
        lastFlagged = now
        flaggedTurns.insert(id)
        list.forget(turn: id)  // a couldNot the hands wrote before the flag came (66-1)
        save(now: now)
    }

    /// Turn `id` ended (PhoneModel.screenEnds): when her whole reply is her honest line to their question about their
    /// own life, the question lists (NeedsYouDidNotKnow.lists: never for a flagged turn or during Delete All).
    func turnEnded(_ id: String, said: String?, reply: String?, care: CareNotice?, deleting: Bool, now: Date = Date()) {
        defer { flaggedTurns.remove(id) }
        if care != nil { lastFlagged = now }
        if said != nil { askedAbove = nil }  // a turn was sent: Tell her's question goes from above the field
        guard let said, let reply else { return refresh(now: now) }
        let flagged = care != nil || flaggedTurns.contains(id)
        // remind-me item 4: their turn after her "Did you get the milk?" rang is the answer; the reminder closes.
        if !flagged, !deleting {
            let ledger = SpeaksFirstPhone.book.ledger
            var closedAny = false
            for booking in HowItWent.answered(ledger: ledger, turnAt: now, closed: list.closedReminder) {
                closedAny = list.answeredAsk(booking, now: now) || closedAny
            }
            if closedAny { save(now: now) }
            PhoneHands.shared.stopFollowUps(closed: list.closedReminder, now: now)
        }
        if NeedsYouDidNotKnow.lists(said: said, reply: reply, flagged: flagged, deleting: deleting) {
            list.didNotKnow(turn: id, question: said, now: now, lastFlagged: lastFlagged)
        }
        refresh(now: now)
    }

    // MARK: - Answers

    /// The person answered `id` (the list screen, a notification, the Watch). Does what the store says.
    func answer(_ id: String, _ answer: NeedsYouAnswer, now: Date = Date()) async {
        refresh(now: now)  // a reminder that came due since the last read is listed before it is answered
        let before = list  // a value: Later that iOS does not take puts the item back as it was
        let effect = list.answer(id, answer, now: now, timeZone: .current)
        save(now: now)
        dropAsksAndFollowUps(now: now)
        switch effect {
        case .none:
            break
        case .rebook(let source, let at):
            // Later: through the hands' own booking path and ledger, never a second path.
            if !(await PhoneHands.shared.rebook(source: source, at: at, now: now)) {
                list = before  // not booked again (notifications off, iOS refused): the reminder still waits, listed
                save(now: Date())
            }
        case .openChat(let filled):
            phone?.streaming.input = filled  // filled, never sent
            askedAbove = nil
            AppNavigator.shared.tab = .chat
        case .openChatAsking(let question):
            phone?.streaming.input = ""
            askedAbove = NeedsYou.oneLine(question)
            AppNavigator.shared.tab = .chat
        case .decide(let source, let choice):
            // Only the existing decision path (SparksModel.decide, POST /approvals/{id}); nothing else decides.
            guard let approval = SparksModel.shared.approvals.first(where: { $0.id == source }) else {
                list.notLanded(approval: source)
                return save(now: Date())
            }
            let result = await SparksModel.shared.decide(approval, choice)
            if result.decisionLanded || result.alreadyHandled {
                list.landed(approval: source, now: Date())
            } else {
                list.notLanded(approval: source)  // "Couldn't send. Try again.": Approve again only after a fresh fetch
            }
            refresh()
        case .fetchApprovals:
            await SparksModel.shared.refresh()
            refresh()
        }
    }

    /// remind-me: the fired reminder `id` was moved or marked done in her chat (PhoneHands, after a tap on its
    /// notification): it closes, and is remembered as closed, so she never asks about it.
    func closeReminder(_ id: String, now: Date = Date()) {
        refresh(now: now)
        if list.moved(id, now: now) { save(now: now) }
        dropAsksAndFollowUps(now: now)  // review 52: closed from chat, a pending ask about it goes at once
    }

    /// remind-me item 4: a reminder closed now is never asked about; an ask already booked for it goes at once,
    /// and its follow-ups stop (research idea #3: Done stops the nagging). Both ways a reminder closes call this.
    private func dropAsksAndFollowUps(now: Date) {
        let asksOn = HowItWent.enabled(UserDefaults.standard.object(forKey: HowItWent.switchKey) as? Bool)
        SpeaksFirstPhone.book.cancel(HowItWent.stale(ledger: SpeaksFirstPhone.book.ledger, now: now, closed: list.closedReminder,
                                                     on: asksOn), now: now)
        PhoneHands.shared.stopFollowUps(closed: list.closedReminder, now: now)
    }

    /// remind-me: whether the reminder booked as `bookingId` was closed (Done, a snooze, a move).
    func closedReminder(_ bookingId: String) -> Bool { list.closedReminder(bookingId) }

    // MARK: - Watch

    /// The Watch's messages (PhoneModel.handle). An approval's decision never comes this way (approval_decision).
    func handle(_ message: NeedsYouMessage) {
        switch message {
        case .request:
            refresh()
        case .answer(_, _, let item, let answer):
            if answer == .openOnPhone {
                AppNavigator.shared.tab = .amika  // the list's sheet hangs off Home's helpers row
                AppNavigator.shared.needsYouShown = true
                return
            }
            Task { await self.answer(item, answer) }
        case .push:
            break
        }
    }

    private func pushToWatch(now: Date) {
        PhoneConnectivityManager.shared.send(.needsYou(.push(id: UUID().uuidString, timestamp: now.timeIntervalSince1970,
                                                              count: items.count, items: items.map(NeedsYouWristItem.init))))
    }

    // MARK: - Keeping

    private func save(now: Date) {
        let shown = list.visible(now: now)
        let changed = shown != items
        items = shown
        if !Self.uiTest {
            PhonePrivateFiles.write(PrivateFiles.needsYou,
                                    list.items.isEmpty && list.answered.isEmpty ? nil : try? JSONEncoder().encode(list))
        }
        if changed { pushToWatch(now: now) }
    }

    /// Delete All: nothing is left (the file goes with PhonePrivateFiles.deleteAll as well).
    func wipe() {
        wipes += 1
        list.wipe()
        items = []
        askedAbove = nil
        lastFlagged = nil
        flaggedTurns = []
        PhonePrivateFiles.file(PrivateFiles.needsYou).remove()
        pushToWatch(now: Date())
    }
}
