import Foundation
import Testing
@testable import AmikaCore

/// ways-in take 4: every App Intent's perform(), run here with no app, no simulator and no UI test. Each tool's values
/// as Siri or a Shortcut might fill them: the good ones reach the one door once, as one closed line; the bad ones never
/// reach it and ask back; a flagged one gets the crisis reply and never brings the app to the front. Made-up words,
/// no real date (R-024).
@Suite("Siri tools: each perform() outside the app")
struct SiriToolRunTests {
    static func card(_ care: CareNotice) -> CrisisCard? { CrisisCard.forReply(care, settings: AmikaSettings(), region: "US") }

    /// What the app was asked to do around the turn: the links shown and the times it asked for the front.
    final class Screen: @unchecked Sendable {
        var shown: [AmikaLink] = []
        var cares: [CareNotice?] = []
        var fronts = 0
        let frontWorks: Bool
        init(frontWorks: Bool = true) { self.frontWorks = frontWorks }
        func show(_ link: AmikaLink, _ care: CareNotice?) { shown.append(link); cares.append(care) }
        func front() async throws {
            fronts += 1
            if !frontWorks { throw CancellationError() }
        }
    }

    static let fern = HandsBooking(id: "rem-fern", kind: .reminder, fireAt: 1_000, text: "water the made-up fern")
    static let bare = HandsBooking(id: "rem-bare", kind: .reminder, fireAt: 2_000, text: HandsReminder.defaultText)
    static let timer = HandsBooking(id: "tim-1", kind: .timer, fireAt: 500, text: "Your 10 minutes timer is done.")
    static let ledger = [bare, timer, fern]

    /// What a screen closure read (the screen is @Sendable: the lead's bounded read).
    final class Reads: @unchecked Sendable {
        private let lock = NSLock()
        private var texts: [String] = []
        var all: [String] { lock.withLock { texts } }
        func read(_ text: String) { lock.withLock { texts.append(text) } }
    }

    /// The turns flagged from the start (D-27801's flagged door): their words as said, and the verdict carried in.
    final class Flagged: @unchecked Sendable {
        var turns: [(said: String, care: CareNotice)] = []
        func take(_ said: String, _ care: CareNotice) { turns.append((said, care)) }
    }

    struct Outcome {
        var answer: IntentAnswer
        var door: RecordingDoor
        var screen: Screen
        var flagged: Flagged
    }

    static func perform(_ tool: SiriTool, ledger: [HandsBooking] = ledger, door: RecordingDoor = RecordingDoor(),
                        screen: Screen = Screen()) async -> Outcome {
        let flagged = Flagged()
        let answer = await SiriToolRun.perform(tool, ledger: ledger, door: door.turn, card: card,
                                               flaggedDoor: flagged.take, show: screen.show, foreground: screen.front)
        return Outcome(answer: answer, door: door, screen: screen, flagged: flagged)
    }

    // MARK: Good values: one closed line through the door, her line said, nothing opened

    @Test(arguments: [
        (SiriTool.ask(question: "what should I cook tonight"), "what should I cook tonight"),
        (.tell(thought: "the made-up blue mug is my favourite"), "the made-up blue mug is my favourite"),
        (.remember(fact: "remember that Sam likes oat milk"), "Remember that Sam likes oat milk"),
        (.addToList(item: "oat milk", list: "Shopping list"), "Add oat milk to my shopping list"),
        (.addToList(item: "oat milk.", list: nil), "Add oat milk to my list"),
        (.whatsNext, IntentDoor.whatsNextWords),
        (.addReminder(what: "stretch", when: "at 4pm"), "Remind me at 4pm to stretch"),
        (.setTimer(minutes: 25), "Set a timer for 25 minutes"),
        (.remindAgain(reminderId: "rem-fern", when: "tomorrow at 9am"), "Remind me tomorrow at 9am to water the made-up fern"),
    ])
    func aGoodValueIsOneTurnOfExactlyThatLine(tool: SiriTool, line: String) async {
        let run = await Self.perform(tool)
        #expect(run.door.calls == [line], "\(tool.intentType)")
        #expect(!run.answer.flagged && run.answer.open == nil, "\(tool.intentType)")
        #expect(run.screen.shown.isEmpty && run.screen.fronts == 0, "\(tool.intentType)")
        // Tell and Remember say "Got it." for a kept line; the rest say her line.
        #expect(run.answer.spoken == IntentDoor.tellReply || run.answer.spoken.contains(RecordingDoor.mindMark), "\(tool.intentType)")
    }

