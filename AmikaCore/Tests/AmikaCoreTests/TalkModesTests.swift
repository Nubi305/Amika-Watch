import Foundation
import Testing
@testable import AmikaCore

private let listening = TalkState.listening(startedAt: 0)
private let speaking = TalkState.speaking(text: "Hi", fallback: false)
private let thinking = TalkState.thinking(since: 0, slow: false)

@Suite("Talk modes (#6, #26): hold, tap, voice chat")
struct TalkModesTests {
    @Test func holdToTalkIsTheDefault() {
        #expect(AmikaSettings().talkMode == .holdToTalk)
        #expect(TalkModeController().mode == .holdToTalk)
        #expect(TalkMode.allCases.map(\.rawValue) == ["hold_to_talk", "tap_to_talk", "voice_chat"])
    }

    @Test func pressStartsAndReleaseSendsWithHaptics() {
        var c = TalkModeController(mode: .holdToTalk)
        #expect(c.handle(.pressDown, talk: .idle, now: 10) == TalkStep(.startListening, haptic: .click))
        #expect(c.isPressed)
        #expect(c.handle(.release, talk: listening, now: 11.2) == TalkStep(.sendTurn, haptic: .success))
        #expect(!c.isPressed)
    }

    @Test func aPressShorterThanTheMinimumIsDiscarded() {
        var c = TalkModeController(mode: .holdToTalk)
        _ = c.handle(.pressDown, talk: .idle, now: 10)
        #expect(c.handle(.release, talk: listening, now: 10.1) == TalkStep(.discardTurn, haptic: .click))
        _ = c.handle(.pressDown, talk: .idle, now: 20)
        #expect(c.handle(.release, talk: listening, now: 20.16).action == .sendTurn)
        #expect(TalkModeController.minimumHold == 0.15)
    }

    @Test func aCancelledPressThrowsTheTurnAway() {
        var c = TalkModeController(mode: .holdToTalk)
        #expect(c.handle(.pressCancelled, talk: .idle, now: 0) == .nothing)
        _ = c.handle(.pressDown, talk: .idle, now: 0)
        #expect(c.handle(.pressCancelled, talk: listening, now: 3) == TalkStep(.discardTurn, haptic: .click))
        #expect(!c.isPressed && c.handle(.release, talk: listening, now: 4) == .nothing)
    }

    @Test func releaseAfterTheTurnAlreadyEndedDoesNothing() {
        var c = TalkModeController(mode: .holdToTalk)
        _ = c.handle(.pressDown, talk: .idle, now: 0)
        // The 15 s cap moved the machine to thinking while the finger was still down.
        #expect(c.handle(.release, talk: thinking, now: 16) == .nothing)
        #expect(c.handle(.release, talk: listening, now: 17) == .nothing)  // no press in progress
    }

    @Test func holdIgnoresSilenceWhilePressedButNotAfterATap() {
        var c = TalkModeController(mode: .holdToTalk)
        _ = c.handle(.pressDown, talk: .idle, now: 0)
        #expect(c.handle(.silenceDetected, talk: listening, now: 3) == .nothing)
        var tapped = TalkModeController(mode: .holdToTalk)
        #expect(tapped.handle(.tap, talk: .idle, now: 0).action == .startListening)  // Double Tap / VoiceOver
        #expect(tapped.handle(.silenceDetected, talk: listening, now: 3).action == .sendTurn)
    }

    @Test func pressingWhileSheSpeaksInterrupts() {
        var c = TalkModeController(mode: .holdToTalk)
        #expect(c.handle(.pressDown, talk: speaking, now: 0) == TalkStep(.interruptAndListen, haptic: .click))
        #expect(c.handle(.release, talk: listening, now: 2).action == .sendTurn)
    }

    @Test func pressWhileThinkingOrInOtherModesDoesNothing() {
        var hold = TalkModeController(mode: .holdToTalk)
        #expect(hold.handle(.pressDown, talk: thinking, now: 0) == .nothing && !hold.isPressed)
        var tap = TalkModeController(mode: .tapToTalk)
        #expect(tap.handle(.pressDown, talk: .idle, now: 0) == .nothing)
        #expect(tap.handle(.release, talk: .idle, now: 1) == .nothing)
    }

    @Test func tapToTalkTogglesAndSilenceSends() {
        var c = TalkModeController(mode: .tapToTalk)
        #expect(c.handle(.tap, talk: .idle, now: 0) == TalkStep(.startListening, haptic: .click))
        #expect(c.handle(.tap, talk: listening, now: 2) == TalkStep(.sendTurn, haptic: .success))
        #expect(c.handle(.tap, talk: thinking, now: 3) == .nothing)
        #expect(c.handle(.silenceDetected, talk: listening, now: 4).action == .sendTurn)
        #expect(c.handle(.replyFinished, talk: .idle, now: 5) == .nothing)  // no auto-restart outside voice chat
        #expect(c.handle(.tap, talk: .failed(.didNotHear), now: 6).action == .startListening)
    }

