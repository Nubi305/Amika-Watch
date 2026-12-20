import Foundation
import Testing
@testable import AmikaCore

// voice-turns step 4: an empty transcript means listen again, quietly (EmptyWords). The words came back empty from
// the iPhone's or the Bridge's speech-to-text: in an open Voice Chat the Watch shows no line, plays nothing, sends
// nothing more and opens the mic again; the empty listens in a row still end the talk.
@Suite("Empty words listen again, quietly")
struct EmptyWordsTests {
    static func reply(error: String, final: Bool = true, text: String = LiteText.didNotHear) -> TalkReplyChunk {
        TalkReplyChunk(id: "t1", sessionId: "s1", textChunk: text, textIsFinal: final, audioChunk: nil, audioChunkIndex: 0,
                       audioTotalChunks: 0, audioIsFinal: true, avatarState: "idle", fallback: true, error: error,
                       timestamp: 1_700_000_000)
    }

    @Test("The phone's and the Bridge's error name is the one the Watch reads")
    func theNameMatches() throws {
        #expect(EmptyWords.error == "stt_empty")
        let phone = try WatchRealSourceTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(phone.contains("TalkResponse(text: LiteText.didNotHear, avatarState: \"idle\", fallback: true, error: \"stt_empty\")"))
        let bridge = try WatchRealSourceTests.source("amika-watch-bridge/bridge/app.py")
        #expect(bridge.contains("error=\"stt_empty\""))
        let streaming = try WatchRealSourceTests.source("amika-watch-bridge/bridge/streaming.py")
        #expect(streaming.contains("\"error\": \"stt_empty\""))
    }