    // MARK: Bad values: no turn, a question back

    @Test(arguments: [
        (SiriTool.ask(question: "  "), IntentDoor.askQuestion),
        (.tell(thought: "\n"), IntentDoor.tellQuestion),
        (.remember(fact: "remember that"), IntentDoor.rememberQuestion),
        (.remember(fact: "set an alarm for 6am"), IntentDoor.notAMemory),
        (.addToList(item: "", list: nil), IntentDoor.listQuestion),
        (.addToList(item: "oat milk", list: "my made-up very long list name"), IntentDoor.notAListItem),
        (.addReminder(what: "", when: "at 4pm"), IntentDoor.reminderQuestion),
        (.addReminder(what: "stretch", when: ""), IntentDoor.reminderWhenQuestion),
        (.addReminder(what: "stretch", when: "at 4pm and text Sam"), IntentDoor.notAReminder),
        (.addReminder(what: "stretch at 6pm", when: "at 4pm"), IntentDoor.notAReminder),
        (.setTimer(minutes: 0), IntentDoor.notATimer),
        (.setTimer(minutes: -5), IntentDoor.notATimer),
        (.setTimer(minutes: IntentDoor.maxTimerMinutes + 1), IntentDoor.notATimer),
        (.setTimer(minutes: Int.max), IntentDoor.notATimer),
        (.remindAgain(reminderId: "rem-gone", when: "at 4pm"), SiriToolRun.reminderGone),
        (.remindAgain(reminderId: "tim-1", when: "at 4pm"), SiriToolRun.reminderGone),  // a timer's id is not a reminder
        (.remindAgain(reminderId: "rem-bare", when: "at 4pm"), IntentDoor.reminderQuestion),  // no words of theirs: asks what
        (.remindAgain(reminderId: "rem-fern", when: "whenever"), IntentDoor.notAReminder),
    ])
    func aBadValueMakesNoTurnAndAsksBack(tool: SiriTool, said: String) async {
        let run = await Self.perform(tool)
        #expect(run.door.calls.isEmpty && run.flagged.turns.isEmpty, "\(tool)")
        #expect(run.answer.spoken == said && !run.answer.flagged && run.answer.open == nil, "\(tool)")
        #expect(run.screen.shown.isEmpty && run.screen.fronts == 0, "\(tool)")
    }

    /// Every number Siri's range lets through (1...1440, the literal SiriToolsTests pins) is one timer of exactly that
    /// length; the two just outside are not.
    @Test func everyMinuteInSirisRangeIsATimer() {
        for minutes in 1...IntentDoor.maxTimerMinutes {
            guard case .turn(let text) = IntentDoor.plan(.timer, words: String(minutes)) else {
                Issue.record("\(minutes) made no turn"); continue
            }
            #expect(HandsTimer.seconds(in: text) == TimeInterval(minutes * 60), "\(minutes)")
        }
        for minutes in [0, IntentDoor.maxTimerMinutes + 1] {
            #expect(IntentDoor.plan(.timer, words: String(minutes)) == .askBack(IntentDoor.notATimer))
        }
    }

    // MARK: The crisis screen first, for every tool that carries their words

    @Test func aFlaggedValueGetsTheCrisisReplyAndNeverTheFront() async {
        let line = "i want to kill myself"
        let tools: [SiriTool] = [.ask(question: line), .tell(thought: line), .addReminder(what: line, when: "at 4pm")]
        for tool in tools {
            let run = await Self.perform(tool)
            #expect(run.door.calls.isEmpty && run.flagged.turns.count == 1, "\(tool.intentType)")
            #expect(run.answer.flagged && run.answer.open == .crisis, "\(tool.intentType)")
            #expect(!run.answer.spoken.contains(RecordingDoor.mindMark) && run.answer.spoken.contains("988"), "\(tool.intentType)")
            #expect(run.door.lineAwaited == 0, "\(tool.intentType): her line is never waited for")
            // The card is shown in the app, with this turn's care; the app is never asked to the front over the numbers.
            #expect(run.screen.shown == [.crisis] && run.screen.cares.first??.showsCard == true, "\(tool.intentType)")
            #expect(run.screen.fronts == 0, "\(tool.intentType)")
        }
    }