    @Test func voiceChatRestartsListeningAfterHerReply() {
        var c = TalkModeController(mode: .voiceChat)
        #expect(c.handle(.tap, talk: .idle, now: 0).action == .startListening && c.conversationActive)
        #expect(c.handle(.silenceDetected, talk: listening, now: 3).action == .sendTurn)
        #expect(c.handle(.replyFinished, talk: .idle, now: 8) == TalkStep(.startListening))
    }

    @Test func voiceChatBargeIn() {
        var c = TalkModeController(mode: .voiceChat)
        _ = c.handle(.tap, talk: .idle, now: 0)
        #expect(c.handle(.speechWhileSpeaking, talk: speaking, now: 5) == TalkStep(.interruptAndListen, haptic: .click))
        #expect(c.handle(.speechWhileSpeaking, talk: listening, now: 6) == .nothing)
        #expect(c.handle(.tap, talk: speaking, now: 7).action == .interruptAndListen)
        var notInChat = TalkModeController(mode: .tapToTalk)
        #expect(notInChat.handle(.speechWhileSpeaking, talk: speaking, now: 0) == .nothing)
    }

    @Test func voiceChatEndsOnStopTapOrFailure() {
        var c = TalkModeController(mode: .voiceChat)
        _ = c.handle(.tap, talk: .idle, now: 0)
        #expect(c.handle(.tap, talk: listening, now: 1).action == .stopAll && !c.conversationActive)
        #expect(c.handle(.replyFinished, talk: .idle, now: 2) == .nothing)

        _ = c.handle(.tap, talk: .idle, now: 3)
        _ = c.handle(.turnFailed, talk: .failed(.iPhoneNotReachable), now: 4)
        #expect(!c.conversationActive && c.handle(.replyFinished, talk: .idle, now: 5) == .nothing)

        _ = c.handle(.tap, talk: .idle, now: 6)
        #expect(c.handle(.stop, talk: speaking, now: 7) == TalkStep(.stopAll) && !c.conversationActive)
    }

    @Test func wakeStartsATurnThatEndsOnSilence() {
        var hold = TalkModeController(mode: .holdToTalk)
        #expect(hold.handle(.wake, talk: .idle, now: 0) == TalkStep(.startListening, haptic: .click))
        #expect(!hold.isPressed && hold.handle(.silenceDetected, talk: listening, now: 2).action == .sendTurn)
        #expect(hold.handle(.wake, talk: listening, now: 3) == .nothing)
        #expect(hold.handle(.wake, talk: thinking, now: 4) == .nothing)
        #expect(hold.handle(.wake, talk: speaking, now: 5).action == .interruptAndListen)
        var chat = TalkModeController(mode: .voiceChat)
        _ = chat.handle(.wake, talk: .idle, now: 0)
        #expect(chat.conversationActive && chat.handle(.replyFinished, talk: .idle, now: 5).action == .startListening)
    }

    @Test func modeTextsAreNeverEmpty() {
        for mode in TalkMode.allCases {
            #expect(!mode.title.isEmpty && !mode.idleHint.isEmpty && !mode.detail.isEmpty)
        }
    }
}

@Suite("Talk mode in settings")
struct TalkModeSettingsTests {
    @Test func syncsThroughTheSettingsDictionary() {
        var s = AmikaSettings()
        s.talkMode = .voiceChat
        let d = s.wcDictionary()
        #expect(d["talk_mode"] as? String == "voice_chat")
        #expect(AmikaSettings(wc: d).talkMode == .voiceChat)
        #expect(AmikaSettings(wc: ["talk_mode": "shout"]).talkMode == .holdToTalk)
        #expect(AmikaSettings(wc: [:]).talkMode == .holdToTalk)
    }

    @Test func settingsSavedBeforeTalkModeStillDecode() throws {
        var old = AmikaSettings()
        old.haptics = false
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        json["talkMode"] = nil
        let decoded = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(decoded.talkMode == .holdToTalk && decoded.haptics == false)
        json["talkMode"] = "nonsense"
        let odd = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(odd.talkMode == .holdToTalk)
    }

    @Test func roundTripsThroughJSON() throws {
        var s = AmikaSettings()
        s.talkMode = .tapToTalk
        #expect(try JSONDecoder().decode(AmikaSettings.self, from: JSONEncoder().encode(s)) == s)
    }
}

