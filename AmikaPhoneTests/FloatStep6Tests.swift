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
    private var at = Date(timeIntervalSinceReferenceDate: 800_000_000)

    override func setUp() async throws {
        let float = AmikaFloat.shared
        savedVoice = float.voice
        savedReader = float.readLines
        Self.run += 1
        at = Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(Self.run) * 3600)
        uptime = ProcessInfo.processInfo.systemUptime
        voice = FakeFloatVoice()
        float.voice = voice
        float.voiceOn = true
    }

    override func tearDown() async throws {
        let float = AmikaFloat.shared
        if let savedVoice { float.voice = savedVoice }
        if let savedReader { float.readLines = savedReader }
        float.lines = []
        float.voiceOn = false
        if float.floating { float.stopped() }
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
