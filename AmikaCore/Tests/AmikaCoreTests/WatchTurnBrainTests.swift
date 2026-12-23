import Foundation
import Testing
@testable import AmikaCore

/// ways-in take 1: what the Watch sends is answered on the iPhone with no Mac. Fixed clock (R-024).
@Suite("ways-in take 1: a Watch turn with no Mac goes to the iPhone's brain")
struct WatchTurnBrainTests {
    static let t0: TimeInterval = 1_800_000_000
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// A turn typed on the Watch, as the iPhone receives it from the wire.
    static func received(_ text: String) throws -> TextRequest {
        let sent = WatchTurnBrain.textRequest(id: "w1", sessionId: "s1", text: text, timestamp: t0, context: WatchContext())
        let wire = WCMessage.textRequest(sent).dictionary()
        guard case .textRequest(let got) = try #require(WCMessage(dictionary: wire)) else {
            Issue.record("not a text request")
            throw CancellationError()
        }
        return got
    }

    @Test func aTypedWatchTurnAsksForPartsAsATalkDoes() throws {
        let got = try Self.received("what should I cook tonight")
        #expect(got.streams && got.text == "what should I cook tonight")
    }

    /// The bar: no Mac ever paired, her mind ready: the Watch's turn is hers, on this iPhone.
    @Test func withNoMacTheIPhoneAnswersTheWatchsTurn() throws {
        let got = try Self.received("what should I cook tonight")
        let away = WatchTurnBrain.macAway(paired: false, lite: LiteSwitch(), herMindReady: true, now: Self.t0)
        #expect(away)
        let answer = TurnAnswerer.decide(setting: .auto, need: nil, herMindReady: true, liteAvailable: true, macAway: away,
                                         speed: BrainSpeed(), now: Self.t0)
        #expect(got.streams && answer.choice.brain == .iPhone && answer.mind == .her && answer.choice.reason == .macAway)
        // Before her mind is on the iPhone a Mac never paired is away too (first-run step 6, PhoneOnlyTurn.macAway):
        // nothing to try first, so Lite answers it on this iPhone at once. A paired Mac without her mind is still tried.
        #expect(WatchTurnBrain.macAway(paired: false, lite: LiteSwitch(), herMindReady: false, now: Self.t0))
        #expect(!WatchTurnBrain.macAway(paired: true, lite: LiteSwitch(), herMindReady: false, now: Self.t0))
    }

    @Test func aMacHeardFromJustNowIsThere() {
        var lite = LiteSwitch()
        _ = lite.record(.answered, now: Self.t0)
        #expect(!WatchTurnBrain.macAway(paired: true, lite: lite, herMindReady: true, now: Self.t0 + 10))
        #expect(WatchTurnBrain.macAway(paired: false, lite: lite, herMindReady: true, now: Self.t0 + 10))  // unpaired since
    }

    /// Both ends use it: the Watch sends its typed turns this way, the iPhone decides "away" this way, and the iPhone
    /// still asks its own brain first for every turn that asked for parts.
    @Test func theAppsUseIt() throws {
        let watch = try String(contentsOf: Self.repo.appendingPathComponent("AmikaWatch/ViewModels/WatchViewModel.swift"), encoding: .utf8)
        #expect(watch.contains("WatchTurnBrain.textRequest(id: talkId"))
        #expect(!watch.contains("let request = TextRequest("))
        let phone = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(phone.contains("var macAway = PhoneOnlyTurn.macAway(paired: paired, liteMode: liteSwitch.mode == .lite, herMindReady: herReady,"))  // the same rule
        #expect(phone.contains("presence: presence)"))
        #expect(phone.contains("let presence = MacPresence.of(paired: paired, lite: liteSwitch, now: nowStamp)"))
        #expect(phone.contains("if streams, await answerOnIPhone(id: id, sessionId: sessionId, text: text, pcm: nil"))
        #expect(phone.contains("if streams, await answerOnIPhone(id: id, sessionId: sessionId, text: nil, pcm: pcm"))
    }
}