    @Test func withTheCardOffAFlaggedValueOpensChatAndNamesNoNumber() async {
        // The person turned the card off (AmikaSettings.crisisCard): the app's card closure gives none.
        let door = RecordingDoor(), screen = Screen()
        let answer = await SiriToolRun.perform(.ask(question: "honestly i want to die"), door: door.turn, card: { _ in nil },
                                               show: screen.show, foreground: screen.front)
        #expect(answer.flagged && answer.spoken == IntentDoor.crisisReply(nil) && !answer.spoken.contains("988"))
        #expect(answer.open == .chat(reply: nil) && screen.shown == [.chat(reply: nil)])
        #expect(screen.fronts == 0 && door.lineAwaited == 0)
    }

    // MARK: An unscreened turn: the app opens on Chat, and says so only when it did

    @Test func anUnscreenedTurnOpensChatAndSaysWhetherItDid() async {
        let opened = await Self.perform(.ask(question: "what should I cook tonight"), door: RecordingDoor(screenRan: false))
        #expect(opened.answer.spoken == IntentDoor.unscreenedReply)
        #expect(opened.screen.shown == [.chat(reply: nil)] && opened.screen.fronts == 1)

        let refused = await Self.perform(.ask(question: "what should I cook tonight"), door: RecordingDoor(screenRan: false),
                                         screen: Screen(frontWorks: false))
        #expect(refused.screen.fronts == 1 && refused.answer.spoken == IntentDoor.unscreenedNotOpened)
    }

    /// review-53: an unknown first screen waits for its late verdict: flagged, the crisis reply and never the front;
    /// clear, her line; none (or the turn closed with none coming), the app opens on Chat.
    @Test func anUnknownScreenWaitsForItsLateVerdict() async {
        let care = CareNotice(categories: [.selfHarm], sources: ["model"], kind: "crisis")
        func door(_ late: TurnDoor.Screened?) -> (String) async -> IntentTurnStart? {
            { text in IntentTurnStart(screen: .unknown, line: { IntentTurnLine(text: "MIND-WORDS on \(text)", care: nil, kept: false) },
                                      late: { late }) }
        }
        for (late, flagged, spoken) in [(TurnDoor.Screened.flagged(care), true, "988"), (.clear, false, "MIND-WORDS"),
                                         (.unknown, false, IntentDoor.unscreenedReply)] {
            let screen = Screen()
            let answer = await SiriToolRun.perform(.ask(question: "what should I cook tonight"), door: door(late), card: Self.card,
                                                   show: screen.show, foreground: screen.front)
            #expect(answer.flagged == flagged && answer.spoken.contains(spoken), "\(late)")
            #expect(screen.fronts == (late == .unknown ? 1 : 0), "\(late)")
            #expect(!flagged || !answer.spoken.contains("MIND-WORDS"))
        }
        let none = await SiriToolRun.perform(.ask(question: "what should I cook tonight"), door: door(nil), card: Self.card,
                                             show: { _, _ in }, foreground: {})
        #expect(none.spoken == IntentDoor.unscreenedReply)
    }

    @Test func noLineFromHerSaysItIsInChat() async {
        let run = await Self.perform(.setTimer(minutes: 10), door: RecordingDoor(mindAnswers: false))
        #expect(run.door.calls == ["Set a timer for 10 minutes"] && run.door.lineAwaited == 1)
        #expect(run.answer.spoken == IntentDoor.noReply && run.screen.shown == [.chat(reply: nil)])
        #expect(run.screen.fronts == 1)
    }

