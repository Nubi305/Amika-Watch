import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt (the lead): she never looks frozen. With none of her words on screen after 12 s, Chat and her face show
/// she is still thinking; her first words or the turn's end take it away; nothing is cut. Time is a fake clock moved
/// only by the wait's own pauses (R-024: no date).
@Suite("She shows she is still thinking")
struct StillThinkingTests {
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var t = 0.0
        /// Her first words show at this fake time (nil: never).
        let wordsAt: Double?
        init(wordsAt: Double?) { self.wordsAt = wordsAt }
        var now: Double { lock.withLock { t } }
        func advance(_ by: Double) { lock.withLock { t += by } }
        var wordsCame: Bool { lock.withLock { wordsAt.map { t >= $0 } ?? false } }
    }

    private func wait(_ clock: Clock) async -> Bool {
        await StillThinking.wait(now: { clock.now }, pause: { clock.advance($0) }, settled: { clock.wordsCame })
    }

    @Test func twelveSecondsWithNoWordsShowsStillThinking() async {
        let clock = Clock(wordsAt: nil)
        #expect(await wait(clock))
        #expect(clock.now >= 12 && clock.now < 12.5)  // at 12 s, not before and not long after
    }

    @Test func wordsBeforeTwelveSecondsShowNothing() async {
        let clock = Clock(wordsAt: 5)
        #expect(await wait(clock) == false)
        #expect(clock.now < 12)
    }

    @Test func wordsAtOnceShowNothing() async {
        let clock = Clock(wordsAt: 0)
        #expect(await wait(clock) == false)
        #expect(clock.now == 0)
    }

    @Test func theTurnsEndCancelsTheWait() async {
        let clock = Clock(wordsAt: nil)
        let waiting = Task { await StillThinking.wait(now: { clock.now }, pause: { _ in await Task.yield() }, settled: { false }) }
        waiting.cancel()
        #expect(await waiting.value == false)
    }

    @Test func theWaitIsTwelveSeconds() {
        #expect(StillThinking.after == 12)
    }

    @Test func wordsAreSetOnce() {
        let words = StillThinking.Words()
        #expect(!words.came)
        words.set()
        #expect(words.came)
    }

    @Test func chatSaysStillThinkingWhileSheThinks() {
        var status = ChatStatus(phase: .thinking)
        #expect(status.label == "Amika is thinking...")
        status.stillThinking = true
        #expect(status.label == "Amika is still thinking...")
        #expect(status.symbol == "hourglass")
        #expect(status.accessibilityLabel == "Amika is still thinking")
        #expect(status.isBusy)  // Stop stays
        status.phase = .speaking  // her words: it ends
        #expect(!status.stillThinking && status.label == "Amika is speaking")
        status.phase = .thinking
        #expect(status.label == "Amika is thinking...")  // a later thinking starts plain
    }

    @Test func herFaceShowsHerThinkingLookAndLosesItAtHerWords() {
        var pet = PetPhoneTurn()
        pet.stillThinking()
        #expect(pet.phase == .thinking)
        pet.stillThinkingEnded()
        #expect(pet.phase == .none)
    }

    @Test func herFaceKeepsALookStillThinkingDidNotPutOn() {
        var pet = PetPhoneTurn()
        pet.waitingOnBridge()  // a voice turn's thinking
        pet.stillThinking()
        pet.stillThinkingEnded()
        #expect(pet.phase == .thinking)
        var talking = PetPhoneTurn()
        talking.stillThinking()
        _ = talking.replied(mood: .talking)  // she answered: the end of still-thinking leaves her talking
        talking.stillThinkingEnded()
        #expect(talking.phase == .talking)
    }
}

@Suite("Still thinking in the app")
struct StillThinkingWiringTests {
    private func source(_ path: String) throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func herTurnShowsStillThinkingAndHerWordsOrItsEndClearIt() throws {
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        let her = try PhoneHandsTurnBeginsWiringTests.body(of: "answerOnIPhone", in: model)
        let wait = try #require(her.range(of: "guard await StillThinking.wait(after: StillThinking.after - StillThinking.faceAfter, settled: { words.came })"))
        let run = try #require(her.range(of: "var (relay, _) = await streaming.run(events,"))
        let shown = try #require(her.range(of: "if !words.came { words.set(); petStillThinking(false, publish: fromWatch) }"))
        let end = try #require(her.range(of: "still.cancel()\n        streaming.stillThinking(false)\n        petStillThinking(false, publish: fromWatch)"))
        #expect(wait.lowerBound < run.lowerBound && run.lowerBound < shown.lowerBound && shown.lowerBound < end.lowerBound)
        #expect(her.contains("self.streaming.stillThinking(true)\n            self.petStillThinking(true, publish: fromWatch)"))
    }

    /// Home publishes at every change of her state, so "in the app only" must hold inside the publish itself; and no
    /// happy bounce while care lasts, whatever a clear turn's mood was (the review of 2026-12-22).
    @Test func aFaceInTheAppOnlyIsNotPublishedAndCareIsNeverHappy() throws {
        let pet = try source("AmikaPhone/Pet/PhonePet.swift")
        #expect(pet.contains("petFaceOnly = on && !publish"))
        #expect(pet.contains("petFaceOnly && petPhone.phase == .thinking ? .none : petPhone.phase"))
        #expect(pet.contains("PetSnapshot(state: petLook(petTalkPublished),"))
        #expect(pet.contains("PhoneHerActivity.pet(talking: petTalkPublished != .none,"))  // everywhere step 3's activity
        #expect(pet.contains("return AliveCareSource.now ? state.inCare : state"))
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("(holds, repair, turnVerdict?.showsCard == true || AliveCareSource.now)"))
    }

    @Test func chatClearsItAtHerFirstWords() throws {
        let relay = try source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(relay.contains("if !draft.text.isEmpty { status.stillThinking = false }"))
        #expect(relay.contains("status.stillThinking = on && status.phase == .thinking && draft.text.isEmpty"))
    }

    @Test func theProbeLogsTheMainThreadsLongestGap() throws {
        let probe = try source("AmikaPhone/Services/ReleaseProbe.swift")
        #expect(probe.contains("mainGap(log)"))
        #expect(probe.contains("timer.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(5))"))
        #expect(probe.contains("DispatchSource.makeTimerSource(queue: .main)"))
    }

    /// The ask wakes the main thread, so it comes only once the window has already failed the 3 s bar.
    @Test func theProbeAsksTheRunLoopItselfOnlyPastTheBar() throws {
        let probe = try source("AmikaPhone/Services/ReleaseProbe.swift")
        #expect(probe.contains("private static let askLoopAt = 4"))
        #expect(probe.contains("if level == askLoopAt { askLoop(log) }"))
        #expect(probe.contains("private static let levels = [1, 2, 4, 8, 16, 32]"))
        #expect(probe.contains("CFRunLoopPerformBlock(main, CFRunLoopMode.commonModes.rawValue) { @Sendable in"))
        #expect(probe.contains("CFRunLoopWakeUp(main)"))
    }
}
