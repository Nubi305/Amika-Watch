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
        for call in ["speak", "stopSpeaking", "pauseSpeaking", "continueSpeaking"] {
            let body = try AppReviewRound13WatchTests.body(of: call, in: speech)
            #expect(body.contains("Self.audio.async"), "\(call) runs on MouthSpeech.audio")
            // the synthesizer is touched only inside the queue's block
            let before = body.components(separatedBy: "Self.audio.async")[0]
            #expect(!before.contains("synthesizer."), "\(call) touches the synthesizer before the queue")
        }
        let relay = try file("AmikaPhone/Services/StreamingRelay.swift")
        let begin = try AppReviewRound13WatchTests.body(of: "begin", in: relay)
        let session = try #require(begin.range(of: "AVAudioSession.sharedInstance()"))
        let queued = try #require(begin.range(of: "MouthSpeech.audio.async {"))
        #expect(queued.lowerBound < session.lowerBound)
    }

    // Cause 5: ChatView's body read `streaming.draft`, so each of her words evaluated the whole Chat again.
    @Test func onlyTheDraftRowReadsHerWordsAsTheyCome() throws {
        let views = try file("AmikaPhone/Views/PhoneViews.swift")
        #expect(!views.replacingOccurrences(of: "streaming.draftIsEmpty", with: "").contains("streaming.draft"), "ChatView follows draftIsEmpty, never the draft")
        #expect(views.contains(".onChange(of: model.streaming.draftIsEmpty) { follow(proxy) }"))
        let relay = try file("AmikaPhone/Services/StreamingRelay.swift")
        let changed = try AppReviewRound13WatchTests.body(of: "draftChanged", in: relay)
        #expect(changed.contains("if empty != draftIsEmpty { draftIsEmpty = empty }"))
        // every change of the draft is followed by draftChanged()
        #expect(relay.components(separatedBy: "draft.reset()\n        draftChanged()").count - 1
                == relay.components(separatedBy: "draft.reset()").count - 1)
        let row = try file("AmikaPhone/Views/ChatStatusBar.swift")
        #expect(row.contains("let draft = model.streaming.draft"))
    }
}