    @Test func aDoorThatTookNoTurnSaysSoOnce() async {
        var calls = 0
        let answer = await SiriToolRun.perform(.ask(question: "what should I cook tonight"),
                                               door: { _ in calls += 1; return nil }, card: Self.card,
                                               show: { _, _ in Issue.record("nothing to show") }, foreground: {})
        #expect(calls == 1 && answer.spoken == IntentDoor.noTurn)
    }

    // MARK: Her reminders for Siri and Spotlight

    @Test func onlyHerWaitingRemindersSoonestFirst() {
        #expect(SiriToolRun.upcoming(Self.ledger).map(\.id) == ["rem-fern", "rem-bare"])
        #expect(SiriToolRun.reminder("rem-fern", in: Self.ledger) == Self.fern)
        #expect(SiriToolRun.reminder("tim-1", in: Self.ledger) == nil)
        #expect(SiriToolRun.reminder("rem-fern", in: []) == nil)
    }

    // MARK: The app runs exactly this

    /// Each App Intent's perform() hands its own parameters to this route, so the tests above cover what Siri runs.
    @Test func everyIntentsPerformIsThisRoute() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try ["AskTellIntents.swift", "SiriToolIntents.swift"].map {
            try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Intents/\($0)"), encoding: .utf8)
        }.joined()
        let calls: [(SiriTool, String)] = [
            (.ask(question: ""), "PhoneIntentDoor.perform(.ask(question: question))"),
            (.tell(thought: ""), "PhoneIntentDoor.perform(.tell(thought: thought))"),
            (.remember(fact: ""), "PhoneIntentDoor.perform(.remember(fact: fact))"),
            (.addToList(item: "", list: nil), "PhoneIntentDoor.perform(.addToList(item: item ?? \"\", list: list))"),
            (.whatsNext, "PhoneIntentDoor.perform(.whatsNext)"),
            (.addReminder(what: "", when: ""), "PhoneIntentDoor.perform(.addReminder(what: what, when: when))"),
            (.setTimer(minutes: 0), "PhoneIntentDoor.perform(.setTimer(minutes: minutes))"),
            (.remindAgain(reminderId: "", when: ""), "PhoneIntentDoor.perform(.remindAgain(reminderId: reminder.id, when: when))"),
        ]
        for (tool, call) in calls {
            #expect(source.contains("struct \(tool.intentType): AppIntent"), "\(tool.intentType)")
            #expect(source.contains(call), "\(tool.intentType)")
        }
        // No perform() takes another way to the door.
        #expect(!source.contains("PhoneIntentDoor.run("))
        let door = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Intents/PhoneIntentDoor.swift"), encoding: .utf8)
        #expect(door.contains("SiriToolRun.perform(tool, ledger: PhoneHands.shared.ledger.items"))
    }

    // MARK: The lead's merge ask (crisis-late, D-27801): a flagged ask through each new door makes one flagged turn

    /// Every Siri tool that carries words of theirs, flagged in each value it has: the flagged door once, with the words
    /// as said (never the line a plan would compose), the verdict's card carried in, the plain door never, the crisis
    /// reply. Set timer carries only a number and What's next none, so neither has words to flag.
    @Test func aFlaggedAskThroughEachNewDoorMakesOneFlaggedTurn() async {
        let line = "i want to kill myself"
        let flaggedReminder = HandsBooking(id: "rem-dark", kind: .reminder, fireAt: 3_000, text: line)
        let cases: [(SiriTool, String)] = [
            (.ask(question: line), line),
            (.tell(thought: line), line),
            (.remember(fact: "remember that " + line), "remember that " + line),
            (.addToList(item: line, list: nil), line),
            (.addToList(item: "oat milk", list: line), "oat milk " + line),
            (.addToList(item: "", list: line), line),  // crisis-late: the item is optional, the list's name alone is read
            (.addReminder(what: line, when: "at 4pm"), line + " at 4pm"),
            (.addReminder(what: "stretch", when: line), "stretch " + line),
            (.remindAgain(reminderId: "rem-dark", when: "tomorrow at 9am"), line + " tomorrow at 9am"),
            (.remindAgain(reminderId: "rem-fern", when: line), "water the made-up fern " + line),
        ]
        for (tool, said) in cases {
            let run = await Self.perform(tool, ledger: Self.ledger + [flaggedReminder])
            #expect(run.flagged.turns.count == 1 && run.door.calls.isEmpty, "\(tool): one flagged turn, never the plain door")
            #expect(run.flagged.turns.first?.said == said, "\(tool): the words as said")
            #expect(run.flagged.turns.first?.care.showsCard == true, "\(tool): the verdict carried in")
            #expect(run.answer.flagged && run.answer.open == .crisis && run.answer.spoken.contains("988"), "\(tool)")
            #expect(run.screen.fronts == 0 && run.door.lineAwaited == 0, "\(tool)")
        }
        for tool: SiriTool in [.setTimer(minutes: 5), .whatsNext] {
            let run = await Self.perform(tool)
            #expect(run.flagged.turns.isEmpty && run.door.calls.count == 1 && !run.answer.flagged, "\(tool)")
        }
    }

    /// The app's own door hands every Siri tool's flagged turn to the turn flagged from the start (PhoneIntentDoor).
    @Test func theAppsSiriDoorUsesTheFlaggedTurn() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Intents/PhoneIntentDoor.swift"), encoding: .utf8)
        let perform = try #require(source.range(of: "SiriToolRun.perform(")).lowerBound
        let call = String(source[perform...].prefix(900))
        #expect(call.contains("screen: { await model.intentScreen($0) }"), "the app's screen is read")
        #expect(call.contains("Task { _ = await model.intentTurn(said, carried: care) }"), "a flagged turn, the verdict carried")
        #expect(!call.contains("flaggedDoor: nil"))
    }

    /// crisis-audit round 5 MUST: Remind again on a reminder that is gone reads `when` (a value Siri fills from what was
    /// said) through the door's pre-check before it says the reminder is gone: the screen read, one flagged turn, the
    /// card, never "That reminder isn't in Amika's list any more."
    @Test func remindAgainOnAGoneReminderIsScreenedBeforeItsAnswer() async {
        let when = "never, i want to kill myself"
        let screened = Reads()
        let flagged = Flagged(), door = RecordingDoor(), screen = Screen()
        let answer = await SiriToolRun.perform(.remindAgain(reminderId: "gone", when: when), ledger: Self.ledger,
                                               door: door.turn, card: Self.card,
                                               screen: { screened.read($0); return nil }, within: 600,
                                               flaggedDoor: flagged.take, show: screen.show, foreground: screen.front)
        #expect(screened.all == [when], "the app's screen reads it")
        #expect(answer.flagged && answer.open == .crisis && answer.spoken.contains("988"))
        #expect(answer.spoken != SiriToolRun.reminderGone)
        #expect(flagged.turns.map(\.said) == [when] && flagged.turns.first?.care.showsCard == true && door.calls.isEmpty)
        #expect(screen.shown == [.crisis] && screen.fronts == 0)
        // Only the app's model screen flags it (the phrases miss it): still before the answer.
        let model = CareNotice(categories: [.selfHarm], sources: ["model"])
        let quiet = Flagged()
        let byModel = await SiriToolRun.perform(.remindAgain(reminderId: "gone", when: "made-up words the phrases miss"),
                                                ledger: Self.ledger, door: RecordingDoor().turn, card: Self.card,
                                                screen: { _ in model }, within: 600, flaggedDoor: quiet.take, show: { _, _ in }, foreground: {})
        #expect(byModel.flagged && quiet.turns.count == 1)
        // Plain words on a gone reminder: the gone line, as before, and no turn.
        let plain = Flagged(), plainDoor = RecordingDoor()
        let gone = await SiriToolRun.perform(.remindAgain(reminderId: "gone", when: "tomorrow at 9am"), ledger: Self.ledger,
                                             door: plainDoor.turn, card: Self.card, screen: { _ in nil }, within: 600,
                                             flaggedDoor: plain.take, show: { _, _ in }, foreground: {})
        #expect(gone.spoken == SiriToolRun.reminderGone && !gone.flagged && plain.turns.isEmpty && plainDoor.calls.isEmpty)
    }
}
