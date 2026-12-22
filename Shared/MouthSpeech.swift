// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Nothing here has run on a device.
// Her mouth on every path (docs/briefs/mouth-everywhere.md): the Apple glue of AmikaCore's VoiceFeed, which
// Shared/AliveAvatar.swift's VoiceMouth holds.
// - MouthSpeech: the system voice (AVSpeechSynthesizer) with her mouth on it. It is the synthesizer's delegate, moves
//   her mouth with each word it starts (willSpeakRangeOfSpeechString), and passes every callback on to its owner's own
//   delegate unchanged, so the owners (the Watch's VoicePlayer, the hourly, Companion Mode, the iPhone's streamed
//   reply, PhoneVoice, Always Listening, the job result) keep their code and gain her mouth.
// - VoiceMouth.follow: a whole clip of her voice (PCM in memory, or a file such as the hourly clip) played by an
//   AVAudioPlayer: analysed at once, read at the player's clock.
// Not in the Mac app's sources (project.yml): the Mac feeds VoiceMouth itself (MacVoice.swift).
import AVFoundation
import AmikaCore

/// The system voice with her mouth on it. Use it where an AVSpeechSynthesizer was: `speak`, `stopSpeaking`,
/// `pauseSpeaking`, `continueSpeaking`, `isSpeaking`, `isPaused`, and `delegate` for your own callbacks (they get
/// the inner synthesizer, as before).
/// @unchecked Sendable: the synthesizer calls back on its own thread; `delegate` is set once on main before speaking
/// and only read there after; everything for her mouth hops to the main actor.
/// An utterance handed to `MouthSpeech.audio` (AVSpeechUtterance is not Sendable; the caller does not touch it after).
private final class UtteranceBox: @unchecked Sendable {
    let utterance: AVSpeechUtterance
    init(_ utterance: AVSpeechUtterance) { self.utterance = utterance }
}

