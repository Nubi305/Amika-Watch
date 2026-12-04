// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// The en-US system voice, looked up once and never on the main thread (watch-ui-green). In Shared/: the Watch and the
// iPhone both read text aloud with it (the iPhone's streamed reply and its always-listening answers made the same call
// on main: StreamingRelay.swift, PhoneAlwaysListening.swift).
// Lead run 47172303568, macOS `sample` of the Watch app during a 34 s WATCH-STALL: main was in VoicePlayer.speak ->
// AVSpeechSynthesisVoice(language:) -> TextToSpeech -> AXCoreUtilities -> dispatch_semaphore_wait, from
// WatchViewModel.handle reading her text-only reply aloud. While main waited, the Talk screen and the UI tests'
// accessibility queries waited too (StreamingUITests: "main thread busy for 30.0s", and the earlier stalls that
// looked like the first line wrap: they began when the reply's last part, which starts her speaking, arrived).
// The lookup itself is AmikaCore's OnceLookup (tested on Linux): made once on its own queue, never waited for.
import AVFoundation
import AmikaCore

/// AVSpeechSynthesisVoice is not marked Sendable; the box carries the looked-up voice off its queue. It is only read.
struct SpeechVoice: @unchecked Sendable {
    let voice: AVSpeechSynthesisVoice?
}

enum SystemVoice {
    static let english = OnceLookup<SpeechVoice>(label: "amika.systemVoice") {
        SpeechVoice(voice: AVSpeechSynthesisVoice(language: "en-US"))
    }

    /// At launch (both apps): the lookup starts off main, so the voice is usually known before she first speaks.
    static func warmUp() { english.warmUp() }

    /// The voice if it is known, else nil (the utterance then takes the system's default voice). For the lines that
    /// must start now (the hour, the welcome): they never wait for the lookup, and never make it on main.
    /// Whether AVSpeechSynthesizer.speak with a nil voice does the same lookup inside the synthesizer (and where): not
    /// documented by Apple and not measured.
    static var englishIfReady: AVSpeechSynthesisVoice? { english.ready?.voice }

    /// How long a sentence waits for the lookup before it is read in the system's default voice: the lookup once took
    /// 34 s on a CI simulator, and art-proof run 47296636810's iPhone system-voice test never saw her speak in 45 s.
    static let lookupWait: TimeInterval = 2

    /// Calls `then` on main, once, with the voice: at once when it is known, else once the lookup is done (off main),
    /// or with nil (the system's default voice) if the lookup is not done within `wait` seconds.
    @MainActor
    static func withEnglish(within wait: TimeInterval = lookupWait,
                            _ then: @escaping @MainActor @Sendable (AVSpeechSynthesisVoice?) -> Void) {
        if let ready = english.ready {
            then(ready.voice)
            return
        }
        let once = Once()
        english.get { box in Task { @MainActor in once.run { then(box.voice) } } }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            once.run { then(nil) }
        }
    }

    /// The first of the lookup and the wait wins; the other does nothing.
    @MainActor
    private final class Once {
        private var done = false
        func run(_ body: () -> Void) {
            guard !done else { return }
            done = true
            body()
        }
    }
}