    @Test("Voice Chat open: empty words listen again; nothing else does")
    func onlyEmptyWordsInAnOpenVoiceChat() {
        let empty = Self.reply(error: "stt_empty")
        #expect(EmptyWords.listensAgain(after: empty, mode: .voiceChat, conversationActive: true))
        // Tap and hold keep the line: nobody listens for a next turn there.
        #expect(!EmptyWords.listensAgain(after: empty, mode: .tapToTalk, conversationActive: true))
        #expect(!EmptyWords.listensAgain(after: empty, mode: .holdToTalk, conversationActive: false))
        // A Voice Chat already ended (a tap, a failure): the line shows; the mic stays off.
        #expect(!EmptyWords.listensAgain(after: empty, mode: .voiceChat, conversationActive: false))
        // Other errors keep their line; an answer is an answer; a part before the end decides nothing.
        for error in ["", "bridge", "speech_off", "interrupted", "tts_failed", "openamika_down"] {
            #expect(!EmptyWords.listensAgain(after: Self.reply(error: error), mode: .voiceChat, conversationActive: true))
        }
        #expect(!EmptyWords.listensAgain(after: Self.reply(error: "stt_empty", final: false), mode: .voiceChat,
                                         conversationActive: true))
    }

    @Test("The Watch's controller: the first empty words reopen the mic with no haptic, the second end the talk")
    func theControllerCountsThem() {
        var c = TalkFlowEmptyListenTests.started()
        #expect(EmptyWords.listensAgain(after: Self.reply(error: "stt_empty"), mode: c.mode,
                                        conversationActive: c.conversationActive))
        // WatchViewModel cancels the reply (Talk idle), then hands heardNothing over.
        let first = c.handle(.heardNothing, talk: .idle, now: 12)
        #expect(first == TalkStep(.startListening) && first.haptic == nil)
        #expect(c.emptyListens == 1 && c.conversationActive)
        // Speech heard in between resets the count.
        #expect(c.handle(.silenceDetected, talk: .listening(startedAt: 13), now: 16).action == .sendTurn)
        #expect(c.emptyListens == 0)
        #expect(c.handle(.heardNothing, talk: .idle, now: 20) == TalkStep(.startListening))
        #expect(c.handle(.heardNothing, talk: .idle, now: 30) == .nothing)
        #expect(!c.conversationActive)
        // Ended: the next empty words keep their line.
        #expect(!EmptyWords.listensAgain(after: Self.reply(error: "stt_empty"), mode: c.mode,
                                         conversationActive: c.conversationActive))
    }

    @Test("The iPhone books no turn for a Watch turn that heard nothing; its own turns keep the line")
    func thePhoneStaysQuietForTheWatch() {
        let empty = TalkResponse(text: LiteText.didNotHear, avatarState: "idle", fallback: true, error: "stt_empty")
        #expect(EmptyWords.quietOnPhone(empty, repliesToWatch: true))
        #expect(!EmptyWords.quietOnPhone(empty, repliesToWatch: false))
        let other = TalkResponse(text: "Amika is sleeping", avatarState: "sad", fallback: true, error: "bridge")
        #expect(!EmptyWords.quietOnPhone(other, repliesToWatch: true))
    }

    /// Crisis audit hole 9: a reply flagged for the crisis card is never an empty turn, whatever its error says. Its
    /// line and card are shown on both devices, and the Watch does not reopen the mic over it.
    @Test("The Watch never listens again over a reply that carries the crisis card")
    func theWatchKeepsAFlaggedLine() {
        for category in CrisisCategory.allCases {
            var flagged = Self.reply(error: "stt_empty")
            flagged.care = CareNotice(categories: [category])
            #expect(flagged.care?.showsCard == true)
            #expect(!EmptyWords.listensAgain(after: flagged, mode: .voiceChat, conversationActive: true))
        }
        // A care that is not the card (a medical note alone) does not hold the line.
        var medical = Self.reply(error: "stt_empty")
        medical.care = CareNotice(categories: [], kind: "medical", notes: ["medical"])
        #expect(medical.care?.showsCard == false)
        #expect(EmptyWords.listensAgain(after: medical, mode: .voiceChat, conversationActive: true))
    }

    @Test("The iPhone keeps the Chat line and card of a flagged reply to the Watch")
    func thePhoneKeepsAFlaggedLine() {
        for category in CrisisCategory.allCases {
            var flagged = TalkResponse(text: LiteText.didNotHear, avatarState: "idle", fallback: true, error: "stt_empty")
            flagged.care = CareNotice(categories: [category])
            #expect(!EmptyWords.quietOnPhone(flagged, repliesToWatch: true))
        }
        var medical = TalkResponse(text: LiteText.didNotHear, avatarState: "idle", fallback: true, error: "stt_empty")
        medical.care = CareNotice(categories: [], kind: "medical", notes: ["medical"])
        #expect(EmptyWords.quietOnPhone(medical, repliesToWatch: true))
    }

    /// The wiring: once per turn, before any text is taken, the Watch cancels the reply, confirms it, then tells
    /// Voice Chat; the iPhone skips the Chat line and its own voice for it.
    @Test("WatchViewModel and PhoneModel are wired to it")
    func theAppsAreWired() throws {
        let watch = try WatchRealSourceTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let guardLine = "guard !step.otherTurn, !step.duplicate else { return }"
        let wiring = "if let r, !replyTextFinal, receiver.care?.showsCard != true,\n           EmptyWords.listensAgain(after: r, mode: settings.talkMode, conversationActive: talkModes.conversationActive) {\n            replyTextFinal = true\n            player.stop()"
        let g = try #require(watch.range(of: guardLine))
        let w = try #require(watch.range(of: wiring))
        #expect(g.upperBound < w.lowerBound)
        #expect(watch[w.lowerBound...].contains("event(.replyCancelled)\n            sendReplyLink(step)"))
        let block = watch[w.lowerBound...].prefix(900)
        #expect(block.contains("talkInput(.heardNothing)"))
        #expect(!block.contains("replyText +=") && !block.contains("transcript.append"))
        let text = try #require(watch.range(of: "if let replaced = step.textReplaced"))
        #expect(w.upperBound < text.lowerBound)
        let phone = try WatchRealSourceTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(phone.contains("let heardNothing = EmptyWords.quietOnPhone(reply, repliesToWatch: origin.repliesToWatch)\n        if !heardNothing {\n            chat.append("))
        #expect(phone.contains("let phoneSpeaks = !heardNothing && !watchDoor.finished.contains(id)"))
    }
}