final class MouthSpeech: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    let synthesizer = AVSpeechSynthesizer()
    weak var delegate: AVSpeechSynthesizerDelegate?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// What was asked of her (AmikaCore SpeechLine), kept at the call: the work below runs a moment later on `audio`,
    /// so the synthesizer's own `isSpeaking` is still false right after `speak` (review-62: a Stop then was lost).
    private let line = SpeechLine { job in MouthSpeech.audio.async { job() } }

    /// Something was asked and has not ended (queued, being said, or paused).
    var isSpeaking: Bool { line.isSpeaking }
    /// She was asked to pause, or the system paused her, with something still to say.
    var isPaused: Bool { line.isPaused }

    /// The system voice's work and the audio session's changes, off the main thread, in the order they were asked
    /// (crash-hunt freeze-root cause 4: the synthesizer and the session held the iPhone's main thread; D-139 sampled
    /// 34 s on the Watch). Every MouthSpeech call goes here; its delegate callbacks still hop to main, as before.
    static let audio = DispatchQueue(label: "amika.voice.audio", qos: .userInitiated)

    /// Speaks `utterance`; when nothing else is being said her mouth starts on its plan now (the synthesizer's own
    /// didStart re-anchors it), so it moves even when that callback is late. Returns at once. Stopped before its turn
    /// on the queue: never said, and the owner's `didCancel` is called for it.
    func speak(_ utterance: AVSpeechUtterance) {
        let owner = ObjectIdentifier(self)
        let box = UtteranceBox(utterance)
        line.speak(ObjectIdentifier(utterance), start: { [self] in  // self is Sendable (above)
            let utterance = box.utterance
            let started = TurnStages.started()
            defer { TurnStages.markSlow("speech-speak", from: started) }  // proof C, on this queue
            if !synthesizer.isSpeaking {
                let text = utterance.speechString
                let rate = Double(utterance.rate)
                Task { @MainActor in
                    VoiceMouth.shared.wordsBegan(text: text, rate: rate, owner: owner)
                    MouthTrace.note("speak: \(text.utf16.count) chars, rate \(rate)")
                }
            }
            synthesizer.speak(utterance)
        }, dropped: { [self] in
            speechSynthesizer(synthesizer, didCancel: box.utterance)
        })
    }

    /// Stops: what is being said and what waits. Returns at once.
    func stopSpeaking(at boundary: AVSpeechBoundary) {
        line.stop { [self] in _ = synthesizer.stopSpeaking(at: boundary) }
    }

    /// Pauses, also a sentence that has not started yet (it waits for `continueSpeaking`). Returns at once.
    func pauseSpeaking(at boundary: AVSpeechBoundary) {
        line.pause { [self] in synthesizer.pauseSpeaking(at: boundary) }
    }

    /// Continues. A sentence the synthesizer has lost meanwhile gets the owner's `didCancel`, so the owner goes on.
    func continueSpeaking() {
        line.resume { [self] in synthesizer.continueSpeaking() || synthesizer.isSpeaking }
    }

    /// The word at `range` and whether a sentence ends right after it (. ? ! before the next word).
    static func word(in text: String, range: NSRange) -> (word: String, endsSentence: Bool) {
        let ns = text as NSString
        guard range.location != NSNotFound, NSMaxRange(range) <= ns.length else { return ("", false) }
        let word = ns.substring(with: range)
        var k = NSMaxRange(range)
        while k < ns.length {
            let c = ns.character(at: k)
            if c == 0x2E || c == 0x3F || c == 0x21 || c == 0x2026 { return (word, true) }   // . ? ! …
            if c == 0x20 || c == 0x0A { break }
            k += 1
        }
        return (word, false)
    }

    // MARK: AVSpeechSynthesizerDelegate (on the synthesizer's thread)

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        line.began(ObjectIdentifier(utterance), pause: { [self] in self.synthesizer.pauseSpeaking(at: .immediate) })
        let owner = ObjectIdentifier(self)
        let text = utterance.speechString
        let rate = Double(utterance.rate)
        Task { @MainActor in
            VoiceMouth.shared.wordsStarted(text: text, rate: rate, owner: owner)
            MouthTrace.note("words started: \(text.utf16.count) chars")
        }
        delegate?.speechSynthesizer?(synthesizer, didStart: utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange,
                           utterance: AVSpeechUtterance) {
        let found = Self.word(in: utterance.speechString, range: characterRange)
        let rate = Double(utterance.rate)
        let owner = ObjectIdentifier(self)
        let location = characterRange.location
        if !found.word.isEmpty {
            Task { @MainActor in
                VoiceMouth.shared.word(found.word, rate: rate, endsSentence: found.endsSentence, location: location, owner: owner)
                MouthTrace.note("word \(location) \(found.word)")
            }
        }
        delegate?.speechSynthesizer?(synthesizer, willSpeakRangeOfSpeechString: characterRange, utterance: utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        line.ended(ObjectIdentifier(utterance))
        let owner = ObjectIdentifier(self)
        Task { @MainActor in
            VoiceMouth.shared.ended(owner: owner)
            MouthTrace.note("words finished")
        }
        delegate?.speechSynthesizer?(synthesizer, didFinish: utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        line.ended(ObjectIdentifier(utterance))
        let owner = ObjectIdentifier(self)
        Task { @MainActor in
            VoiceMouth.shared.stop(owner: owner)
            MouthTrace.note("words cancelled")
        }
        delegate?.speechSynthesizer?(synthesizer, didCancel: utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didPause utterance: AVSpeechUtterance) {
        line.paused(again: { [self] in self.synthesizer.continueSpeaking() })
        let owner = ObjectIdentifier(self)
        Task { @MainActor in
            VoiceMouth.shared.wordsPaused(owner: owner)
            MouthTrace.note("words paused")
        }
        delegate?.speechSynthesizer?(synthesizer, didPause: utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didContinue utterance: AVSpeechUtterance) {
        line.continued()
        let owner = ObjectIdentifier(self)
        Task { @MainActor in VoiceMouth.shared.wordsContinued(owner: owner) }
        delegate?.speechSynthesizer?(synthesizer, didContinue: utterance)
    }
}

extension VoiceMouth {
    /// A whole clip of her voice (24 kHz PCM16) about to play on `player`: analysed now, read at the player's clock.
    /// Call `ended(owner:)` with the player when it finishes, `stop()` when it is stopped.
    /// `nod: false` for a later sentence of the same answer (she nodded as it began).
    func follow(pcm: Data, player: AVAudioPlayer, nod: Bool = true) {
        begin(nod: nod, owner: ObjectIdentifier(player))
        outputLatency = AVAudioSession.sharedInstance().outputLatency
        append(pcm)
        finish()
        read(player)
    }

    /// A clip file (the hourly clip: any rate, any channels) about to play on `player`. A file that cannot be read
    /// leaves her mouth flapping gently while she talks (the face's fallback), never still.
    func follow(file url: URL, player: AVAudioPlayer) {
        begin(owner: ObjectIdentifier(player))
        outputLatency = AVAudioSession.sharedInstance().outputLatency
        if let file = try? AVAudioFile(forReading: url),
           let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
           (try? file.read(into: buffer)) != nil, let channel = buffer.floatChannelData?[0] {
            let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            append(samples: VoiceFeed.resample(samples, from: file.processingFormat.sampleRate))
        }
        finish()
        read(player)
    }

    /// Her mouth reads `player`'s clock while it keeps time with the wall clock, else the wall clock (AmikaCore
    /// ClipClock: on the CI simulators the clip's clock stalled and her mouth sat shut, art-proof run 47296636810).
    private func read(_ player: AVAudioPlayer) {
        let clock = ClipClockBox(ClipClock(duration: player.duration))
        MouthTrace.note("clip follow: \(String(format: "%.2f", player.duration)) s")
        position = { [weak player] in
            guard let player else { return nil }
            let now = Date().timeIntervalSinceReferenceDate
            let at = clock.value.position(isPlaying: player.isPlaying, currentTime: player.currentTime, now: now)
            MouthTrace.clip(isPlaying: player.isPlaying, currentTime: player.currentTime, position: at, now: now)
            return at
        }
    }
}

/// The ClipClock a `position` closure owns (the closure runs on the main actor only).
private final class ClipClockBox {
    var value: ClipClock
    init(_ value: ClipClock) { self.value = value }
}
