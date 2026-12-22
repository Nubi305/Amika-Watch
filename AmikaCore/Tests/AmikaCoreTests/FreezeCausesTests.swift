import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt, the lead's freeze-root ranking: what held the iPhone's main thread while she answered, pinned off it.
/// The app's files are read here (Linux); the macOS CI compiles them, and the release probe measures the main thread.
@Suite("Her turn keeps the main thread free")
struct FreezeCausesTests {
    private func file(_ path: String) throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent(path), encoding: .utf8)
    }

    // Cause 4: the system voice and the audio session ran on main (D-139: 34 s on the Watch).
    @Test func theSystemVoiceAndTheSessionRunOnOneQueueOffMain() throws {
        let speech = try file("Shared/MouthSpeech.swift")
        #expect(speech.contains("static let audio = DispatchQueue(label: \"amika.voice.audio\""))
        #expect(speech.contains("private let line = SpeechLine { job in MouthSpeech.audio.async { job() } }"))
        for (call, asked) in [("speak", "line.speak("), ("stopSpeaking", "line.stop {"), ("pauseSpeaking", "line.pause {"),
                              ("continueSpeaking", "line.resume {")] {
            let body = try AppReviewRound13WatchTests.body(of: call, in: speech)
            #expect(body.contains(asked), "\(call) goes through what was asked, on MouthSpeech.audio")
            // the synthesizer is touched only inside the queue's block
            let before = body.components(separatedBy: asked)[0]
            #expect(!before.contains("synthesizer."), "\(call) touches the synthesizer before the queue")
        }
        // review-62 MUST 1: callers go by what was asked, never by a synthesizer the queue has not told yet.
        #expect(speech.contains("var isSpeaking: Bool { line.isSpeaking }"))
        #expect(speech.contains("var isPaused: Bool { line.isPaused }"))
        for (callback, told) in [("didStart", "line.began("), ("didFinish", "line.ended("), ("didCancel", "line.ended("),
                                 ("didPause", "line.paused("), ("didContinue", "line.continued()")] {
            let body = try #require(speech.components(separatedBy: "\(callback) utterance: AVSpeechUtterance) {").dropFirst().first)
            #expect(body.components(separatedBy: "delegate?.")[0].contains(told), "\(callback) tells the line first")
        }
        let relay = try file("AmikaPhone/Services/StreamingRelay.swift")
        let begin = try AppReviewRound13WatchTests.body(of: "begin", in: relay)
        let session = try #require(begin.range(of: "AVAudioSession.sharedInstance()"))
        let queued = try #require(begin.range(of: "MouthSpeech.audio.async {"))
        #expect(queued.lowerBound < session.lowerBound)
    }

    // A stopped sentence's callback lands after the next sentence began: only the sentence being read ends.
    @Test func onlyTheSentenceBeingReadEndsInAStreamedReply() throws {
        let relay = try file("AmikaPhone/Services/StreamingRelay.swift")
        let ended = try AppReviewRound13WatchTests.body(of: "readEnded", in: relay)
        #expect(ended.contains("guard let number, reading, reads.ends(number) else { return }"))
        let voice = relay.components(separatedBy: "/// One streamed turn at a time")[0]
        #expect(voice.components(separatedBy: "Task { @MainActor in self.readEnded(number) }").count == 3)
        #expect(voice.contains("self.numbers.set(number, for: utterance)\n                    self.speech.speak(utterance)"))
    }

    // Cause 5: ChatView's body read `streaming.draft`, so each of her words evaluated the whole Chat again.
    @Test func onlyTheDraftRowReadsHerWordsAsTheyCome() throws {
        let views = try file("AmikaPhone/Views/PhoneViews.swift")
        #expect(!views.replacingOccurrences(of: "streaming.draftIsEmpty", with: "").contains("streaming.draft"), "ChatView follows draftIsEmpty, never the draft")
        #expect(views.contains(".onChange(of: model.streaming.draftIsEmpty) { follow(proxy) }"))
        let relay = try file("AmikaPhone/Services/StreamingRelay.swift")
        let changed = try AppReviewRound13WatchTests.body(of: "draftChanged", in: relay)
        #expect(changed.contains("if empty != draftIsEmpty { draftIsEmpty = empty }"))
        // every change of the draft is followed by draftChanged(): in drawDraft (care-after: words taken back) at its end
        let draw = try AppReviewRound13WatchTests.body(of: "drawDraft", in: relay)
        #expect(draw.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("draftChanged()") || draw.contains("}\n        draftChanged()"))
        let rest = relay.replacingOccurrences(of: "if !text.hasPrefix(draft.text) { draft.reset() }", with: "")
        #expect(rest.components(separatedBy: "draft.reset()\n        draftChanged()").count == rest.components(separatedBy: "draft.reset()").count)
        #expect(relay.components(separatedBy: "draft.append(").count == 2 && draw.contains("draft.append("), "one place adds her words")
        let row = try file("AmikaPhone/Views/ChatStatusBar.swift")
        #expect(row.contains("let draft = model.streaming.draft"))
    }
}