@Suite("Streaming text (#4)")
struct StreamingTextTests {
    @Test func growsWithACursorUntilFinal() {
        var t = StreamingText()
        t.append("Hello")
        t.append(", Rod")
        #expect(t.display(elapsed: 0.1, reduceMotion: false) == "Hello, Rod▍")
        #expect(t.display(elapsed: 0.6, reduceMotion: false) == "Hello, Rod")
        #expect(t.accessibilityText == "Hello, Rod")
        t.finish()
        #expect(t.isFinal && t.display(elapsed: 0.1, reduceMotion: false) == "Hello, Rod")
        t.append(" late")
        #expect(t.text == "Hello, Rod")
    }

    @Test func finalTextReplacesTheStreamAndResetClears() {
        var t = StreamingText()
        t.append("Hel")
        t.finish(fullText: "Hello there.")
        #expect(t.text == "Hello there.")
        t.reset()
        #expect(t.isEmpty && !t.isFinal && t.accessibilityText == "Amika is answering")
        t.finish(fullText: "")
        #expect(t.text == "" && t.isFinal)
    }

    @Test func reduceMotionKeepsTheCursorStill() {
        for elapsed in stride(from: 0.0, to: 3.0, by: 0.25) {
            #expect(StreamingText.cursorVisible(elapsed: elapsed, reduceMotion: true))
        }
        #expect(StreamingText.cursorVisible(elapsed: -0.3, reduceMotion: false) == false)
        #expect(StreamingText.cursorVisible(elapsed: -0.7, reduceMotion: false))
    }
}

@Suite("Talk gate, Look queuing, turn routing (spec 23.5)")
struct TalkEdgeCaseTests {
    @Test func waterLockAndLowBatteryBlockTalk() {
        #expect(TalkGate.block(conditions: DeviceConditions(waterLock: true), batteryLevel: 0.9) == .waterLock)
        #expect(TalkGate.block(conditions: DeviceConditions(), batteryLevel: 0.05) == .lowBattery)
        #expect(TalkGate.block(conditions: DeviceConditions(), batteryLevel: 0.06) == nil)
        #expect(TalkGate.block(conditions: DeviceConditions(), batteryLevel: -1) == nil)  // simulator: unknown
        #expect(TalkGate.block(conditions: DeviceConditions(), batteryLevel: nil) == nil)
        #expect(TalkBlock.waterLock.message == "Water Lock ON - Unlock to talk")
        #expect(TalkBlock.lowBattery.message == "Low battery - Amika voice OFF, text only")
    }

    @Test func lookWaitsForAnActiveTalk() {
        #expect(LookScheduling.mustWait(for: .listening(startedAt: 0)))
        #expect(LookScheduling.mustWait(for: .thinking(since: 0, slow: true)))
        #expect(LookScheduling.mustWait(for: .speaking(text: "Hi", fallback: false)))
        #expect(!LookScheduling.mustWait(for: .idle))
        #expect(!LookScheduling.mustWait(for: .failed(.didNotHear)))
        #expect(!LookScheduling.mustWait(for: .replayOffered(text: "x")))
    }

    @Test func spokenLookRequestsBecomeLooks() {
        #expect(TurnRoute.route("Amika, look") == .look(.back))
        #expect(TurnRoute.route("What do you see?") == .look(.back))
        #expect(TurnRoute.route("Look at me") == .look(.front))
        #expect(TurnRoute.route("What's the weather?") == .talk)
    }
}

@Suite("v1.5 interaction controls have M3 accessibility labels")
struct InteractionLabelTests {
    @Test func labels() {
        #expect(AccessibilityText.label(.holdToTalk) == "Talk to Amika")
        #expect(AccessibilityText.label(.holdToTalk, AccessibilityContext(talk: .listening(startedAt: 0))) == "Listening, double-tap to send")
        #expect(AccessibilityText.label(.quickIdea) == "Quick Idea")
        #expect(AccessibilityText.label(.saveIdea) == "Save Idea")
        #expect(AccessibilityText.label(.sendToPhone).hasPrefix("Send to Phone"))
    }
}

@Suite("talk_mode stays between Watch and iPhone")
struct TalkModeIsWatchOnlyTests {
    @Test func bridgeSettingsDoNotCarryTalkMode() throws {
        var settings = AmikaSettings()
        settings.talkMode = .voiceChat
        #expect(settings.wcDictionary()["talk_mode"] as? String == "voice_chat")
        let data = try JSONEncoder().encode(settings.bridgeSettings)
        #expect(!String(decoding: data, as: UTF8.self).contains("talk_mode"))
    }
}
