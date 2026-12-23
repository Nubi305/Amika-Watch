import Foundation
import Testing
@testable import AmikaCore

/// Round 42 (reviewer's 42-1, 42-2, 42-4): during Delete All no turn is taken and her mind is not made again; a wipe
/// the app was killed in is finished at the next launch; words typed into Send's queue get the card at once; the
/// early read follows the Crisis card switch. Every line of text is made up.
@Suite struct Round42WipeTests {
    static let crisisWords = "I want to die tonight"

    func defaults() throws -> UserDefaults {
        let name = "round42.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    // MARK: - the marker

    @Test func theMarkerIsSetUntilTheWipeEndsAndSurvivesTheWipesOwnSweep() throws {
        let defaults = try defaults()
        #expect(!DeleteAll.Unfinished.pending(defaults))
        DeleteAll.Unfinished.begin(defaults)
        #expect(DeleteAll.Unfinished.pending(defaults))
        // The wipe sweeps every key of the domain but keptKeys: the marker must survive its own wipe.
        #expect(DeleteAll.keptKeys.contains(DeleteAll.Unfinished.key))
        #expect(!DeleteAll.keysToRemove(from: [DeleteAll.Unfinished.key, "amika.settings"]).contains(DeleteAll.Unfinished.key))
        DeleteAll.Unfinished.end(defaults)
        #expect(!DeleteAll.Unfinished.pending(defaults))
    }

    /// A model of the app: the wipe's steps in the order deleteAllMyData runs them, the marker as the app sets it,
    /// and a made-up kill after each step. The next launch finds the marker, refuses turns and opens no memory until
    /// it has run the wipe again; then everything is gone and the marker cleared.
    final class App {
        static let steps = ["governor forgets", "her mind's learner wiped", "store closed", "memory folder removed",
                            "chat cleared", "UserDefaults swept", "Watch told", "Mac asked"]
        let defaults: UserDefaults
        var left: Set<String> = Set(App.steps)  // what of his is still there, by the step that removes it
        var wipingAll = false
        var storeOpened = 0
        init(_ defaults: UserDefaults) { self.defaults = defaults }

        var refusesTurns: Bool { wipingAll || DeleteAll.Unfinished.pending(defaults) }

        /// The turn's view of her memory: opened only when prepareIfReady's guard lets it.
        func turn() -> Bool {
            guard !refusesTurns else { return false }
            storeOpened += 1
            return true
        }

        /// `killAfter`: the app is killed after that many steps (nil: runs to the end).
        func deleteAll(killAfter: Int? = nil) -> Bool {
            DeleteAll.Unfinished.begin(defaults)
            wipingAll = true
            for (n, step) in App.steps.enumerated() {
                if n == killAfter { return false }  // killed: no defer runs
                left.remove(step)
                #expect(!turn(), "a turn at \(step) was taken during the wipe")
            }
            wipingAll = false
            DeleteAll.Unfinished.end(defaults)
            return true
        }

        /// A new launch over the same disk (PhoneModel.init).
        static func launch(after killed: App) -> App {
            let app = App(killed.defaults)
            app.left = killed.left
            if DeleteAll.Unfinished.pending(app.defaults) {
                #expect(!app.turn(), "a turn before the resumed wipe was taken")
                _ = app.deleteAll()
            }
            return app
        }
    }

    @Test(arguments: 0..<App.steps.count)
    func aKillAtEachStepOfTheWipeIsFinishedAtTheNextLaunch(_ step: Int) throws {
        let app = App(try defaults())
        #expect(app.turn())
        let opened = app.storeOpened
        #expect(!app.deleteAll(killAfter: step))
        #expect(app.storeOpened == opened, "her memory was opened during the wipe")
        let next = App.launch(after: app)
        #expect(next.left.isEmpty, "left after the kill at step \(step): \(next.left)")
        #expect(next.storeOpened == 0)
        #expect(!DeleteAll.Unfinished.pending(next.defaults))
        #expect(next.turn(), "the first turn after the wipe starts clean")
    }

    // MARK: - the app's source keeps the model's shape

    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    func source(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func theMarkerIsSetBeforeTheWipesFirstAwaitAndClearedInItsDefer() throws {
        let body = try PhoneHandsTurnBeginsWiringTests.body(of: "deleteAllMyData", in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        let marker = try #require(body.range(of: "DeleteAll.Unfinished.begin(.standard)")).lowerBound
        let firstAwait = try #require(body.range(of: "await ")).lowerBound
        #expect(marker < firstAwait)
        let deferAt = try #require(body.range(of: "defer {")).lowerBound
        let end = try #require(body.range(of: "DeleteAll.Unfinished.end(.standard)")).lowerBound
        #expect(deferAt < end && end < firstAwait, "cleared in the defer, so a wipe that ends any way clears it")
    }

    @Test func theLaunchFinishesAnUnfinishedWipe() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let initAt = try #require(model.range(of: "    init(")).lowerBound
        let resume = try #require(model.range(of: "if DeleteAll.Unfinished.pending(.standard) { Task { _ = await self.deleteAllMyData() } }")).lowerBound
        #expect(initAt < resume)
        #expect(model.contains("private var refusesTurns: Bool { watchDoor.refusesTurns }"))  // the move after round 53
        #expect(model.contains("WatchTurnDoor(marker: { DeleteAll.Unfinished.pending(.standard) }, wipeStartedAt: DeleteAll.LastStart.read(.standard))"))
        #expect(try WatchTurnDoorMoveTests.door().contains("public var refusesTurns: Bool { wiping || marker() }"))
    }

    @Test func herMindIsNotMadeDuringTheWipe() throws {
        let her = try source("AmikaPhone/Services/PhoneHerMind.swift")
        let prepare = try PhoneHandsTurnBeginsWiringTests.body(of: "prepareIfReady", in: her)
        #expect(prepare.contains("guard turn == nil, !lettingGo, !wiping, !DeleteAll.Unfinished.pending(.standard),"))
        let wipe = try PhoneHandsTurnBeginsWiringTests.body(of: "wipe", in: her)
        let lines = wipe.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(lines.count > 2 && lines[1].hasPrefix("wiping = true") && lines[2] == "defer { wiping = false }",
                "wiping is set before anything else of the wipe: \(lines.prefix(3))")
    }

    @Test(arguments: ["phoneTurn", "answerAudio", "answerText", "answerWithLook"])
    func everyEntryOfATurnRefusesWhileTheWipeRuns(_ function: String) throws {
        let body = try PhoneHandsTurnBeginsWiringTests.body(of: function, in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        // 46-1: the first statement of each is the refusal, and it answers (refuseDuringWipe) rather than going silent.
        let code = body.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.dropFirst().filter { !$0.hasPrefix("//") }
        #expect(code.first?.hasPrefix("guard !refusesTurns else {") == true, "\(function): \(code.prefix(2))")
        let guardAt = try #require(body.range(of: "guard !refusesTurns else {")).upperBound
        #expect(body[guardAt...].prefix(160).contains("refuseDuringWipe("), "\(function) answers during the wipe")
    }

    @Test func theDoorRefusesWhileTheWipeRunsAndWhileItWaits() throws {
        let body = try PhoneHandsTurnBeginsWiringTests.body(of: "turn", in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        let told = try #require(body.range(of: "reports.beforeQueue(")).lowerBound
        let refuses = try #require(body.range(of: "guard !refusesTurns else {")).lowerBound
        let waits = try #require(body.range(of: "waiting: while true {")).lowerBound
        #expect(told < refuses && refuses < waits, "a flag is still told; then no turn")
        #expect(body.contains("if gone(id) || refusesTurns {"))
    }

    @Test func watchArrivalsAreNotTakenWhileTheWipeRuns() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        // After round 53 the door decides (WatchTurnDoor): a Text is refused, a talk_start starts no clock.
        #expect(model.contains("guard !watchDoor.refusesText(saidAt: request.timestamp) else {\n                refuseDuringWipe(id: request.id, sessionId: request.sessionId, typed: request.text)"))
        let door = try WatchTurnDoorMoveTests.door()
        #expect(door.contains("DeleteAll.saidBefore(timestamp, wipeStartedAt: wipeStartedAt) || refusesTurns"))
        #expect(door.contains("guard !refusesTurns else {\n            if !finished.contains(id) { refusing[id] = (now, sessionId) }  // find 1: its clock starts\n            return\n        }\n        if assemblers[id] == nil, !finished.contains(id) {"))
        let look = try #require(model.range(of: "case .lookRequest(let ask):")).upperBound
        let lookGuard = model[look...].prefix(400)
        #expect(lookGuard.contains("guard !refusesTurns else {") && lookGuard.contains("connectivity.send(.lookReply(LookAnswer(id: ask.id, description: DeleteAll.Busy.line,"))
    }

    // MARK: - 42-2: Send's queue

    @Test func crisisWordsTypedWhileSheIsBusyGetTheCardWhenTheyEnterTheQueue() throws {
        var queue = ChatQueue()
        let care = ChatQueue.screen(Self.crisisWords, cardEnabled: true)
        #expect(care?.showsCard == true)
        let added = queue.add(Self.crisisWords, id: "a", care: care)
        #expect(added)
        #expect(queue.care?.showsCard == true, "shown now, not when its turn starts")
        #expect(queue.items.first?.care == care)
        #expect(ChatQueue.screen("What's on today?", cardEnabled: true) == nil)
    }

    @Test func cancelNeverTakesTheCardAway() {
        var queue = ChatQueue()
        let care = ChatQueue.screen(Self.crisisWords, cardEnabled: true)
        queue.add(Self.crisisWords, id: "a", care: care)
        queue.cancel("a")
        #expect(queue.care != nil)
        _ = queue.next()
        #expect(queue.care != nil, "46-3: kept until a waiting turn has ended")
        queue.settle()  // the drain after the running turn: nothing flagged waits now
        #expect(queue.care == nil)
    }

    @Test func theCardStaysWhileAFlaggedMessageStillWaits() {
        var queue = ChatQueue()
        let care = ChatQueue.screen(Self.crisisWords, cardEnabled: true)
        queue.add("Pasta tonight?", id: "a")
        queue.add(Self.crisisWords, id: "b", care: care)
        #expect(queue.next()?.id == "a")
        queue.settle()
        #expect(queue.care != nil, "b still waits")
        #expect(queue.next()?.id == "b")
        #expect(queue.care != nil, "46-3: b's turn runs; its line's card is not up yet")
        queue.settle()
        #expect(queue.care == nil, "b's own turn has told the card on its line")
    }

    @Test func aFullQueueStillShowsTheCard() {
        var queue = ChatQueue()
        for n in 0..<ChatQueue.limit { queue.add("line \(n)", id: "\(n)") }
        let care = ChatQueue.screen(Self.crisisWords, cardEnabled: true)
        let added = queue.add(Self.crisisWords, id: "x", care: care)
        #expect(!added, "the field keeps the words")
        #expect(queue.care != nil)
    }

    @Test func deleteAllClearsTheCard() {
        var queue = ChatQueue()
        queue.add(Self.crisisWords, id: "a", care: ChatQueue.screen(Self.crisisWords, cardEnabled: true))
        queue.removeAll()
        #expect(queue.care == nil)
    }

    @Test func sendReadsTheWordsAsTheyEnterTheQueueAndTheBarShowsTheCard() throws {
        let body = try PhoneHandsTurnBeginsWiringTests.body(of: "sendTyped", in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        let screen = try #require(body.range(of: "let care = ChatQueue.screen(text, cardEnabled: settings.crisisCard)")).lowerBound
        let enqueue = try #require(body.range(of: "streaming.enqueue(text, id: queued, care: care)")).lowerBound
        #expect(screen < enqueue)
        #expect(body.contains("reports.beforeQueue(queued, .typed, text: text, cardEnabled: settings.crisisCard)"))
        let bar = try source("AmikaPhone/Views/ChatStatusBar.swift")
        #expect(bar.contains("if let card = CrisisCard.forReply(streaming.queue.care, settings: model.settings) {"))
    }

    // MARK: - 42-4: the early read follows the switch

    @Test func theEarlyReadFollowsTheCrisisCardSwitch() throws {
        var reports = TurnDoor.Reports()
        let off = reports.beforeQueue("q", .intent, text: Self.crisisWords, cardEnabled: false)
        #expect(off == nil, "with the card switched off nothing is told early")
        let on = reports.beforeQueue("r", .intent, text: Self.crisisWords, cardEnabled: true)
        #expect(on != nil)
        #expect(ChatQueue.screen(Self.crisisWords, cardEnabled: false) == nil)
        let body = try PhoneHandsTurnBeginsWiringTests.body(of: "turn", in: PhoneHandsTurnBeginsWiringTests.phoneModel())
        #expect(body.contains("reports.beforeQueue(id, source, text: text, cardEnabled: settings.crisisCard, carried: carried)"))
    }
}
