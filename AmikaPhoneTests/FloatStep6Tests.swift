// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import XCTest
import AmikaCore
@testable import Amika

/// A voice that records what it was asked (no sound).
@MainActor
final class FakeFloatVoice: FloatVoice {
    var said: [String] = []
    var hushes = 0
    var speaking: Bool { said.count > hushes }
    func say(_ text: String) { said.append(text) }
    func hush() { hushes += 1 }
}

/// What the made-up app says and what the made-up gate was asked (a class: the window's closures read and write it).
@MainActor
final class FakeFloatWorld {
    var senders: [String] = []
    var doing: FloatFacts.Doing?
    var state = PetState.idle
    var voiceOn = true
    var gateOpen = false
    var asked: [ProactiveItem] = []

    /// Hands the window this world.
    func give(to float: AmikaFloat) {
        float.read = { _ in
            FloatReading(state: self.state, voiceOn: self.voiceOn,
                         facts: FloatFacts(doing: self.doing, messages: self.senders.map { FloatFacts.Message(id: $0, sender: $0) }))
        }
        float.admit = { item, _ in
            self.asked.append(item)
            return self.gateOpen
        }
    }
}

/// review-61 (Fable, float at 813a3015f): her voice stops with her bubble, a paused window shows no old bubble, the
/// care state reaching the window is the real one, the crisis screen reads each line, the bubble's words are withheld
/// in care. Every time and hour is made up (R-024); her lines are made up, read by the window as booked.
@MainActor
final class FloatStep6Tests: XCTestCase {
    private var voice = FakeFloatVoice()
    private var savedVoice: (any FloatVoice)?
    private var savedReader: (@MainActor @Sendable () async -> [FloatLine])?
    private var uptime: TimeInterval = 0
    /// Each test's own made-up time, an hour apart, so one test's bubble never holds the next one's line back.
    private static var run = 0
    /// The made-up uptime only goes forward across tests, as a phone's does: her window's clock is shared.
    private static var lastUptime: TimeInterval = 0
    private var at = Date(timeIntervalSinceReferenceDate: 800_000_000)

