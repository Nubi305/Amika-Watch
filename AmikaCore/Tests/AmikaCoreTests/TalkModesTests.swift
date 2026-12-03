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
        #expect(TalkBlock.lowBattery.message == "Low battery - Talk is off to save the Watch")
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
        #expect(SpokenRequest.route("Amika, look") == .look(.back))
        #expect(SpokenRequest.route("What do you see?") == .look(.back))
        #expect(SpokenRequest.route("Look at me") == .look(.front))
        #expect(SpokenRequest.route("What's the weather?") == .talk)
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

// MARK: - review of 595ee86 (docs/reviews/v15-watch-interaction.md)

@Suite("Review fixes: hold touch, Look routing, idea lengths, Voice Chat text")
struct ReviewFixTests {
    /// Drives HoldTouch -> TalkModeController -> TalkMachine like the app does; returns (mic starts, haptics).
    /// `moves` are vertical translations, one every `step` seconds from touch-down; `ticks` are the view's timer.
    private func replay(_ moves: [Double], step: TimeInterval = 0, endWith end: Bool = true, battery: Float? = 0.8)
        -> (starts: Int, haptics: Int, listening: Bool) {
        var touch = HoldTouch()
        var controller = TalkModeController()
        var machine = TalkMachine()
        var starts = 0, haptics = 0
        func feed(_ input: TalkInput) {
            var step = controller.handle(input, talk: machine.state, now: 100)
            if step.action == .startListening,
               TalkGate.block(conditions: DeviceConditions(), batteryLevel: battery) != nil {
                _ = controller.handle(.turnFailed, talk: machine.state, now: 100)
                step = TalkStep(.none, haptic: .failure)
            }
            if step.haptic != nil { haptics += 1 }
            switch step.action {
            case .startListening:
                starts += 1
                machine.handle(.tapTalk(reachable: true, micAllowed: true), now: 100)
            case .discardTurn, .stopAll:
                machine.handle(.stop, now: 100)
            case .sendTurn:
                machine.handle(.recordingEnded(hadAudio: true), now: 100)
            default:
                break
            }
        }
        var now: TimeInterval = 0
        for dy in moves {
            if let input = touch.moved(dx: 0, dy: dy, at: now) { feed(input) }
            // The view's timer fires pressDelay after touch-down, between drag changes.
            if now < HoldTouch.pressDelay, now + step >= HoldTouch.pressDelay, let input = touch.tick(at: HoldTouch.pressDelay) {
                feed(input)
            }
            now += step
        }
        if end { for input in touch.ended(at: now) { feed(input) } }
        if case .listening = machine.state { return (starts, haptics, true) }
        return (starts, haptics, false)
    }

    @Test func b2_aScrollFromHerFaceGivesNoInput() {
        // The reviewer's scroll, one drag change every 10 ms: past the slop at 40 ms, before the 150 ms delay.
        let r = replay([0, 6, 12, 18, 30, 40, 50, 60, 70, 80], step: 0.01)
        #expect(r.starts == 0)
        #expect(r.haptics == 0)  // no click: scrolling Home is silent and still
        #expect(!r.listening)
        // The UI test's reach() drag: 50 ms still, then 30 pt (15% of a 40 mm screen) in about 30 ms.
        var touch = HoldTouch()
        #expect(touch.moved(dx: 0, dy: 0, at: 0) == nil)
        #expect(touch.moved(dx: 0, dy: -12, at: 0.065) == nil)
        #expect(touch.moved(dx: 0, dy: -25, at: 0.075) == nil)
        #expect(touch.tick(at: 0.15) == nil)  // the timer after the scroll: still nothing
        #expect(touch.ended(at: 0.08).isEmpty)
        #expect(touch.lastOutcome == .scrolled(after: 0.075))
    }

    @Test func aStillHoldPressesAfterTheDelay() {
        var touch = HoldTouch()
        #expect(touch.moved(dx: 0, dy: 0, at: 10) == nil)
        #expect(touch.moved(dx: 2, dy: 3, at: 10.05) == nil)  // a little wobble is still a hold
        #expect(touch.tick(at: 10.14) == nil)
        #expect(touch.tick(at: 10.15) == .pressDown)
        #expect(touch.tick(at: 10.3) == nil)  // one pressDown per touch
        #expect(touch.ended(at: 11) == [.release])
        let r = replay(Array(repeating: 0, count: 30), step: 0.02, endWith: false)  // held still for 0.6 s
        #expect(r.starts == 1 && r.haptics == 1 && r.listening)
        // Moving away after the press has opened the mic cancels it, as before.
        var moved = HoldTouch()
        _ = moved.moved(dx: 0, dy: 0, at: 0)
        #expect(moved.tick(at: 0.2) == .pressDown)
        #expect(moved.moved(dx: 0, dy: 40, at: 0.3) == .pressCancelled)
        #expect(moved.ended(at: 0.4).isEmpty)
    }