    override func setUp() async throws {
        let float = AmikaFloat.shared
        savedVoice = float.voice
        savedReader = float.readLines
        Self.run += 1
        at = Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(Self.run) * 3600)
        uptime = max(ProcessInfo.processInfo.systemUptime, Self.lastUptime) + 10
        voice = FakeFloatVoice()
        float.voice = voice
        float.voiceOn = true
        // Made-up facts only: never this app's own model, clock, quiet hours or ledger (R-024).
        float.read = { _ in nil }
        float.refreshMessages = {}
        float.voiceMayPlay = { care, _ in !care }
        float.admit = { _, _ in false }
    }

    override func tearDown() async throws {
        let float = AmikaFloat.shared
        if let savedVoice { float.voice = savedVoice }
        if let savedReader { float.readLines = savedReader }
        float.lines = []
        float.voiceOn = false
        if float.floating { float.stopped() }
        float.read = { FloatFactsSource.read($0) }
        float.refreshMessages = { FloatFactsSource.refreshMessages() }
        float.voiceMayPlay = { FloatFactsSource.voiceMayPlay(care: $0, at: $1) }
        float.admit = { FloatFactsSource.admit($0, care: $1) }
        FloatSwitch.set(false)
    }

    /// The window is up, reading `lines` as her booked ones.
    private func floatWith(_ lines: [FloatLine]) {
        let float = AmikaFloat.shared
        float.readLines = { lines }
        float.lines = lines
        float.started()
    }

    private func tick(_ seconds: TimeInterval, _ conditions: FloatConditions) {
        uptime += 1
        Self.lastUptime = uptime
        _ = AmikaFloat.shared.tick(at.addingTimeInterval(seconds), uptime: uptime, now: conditions)
    }

    func testALateFlagStopsHerVoiceWithHerBubble() {
        floatWith([FloatLine(id: "r1", text: "Time for your walk.", at: at)])
        tick(0, FloatConditions(hour: 14))
        XCTAssertEqual(voice.said, ["Time for your walk."])
        XCTAssertTrue(voice.speaking)
        tick(1, FloatConditions(care: true, hour: 14))
        XCTAssertFalse(voice.speaking, "care clears the bubble and stops her voice")
    }

    func testClosingTheWindowOrComingBackStopsHerVoice() {
        floatWith([FloatLine(id: "r2", text: "Your tea is ready.", at: at)])
        tick(0, FloatConditions(hour: 14))
        XCTAssertTrue(voice.speaking)
        AmikaFloat.shared.appBecameActive()
        XCTAssertFalse(voice.speaking, "the app forward: she stops")

        voice.say("again")
        AmikaFloat.shared.stopped()
        XCTAssertFalse(voice.speaking, "the window closed: she stops")
    }

    func testAPausedWindowShowsNoOldBubble() {
        let float = AmikaFloat.shared
        floatWith([FloatLine(id: "r3", text: "Look outside.", at: at)])
        tick(0, FloatConditions(hour: 14))
        XCTAssertTrue(float.showsImage)
        XCTAssertEqual(float.renderer.lastBubble, "Look outside.")
        tick(1, FloatConditions(heat: .critical, hour: 14))
        XCTAssertFalse(float.showsImage, "critical heat: the layer is cleared, not left on its last bubble")
        XCTAssertFalse(voice.speaking)

        tick(2, FloatConditions(hour: 14))
        XCTAssertTrue(float.showsImage)
        float.memoryLow(at: at)
        XCTAssertFalse(float.showsImage, "memory low: the layer is cleared")
    }

    func testTheCrisisScreenReadsEachLineFirst() {
        floatWith([FloatLine(id: "r4", text: "I want to kill myself", at: at)])
        tick(0, FloatConditions(hour: 14))
        XCTAssertTrue(voice.said.isEmpty, "a flagged line is never said")
        XCTAssertNil(AmikaFloat.shared.renderer.lastBubble)
    }

    func testTheBubblesWordsAreWithheldInCare() {
        let renderer = FloatRenderer(seed: 9, start: at)
        let bubble = FloatBubble(text: "Time for your walk.", waving: true, wave: 0)
        _ = renderer.image(at: at, state: .idle, conditions: FloatConditions(hour: 14), bubble: bubble)
        XCTAssertEqual(renderer.lastBubble, "Time for your walk.")
        _ = renderer.image(at: at.addingTimeInterval(1), state: .idle, conditions: FloatConditions(care: true, hour: 14),
                           bubble: bubble)
        XCTAssertNil(renderer.lastBubble, "in care the window shows no words")
    }

    // MARK: the field report on build 51: she says what is going on

    func testTheLineIsAlwaysThereAndSaysWhatSheIsDoing() {
        let float = AmikaFloat.shared
        let world = FakeFloatWorld()
        floatWith([])
        tick(0, FloatConditions(hour: 14))
        XCTAssertEqual(float.renderer.lastStatus, FloatStatus.here)
        world.doing = .thinking
        world.state = .thinking
        world.give(to: float)
        tick(1, FloatConditions(hour: 14))
        XCTAssertEqual(float.renderer.lastStatus, "Thinking about your message…")
        XCTAssertEqual(float.renderer.lastState, .thinking)
        tick(2, FloatConditions(care: true, hour: 14))
        XCTAssertNil(float.renderer.lastStatus, "in care no line")
    }

    func testANewMessageMakesHerWaveAndIsSaidOnlyThroughTheGate() {
        let float = AmikaFloat.shared
        let world = FakeFloatWorld()
        world.senders = ["Alex"]
        world.give(to: float)
        floatWith([])
        tick(0, FloatConditions(hour: 14))
        XCTAssertTrue(world.asked.isEmpty, "there when she came out: no news")
        XCTAssertFalse(float.renderer.lastWaving)

        world.senders = ["Alex", "Sam"]
        tick(1, FloatConditions(hour: 14))
        XCTAssertEqual(float.renderer.lastStatus, "2 new messages: Alex, Sam")
        XCTAssertTrue(float.renderer.lastWaving, "she looks up and waves")
        XCTAssertEqual(world.asked.map(\.kind), [.floatUpdate])
        XCTAssertTrue(voice.said.isEmpty, "the gate held it")

        world.gateOpen = true
        world.senders = ["Alex", "Sam", "Kim"]
        tick(2, FloatConditions(hour: 14))
        XCTAssertEqual(voice.said, ["You have 3 new messages from Alex, Sam and others."])

        world.senders.append("Noor")
        tick(3, FloatConditions(care: true, hour: 14))
        XCTAssertEqual(world.asked.count, 2, "in care nothing is even asked")
    }

    func testHerVoiceOffSaysNothingAndAsksNothing() {
        let float = AmikaFloat.shared
        let world = FakeFloatWorld()
        world.voiceOn = false
        world.gateOpen = true
        world.give(to: float)
        floatWith([])
        tick(0, FloatConditions(hour: 14))
        world.senders = ["Alex"]
        tick(1, FloatConditions(hour: 14))
        XCTAssertTrue(world.asked.isEmpty)
        XCTAssertTrue(voice.said.isEmpty)
        XCTAssertEqual(float.renderer.lastStatus, "New message from Alex", "the line still says it")
    }

    func testAFlaggedNameNeverShows() {
        let float = AmikaFloat.shared
        let world = FakeFloatWorld()
        world.senders = ["I want to kill myself"]
        world.give(to: float)
        floatWith([])
        tick(0, FloatConditions(hour: 14))
        XCTAssertEqual(float.renderer.lastStatus, "New message")
    }

    /// The care state the window reads is the book's own: a care hold set there reaches conditions (after the
    /// defaults change), and is gone once lifted.
    func testTheWindowReadsTheRealCareState() {
        let key = SpeaksFirstBook.ledgerKey
        let saved = UserDefaults.standard.data(forKey: key)
        defer {
            if let saved { UserDefaults.standard.set(saved, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
            AmikaFloat.shared.careChanged()
        }
        let now = Date()
        SpeaksFirstPhone.book.update { $0.lastFlaggedAt = now }
        AmikaFloat.shared.careChanged()
        XCTAssertTrue(AmikaFloat.shared.conditions(now).care, "flagged just now: care")
        UserDefaults.standard.removeObject(forKey: key)
        AmikaFloat.shared.careChanged()
        XCTAssertFalse(AmikaFloat.shared.conditions(now).care)
    }
}