    @Test func aQuickTapIsUnchanged() {
        var touch = HoldTouch()
        #expect(touch.moved(dx: 0, dy: 0, at: 0) == nil)
        #expect(touch.ended(at: 0.08) == [.pressDown, .release])
        #expect(touch.lastOutcome == .tapped(after: 0.08))
        // Same as before the delay: the controller throws it away as shorter than minimumHold.
        var controller = TalkModeController()
        #expect(controller.handle(.pressDown, talk: .idle, now: 5) == TalkStep(.startListening, haptic: .click))
        #expect(controller.handle(.release, talk: .listening(startedAt: 5), now: 5) == TalkStep(.discardTurn, haptic: .click))
    }

    @Test func b1_aCancelledGestureEndsTheTouchLikeARelease() {
        var touch = HoldTouch()
        #expect(touch.moved(dx: 0, dy: 0, at: 0) == nil)
        #expect(touch.tick(at: 0.2) == .pressDown)
        #expect(touch.ended(at: 0.5) == [.release])  // from the GestureState reset on a cancel
        #expect(touch.ended(at: 0.6).isEmpty)  // onEnded after it does nothing
        #expect(touch.moved(dx: 0, dy: 0, at: 1) == nil)  // the next touch starts fresh
        #expect(touch.tick(at: 1.15) == .pressDown)
    }

    @Test func nb2_lowBatteryRefusesOncePerTouch() {
        let r = replay([0, 1, 2, 3, 4, 5], battery: 0.04)
        #expect(r.starts == 0 && r.haptics == 1)
    }

    @Test func b3_sentencesThatMentionLookingStayTalks() {
        for line in ["Can you take a look at my calendar for tomorrow?", "Look at this email from my boss, what should I say?",
                     "Should I post a selfie for her birthday?", "What do you see as the best option here?",
                     "Remind me to look around for a cheaper flight", "Don't look at me like that, I just want the weather"] {
            #expect(SpokenRequest.route(line) == .talk, "\(line)")
        }
        #expect(SpokenRequest.route("Amika, look") == .look(.back))
        #expect(SpokenRequest.route("Hey Amika, what do you see?") == .look(.back))
        #expect(SpokenRequest.route("Look at me, please") == .look(.front))
        #expect(SpokenRequest.route("Amika, take a selfie") == .look(.front))
    }

    @Test func b4_ideasAreCutInCodePointsLikeTheBridge() throws {
        let emoji = try #require(QuickIdea.make(String(repeating: "👍🏽", count: 1200), at: Date(timeIntervalSince1970: 0)))
        #expect(emoji.text.unicodeScalars.count <= QuickIdea.maxLength)
        #expect(emoji.text.unicodeScalars.count == 1000)  // 500 whole thumbs, none split
        let hindi = try #require(QuickIdea.make(String(repeating: "क्षि ", count: 300), at: Date(timeIntervalSince1970: 0)))
        #expect(hindi.text.unicodeScalars.count <= QuickIdea.maxLength)
    }

    @Test func b4_aRefusedIdeaIsDroppedOtherErrorsRetry() {
        #expect(IdeaDelivery.isPermanentRejection(BridgeError.badStatus(422)))
        #expect(IdeaDelivery.isPermanentRejection(BridgeError.badStatus(413)))
        #expect(!IdeaDelivery.isPermanentRejection(BridgeError.unauthorized))
        #expect(!IdeaDelivery.isPermanentRejection(BridgeError.badStatus(429)))
        #expect(!IdeaDelivery.isPermanentRejection(BridgeError.badStatus(503)))
        #expect(!IdeaDelivery.isPermanentRejection(BridgeError.unreachable("x")))
    }

    @Test func b5_voiceChatPromisesNoVoiceInterruption() {
        #expect(!TalkMode.voiceChat.detail.lowercased().contains("talk over"))
        #expect(TalkMode.voiceChat.detail.contains("Tap to interrupt"))
    }

    @Test func nb3_sendToPhoneFitsSendMessageForEmoji() {
        let handoff = PhoneHandoff(text: String(repeating: "😀", count: 4000), timestamp: 1)
        #expect(WCMessage.sendToPhone(handoff).fitsInSendMessage())
        #expect(handoff.text.utf16.count <= PhoneHandoff.maxLength)
    }

    @Test func nb12_aLookEndsVoiceChat() {
        var controller = TalkModeController(mode: .voiceChat)
        _ = controller.handle(.tap, talk: .idle, now: 0)
        #expect(controller.conversationActive)
        _ = controller.handle(.lookStarted, talk: .idle, now: 1)
        #expect(controller.handle(.replyFinished, talk: .idle, now: 2).action == .none)
    }
}
