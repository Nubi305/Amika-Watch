// v1.5 streaming on the iPhone (docs/V15_DESIGN.md 1 and 1a): reads the Bridge's stream, hands the Watch its
// talk_reply messages as they are made (AmikaCore StreamRelay), keeps what Chat shows while she works (status bar,
// her words so far, queued typed messages), plays her voice sentence by sentence when she answers on the iPhone,
// and records the iPhone's own Talk turn. The rules live in AmikaCore (StreamRelay.swift), tested on Linux.
// NOT COMPILED on Linux; judged by the macOS CI. Nothing here has run on a device.
import AVFoundation
import Foundation
import Observation
import UIKit
import AmikaCore

/// Her voice on the iPhone for a streamed turn: each sentence plays when the one before it has finished.
@MainActor
final class PhoneStreamVoice: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    /// One sentence: her voice from the Bridge, or (when her voice failed for it) its text for the system voice.
    private enum Sentence {
        case voice(Data, words: Int, text: String, feeling: Feeling?)
        case words(String, feeling: Feeling?)
    }

    /// Words of this turn's sentences that began to play: what reached him when a Stop comes (review round 2, D-2).
    private(set) var startedWords = 0

    private var waiting: [Sentence] = []
    private var player: AVAudioPlayer?
    /// The system voice with her mouth on it (Shared/MouthSpeech.swift).
    private let speech = MouthSpeech()
    private var reading = false
    /// The turn's first sentence has started: she nodded as her answer began; later sentences do not nod again (the
    /// face's own settling nod marks each sentence end).
    private var noddedThisTurn = false
    /// The sentence the system voice reads now, by number; bumped by each sentence and by stop(). A voice lookup that
    /// ends after a stop reads nothing (SystemVoice), and a late callback of an earlier sentence ends nothing.
    private var reads = PlaybackGeneration()
    /// The number of each utterance, read in its callback (any thread) while the utterance is alive.
    private nonisolated let numbers = PlaybackNumbers()
    /// Settings: how fast the system voice reads a sentence that came without her voice.
    var speed = VoiceSpeed.normal
    /// Crash-hunt (VoiceBound): each sentence's bound. A sentence that never calls back stops her voice for the turn,
    /// so her turn ends (`untilIdle` returns) with her words on screen, never a Stop that stays up.
    /// Made in init (a default may not both make a main-actor object and await on the main actor inside: Compile 50884777287, lint_isolation.py).
    private let watch: VoiceWatch
    /// The sentence the system voice is reading, for its bound after a pause.
    private var readingText = ""

    override init() {
        watch = VoiceWatch { seconds, fire in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
                fire()
            }
        }
        super.init()
        speech.delegate = self
    }

    private var paused = false
    /// Counts pauses, so an earlier pause's limit does not end a later one.
    private var pauses = 0
    private var finishedSeconds: TimeInterval = 0
    private var idleWaiters: [CheckedContinuation<Void, Never>] = []

    var isSpeaking: Bool { player != nil || reading || !waiting.isEmpty }
    var isPaused: Bool { paused }

    /// How much of this turn's voice has played, for Stop (the Bridge works out her last words from it).
    var playedMs: Int {
        Int(((player?.currentTime ?? 0) + finishedSeconds) * 1000)
    }

    /// A new turn (fable-review-app round 5): no word of the turn before counts, whether this iPhone speaks it or not.
    func newTurn() { startedWords = 0 }

    func begin() {
        let started = TurnStages.started()
        defer { TurnStages.markSlow("voice-begin", from: started) }
        stop()
        finishedSeconds = 0
        startedWords = 0
        noddedThisTurn = false
        // Always Listening's session is left as it is (its mic keeps running), as PhoneTalkVoice does.
        if PhoneListening.shared.isListening { return }
        // Off main, before any sentence the system voice reads (MouthSpeech.audio runs in order): crash-hunt cause 4.
        MouthSpeech.audio.async {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers])
            try? session.setActive(true)
        }
    }

    /// A sentence that came without her voice (spec 4.6, never silent): the system voice reads it in its turn.
    func enqueue(text: String, feeling: Feeling? = nil) {
        guard !text.isEmpty else { return }
        waiting.append(.words(text, feeling: feeling))
        AliveVoice.shared.waits(text, rate: speed.speechRate, owner: self)
        PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + AlwaysListeningPolicy().ownVoiceMax, source: .reply)
        playNext()
    }

    /// `words`: the sentence's words, counted as BrainHeard counts them, for what he heard. `text`: for her body.
    /// `feeling`: her face's as this sentence is heard (AliveCue.feel).
    func enqueue(_ pcm: Data, words: Int, text: String, feeling: Feeling? = nil) {
        waiting.append(.voice(pcm, words: words, text: text, feeling: feeling))
        AliveVoice.shared.waits(text, pcm: pcm, owner: self)
        // Her voice from this speaker must not wake her through the iPhone's own wake mic (as PhoneTalkVoice does).
        PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + AlwaysListeningPolicy().ownVoiceMax, source: .reply)
        playNext()
    }

    func pause() {
        guard isSpeaking else { return }
        MouthTrace.note("stream pause")
        AliveVoice.shared.paused(owner: self)
        paused = true
        watch.ended()  // a paused sentence is not stuck; resume arms it again
        player?.pause()
        if reading { speech.pauseSpeaking(at: .immediate) }
        // review-62: a paused voice (a call, Siri) waits for their Resume, but its turn does not: after pausedVoice the
        // turn ends, so Chat is free; Resume still plays the rest, and the next spoken turn drops it (begin).
        pauses += 1
        let pause = pauses
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(AwaitBound.pausedVoice))
            guard let self, self.paused, self.pauses == pause else { return }
            TurnStages.mark("voice-paused-out")
            self.resumeWaiters()
        }
    }

    func resume() {
        guard paused else { return }
        paused = false
        AliveVoice.shared.resumed(owner: self)
        if reading {
            watch.start(VoiceBound.read(readingText, rate: speed.speechRate)) { [weak self] in self?.stuck("system voice") }
            speech.continueSpeaking()  // a sentence the system voice lost calls didCancel (MouthSpeech)
        } else if let player {
            watch.start(VoiceBound.played(player.duration - player.currentTime)) { [weak self] in self?.stuck("her voice") }
            if !player.play() { sentenceEnded() }
        } else {
            playNext()
        }
    }

    func stop() {
        MouthTrace.note("stream stop")
        watch.ended()
        _ = reads.begin()
        numbers.reset()
        waiting.removeAll()
        AliveVoice.shared.stopped(owner: self)
        if let player { VoiceMouth.shared.stop(owner: ObjectIdentifier(player)) }
        player?.stop()
        player = nil
        if reading {
            reading = false
            speech.stopSpeaking(at: .immediate)
        }
        paused = false
        AliveCue.feel(nil)
        releaseWaiters()
    }

    /// Returns when she has said everything queued (or was stopped).
    func untilIdle() async {
        guard isSpeaking else { return }
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in idleWaiters.append(c) }
    }

    private func playNext() {
        guard player == nil, !reading, !paused else { return }
        while !waiting.isEmpty {
            switch waiting.removeFirst() {
            case .voice(let pcm, let words, let text, let feeling):
                guard let next = try? AVAudioPlayer(data: WAV.wrap(pcm: pcm)) else { continue }
                next.delegate = self
                // Her mouth follows each sentence (it was a flap on a timer here; mouth-everywhere).
                VoiceMouth.shared.follow(pcm: pcm, player: next, nod: !noddedThisTurn)
                noddedThisTurn = true
                let played = next.play()
                MouthTrace.note("stream sentence: \(pcm.count) bytes, play() \(played), \(waiting.count) waiting")
                if played {
                    AliveVoice.shared.starts(text, pcm: pcm, owner: self)
                    player = next
                    watch.start(VoiceBound.played(next.duration)) { [weak self] in self?.stuck("her voice") }
                    startedWords += words
                    AliveCue.feel(feeling, for: next.duration)
                    return
                }
                VoiceMouth.shared.stop(owner: ObjectIdentifier(next))
            case .words(let text, let feeling):
                // The voice is looked up off main (SystemVoice; on the Watch the lookup held main for 34 s).
                // `reading` holds the queue meanwhile; stop() during the lookup cancels the sentence.
                reading = true
                readingText = text
                TurnStages.mark("voice-system")
                watch.start(VoiceBound.read(text, rate: speed.speechRate)) { [weak self] in self?.stuck("system voice") }
                startedWords += BrainHeard.words(text)
                let number = reads.begin()
                SystemVoice.withEnglish { [weak self] voice in
                    guard let self, self.reads.current == number, self.reading else { return }
                    let utterance = AVSpeechUtterance(string: text)
                    utterance.voice = voice
                    utterance.rate = self.speed.speechRate
                    self.numbers.set(number, for: utterance)
                    self.speech.speak(utterance)
                    // About how long the system voice takes: 14 letters a second at its default rate.
                    AliveCue.feel(feeling, for: Double(text.count) / 14 * 0.5 / Double(max(0.1, utterance.rate)))
                    Live3DSpeech.shared.systemVoiceStarted(text: text, rate: utterance.rate)
                    AliveVoice.shared.starts(text, rate: utterance.rate, owner: self)
                    if self.paused { self.speech.pauseSpeaking(at: .immediate) }  // paused while it was looked up
                }
                return
            }
        }
        releaseWaiters()
    }

    /// A sentence past its bound (VoiceBound): her voice stops for this turn, so the turn can end; her words stay.
    private func stuck(_ what: String) {
        MouthTrace.note("stream sentence stuck (\(what)): her voice stops for this turn")
        TurnStages.mark("voice-stuck", "what=\(what)")
        stop()
    }

    private func sentenceEnded() {
        watch.ended()
        MouthTrace.note("stream sentence ended: \(waiting.count) waiting, reading \(reading)")
        if let player { VoiceMouth.shared.ended(owner: ObjectIdentifier(player)) }
        finishedSeconds += player?.duration ?? 0
        player = nil
        reading = false
        playNext()
    }

    private func releaseWaiters() {
        Live3DSpeech.shared.stopped()
        AliveVoice.shared.ended(owner: self)
        PhoneListening.shared.ownVoice(until: nil, source: .reply)  // nothing left to say (or stopped)
        resumeWaiters()
    }

    private func resumeWaiters() {
        let waiters = idleWaiters
        idleWaiters = []
        for waiter in waiters { waiter.resume() }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            MouthTrace.note("stream player finished, successfully \(flag)")
            self.sentenceEnded()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let number = numbers.number(for: utterance)
        Task { @MainActor in self.readEnded(number) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let number = numbers.number(for: utterance)
        Task { @MainActor in self.readEnded(number) }
    }

    /// Sentence `number` is over. Only the one being read now ends: a stopped one's callback comes after the next has
    /// begun, and must not cut it short.
    private func readEnded(_ number: Int?) {
        guard let number, reading, reads.ends(number) else { return }
        sentenceEnded()
    }
}

/// One streamed turn at a time, and what Chat shows about it.
@MainActor
@Observable
final class StreamingRelay {
    /// What she is doing and how many typed messages wait (ChatStatusBar).
    private(set) var status = ChatStatus()

    /// Sets `draftIsEmpty` when it flips; never writes the same value (that would wake its readers).
    private func draftChanged() {
        let empty = draft.text.isEmpty
        if empty != draftIsEmpty { draftIsEmpty = empty }
    }

    /// Crash-hunt: "still thinking" while she is thinking and none of her words have shown (StillThinking).
    func stillThinking(_ on: Bool) {
        status.stillThinking = on && status.phase == .thinking && draft.text.isEmpty
    }
    /// A turn's steps before her words (the crisis screen, her hands): Chat shows her thinking, with Stop, from the
    /// start. Never while a stream runs: `run` says its own.
    func working(_ on: Bool) {
        guard current == nil else { return }
        status.phase = on ? .thinking : .idle
    }
    /// A turn is at those steps now (Stop then ends it: PhoneModel.stopBeforeHerWords).
    var isWorking: Bool { current == nil && status.phase == .thinking }

    /// Her words so far in the running turn; Chat draws them with a cursor until the turn ends.
    private(set) var draft = StreamingText()
    /// Whether `draft` is empty, changed only when that flips (crash-hunt freeze-root cause 5): Chat's scroll-follow
    /// reads this, not `draft`, so the whole Chat is not evaluated again for each of her words; only
    /// StreamingDraftRow reads `draft`.
    private(set) var draftIsEmpty = true
    private(set) var queue = ChatQueue()
    private(set) var interruption = TalkInterruption()
    /// The iPhone's Talk button is recording.
    private(set) var recording = false
    /// "Mic not allowed - type instead" and the like, under the composer.
    private(set) var note: String?
    /// The composer's text field.
    var input = ""

    @ObservationIgnored private let voice = PhoneStreamVoice()
    @ObservationIgnored private let capture = PhoneWakeCapture()
    @ObservationIgnored private var current: (id: String, sessionId: String)?
    @ObservationIgnored private var stopped = false
    /// The running (or last) turn's relay, kept for the Watch's `chunk_missing`.
    @ObservationIgnored private var relayed: StreamRelay?
    /// After Stop the Bridge ends the stream itself; if it has not by then, the turn is closed here.
    @ObservationIgnored private var stopDeadline = Date.distantFuture
    /// The turn a Stop came for while this iPhone spoke it, and the words of hers that had begun to play by then
    /// (review round 2, D-2: her turn keeps what he heard). Nil when the Watch spoke it: its position is not known here.
    @ObservationIgnored private var heardAtStop: (id: String, words: Int)?
    /// The running turn is spoken on this iPhone (`run`'s speakHere): only then does a Stop record what played here.
    @ObservationIgnored private var speakingHere = false
    static let stopGrace: TimeInterval = 2
    /// The running turn is written on this iPhone: no Bridge will close it, so a Stop closes it at once.
    @ObservationIgnored private var madeHere = false
    /// Ends the running turn's event stream from outside (the Stop grace ran out; keep-alive lines are not events).
    @ObservationIgnored private var endStream: (() -> Void)?
    /// Message E (care-after): what a flag does to the running turn, set by `run` while it runs.
    @ObservationIgnored private var onFlag: (() -> Void)?
    /// The flag that landed on the running turn from outside its stream (the phone's screen, a late verdict).
    @ObservationIgnored private var landed: CareNotice?
    @ObservationIgnored private var turnSerial = 0
    /// The turn Delete All ended (stopForDeleteAll): nothing more of it goes out or is kept.
    @ObservationIgnored private var wipedSerial = -1
    /// The last turn the Watch plays, kept after its stream ended: the Watch may still be playing her voice, and its
    /// Stop must still reach the Bridge (POST /talk/stop cuts her line in the history to what he heard).
    @ObservationIgnored private var watchTurn: (id: String, sessionId: String, playsUntil: Date)?
    /// Added to the length of her voice: the Watch starts playing a little after the first chunk went out.
    static let watchPlaybackSlack: TimeInterval = 10
    /// Counts recordings, so an earlier one's limit does not end a later one.
    @ObservationIgnored private var recordings = 0
    @ObservationIgnored private var recordingDone: CheckedContinuation<Data?, Never>?
    @ObservationIgnored private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil,
                                                          queue: nil) { @Sendable [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began else { return }
            Task { @MainActor in self?.audioInterrupted() }
        }
        #if DEBUG
        uiTestMouth()
        #endif
    }

    #if DEBUG
    /// UI tests (mouth-everywhere), after `<seconds>`: `-AmikaUITestMouthStreamedReply` plays a made-up streamed reply
    /// (MadeUpSpeech sentences, never her voice, D-009) through PhoneStreamVoice, the off-wrist path;
    /// `-AmikaUITestMouthStreamedWords` has it read a made-up line with the system voice (a sentence without audio).
    private func uiTestMouth() {
        let args = ProcessInfo.processInfo.arguments
        func delay(_ name: String) -> TimeInterval? {
            guard let i = args.firstIndex(of: name) else { return nil }
            return i + 1 < args.count ? TimeInterval(args[i + 1]) ?? 4 : 4
        }
        if args.contains("-AmikaUITestMouthTrace") {
            // Whatever could cut her audio short shows in the trace (art-proof run 47317195892: the iPhone's made-up
            // reply and line went quiet well before their end).
            let center = NotificationCenter.default
            let names: [(Notification.Name, String)] = [
                (AVAudioSession.interruptionNotification, "audio session interruption"),
                (AVAudioSession.routeChangeNotification, "audio route change"),
                (AVAudioSession.mediaServicesWereResetNotification, "media services reset"),
                (UIApplication.willResignActiveNotification, "app will resign active"),
                (UIApplication.didEnterBackgroundNotification, "app entered background"),
                (UIApplication.didBecomeActiveNotification, "app became active"),
            ]
            for (name, label) in names {
                center.addObserver(forName: name, object: nil, queue: .main) { @Sendable note in
                    let info = (note.userInfo ?? [:]).map { "\($0.key)=\($0.value)" }.sorted().joined(separator: " ")
                    MainActor.assumeIsolated { MouthTrace.note("\(label) \(info)") }
                }
            }
        }
        if let seconds = delay("-AmikaUITestMouthStreamedReply") {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard let self else { return }
                self.voice.begin()
                for _ in 0..<MadeUpSpeech.uiTestPhoneSentences { self.voice.enqueue(MadeUpSpeech.uiTestClip(syllables: 10), words: 10, text: "") }
                AmikaLog.app.notice("MOUTH-PROOF phone streamed reply queued, speaking: \(self.voice.isSpeaking, privacy: .public)")
                MouthTrace.note("made-up streamed reply queued: \(MadeUpSpeech.uiTestPhoneSentences) sentences")
            }
        }
        // VoiceBodyUITests: the same made-up sentences with their words, so her body follows them; and a Stop this long
        // after they began (the call the person's Stop makes), with sentences still waiting.
        if let seconds = delay("-AmikaUITestVoiceLine") {
            let stopAfter = args.contains("-AmikaUITestVoiceStop") ? delay("-AmikaUITestVoiceStop") : nil
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard let self else { return }
                self.voice.begin()
                for _ in 0..<MadeUpSpeech.uiTestPhoneSentences {
                    self.voice.enqueue(MadeUpSpeech.uiTestClip(syllables: 10), words: 7, text: MadeUpSpeech.uiTestSentence)
                }
                guard let stopAfter else { return }
                try? await Task.sleep(for: .seconds(stopAfter))
                self.voice.stop()
            }
        }
        if let seconds = delay("-AmikaUITestMouthStreamedWords") {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard let self else { return }
                self.voice.begin()
                self.voice.enqueue(text: MadeUpSpeech.uiTestPhoneLine)
                AmikaLog.app.notice("MOUTH-PROOF phone system voice queued")
                MouthTrace.note("made-up line queued for the system voice")
            }
        }
    }
    #endif

    var isBusy: Bool { current != nil }
    /// The session of the running turn, for POST /talk/stop.
    var currentSessionId: String? { current?.sessionId }
    var currentId: String? { current?.id }
    /// The running turn came from the Watch (its Stop on the iPhone must also reach the Watch).
    @ObservationIgnored private(set) var currentFromWatch = false
    var playedMs: Int? { voice.isSpeaking ? voice.playedMs : nil }

    // MARK: - one turn

    /// What passes through a turn: the stream's own events, and a flag that landed on it from outside.
    private enum Fed: Sendable { case event(StreamEvent), flagged }

    /// Message E: turn `id` was flagged now. If it is the running one, words of hers that a mind wrote are taken back at
    /// once (Chat, the Watch, her voice) and the fixed line stands; words not yet shown are held for the care check.
    func flagged(_ id: String, _ care: CareNotice) {
        guard current?.id == id else { return }
        landed = care
        onFlag?()
    }

    /// Her words as the turn has them now: added to, or put new when they were taken back.
    private func drawDraft(_ text: String) {
        if !text.hasPrefix(draft.text) { draft.reset() }
        if text.count > draft.text.count { draft.append(String(text.dropFirst(draft.text.count))) }
        draftChanged()
    }

    /// Reads one streamed turn to its end. `toWatch` gets every talk_reply message in order; `speakHere` plays her
    /// voice on the iPhone; `divert` sees what speech to text heard and may take the turn away (a spoken Look).
    /// The relay it returns says how the turn ended and whether anything went out.
    /// care-after M5: `cardUp` gets the turn's crisis card once, as soon as anything in the stream flags it: before that
    /// event's words are shown, sent to the Watch or spoken. `onHeard`: what speech to text heard, at once.
    /// Message E: `careCheck` on a care turn whose words nothing has checked: held whole, then CareReply. `tendedByHer`:
    /// her own mind knew of the flag and checked every word itself. `emergency`: the help card's number (CareReply.emergency).
    func run(_ events: AsyncThrowingStream<StreamEvent, Error>, id: String, sessionId: String, speakHere: Bool,
             spokenOnPhone: Bool = false, fromWatch: Bool = false, speed: VoiceSpeed = .normal, userText: String? = nil,
             crisisCard: Bool = true, screened: CareNotice? = nil, mode: ReplyMode = .full,
             careCheck: CareReply.Check? = nil, tendedByHer: Bool = false, emergency: String,
             rescreen: (@MainActor () async -> CareNotice?)? = nil,
             cardUp: (@MainActor (CareNotice) -> Void)? = nil, madeHere: Bool = false,
             onHeard: (@MainActor (String) -> Void)? = nil,
             divert: ((String) -> Bool)? = nil, toWatch: (TalkReplyChunk) -> Void) async -> (relay: StreamRelay, diverted: Bool) {
        var relay = StreamRelay(id: id, sessionId: sessionId)
        relay.mode = mode  // a reply made on the iPhone stays marked on every message (docs/PHONE_BRAIN.md)
        relay.spokenOnPhone = spokenOnPhone
        relay.userText = userText      // crisis care (D-60): the phrase backstop's words when the Bridge's verdict
        relay.crisisCard = crisisCard  // never comes (Stop, a broken stream); off in Settings, they are not read
        relay.careCheck = careCheck
        relay.tendedByHer = tendedByHer
        relay.emergency = emergency
        relay.screened = screened      // the iPhone's own verdict for the turn: its card on every ending
        // A turn that ends with no care from the stream (Stop, barge-in, a broken stream) reads the turn's verdict
        // again first (the lead, fable-review-app round 7): one flagged after the first wait still ends with its card.
        var rescreened = false
        func readAgain() async {
            guard !rescreened, relay.endsWithoutCare, let rescreen else { return }
            rescreened = true
            relay.rescreened(await rescreen())
        }
        relayed = nil
        var serial = -1
        defer { relayed = wipedSerial == serial ? nil : relay }  // after Delete All, nothing kept for a resend
        current = (id, sessionId)
        currentFromWatch = fromWatch
        voice.speed = speed
        stopped = false
        self.madeHere = madeHere
        heardAtStop = nil
        voice.newTurn()           // fable-review-app round 5: every turn starts from no words, spoken here or not
        speakingHere = speakHere
        note = nil
        draft.reset()
        draftChanged()
        status.phase = .thinking
        landed = nil
        if speakHere {
            voice.begin()
            interruption.dismiss()  // what an interrupted turn had left to say is dropped with it (its Resume too)
        }
        if let care = relay.takeCard() { cardUp?(care) }  // M5: flagged before her stream began
        var diverted = false
        // The events pass through a second stream that Stop can end: the Bridge's stream may stay open and silent.
        let (feed, input) = AsyncThrowingStream<Fed, Error>.makeStream()
        let pump = Task {
            do {
                for try await event in events { input.yield(.event(event)) }
                input.finish()
            } catch {
                input.finish(throwing: error)
            }
        }
        turnSerial += 1
        serial = turnSerial
        endStream = {
            input.finish()
            pump.cancel()  // closing the Bridge's stream counts as Stop there
        }
        onFlag = { input.yield(.flagged) }
        defer {
            pump.cancel()
            endStream = nil
            onFlag = nil
        }
        // Message E: the flag that landed from outside, once. Words taken back: her voice stops, the fixed line is drawn,
        // sent and said, and the stream that wrote them is closed.
        func applyLanded() {
            guard let care = landed, wipedSerial != serial else { return }
            landed = nil
            relay.rescreened(care)
            let chunks = relay.flagged(now: Date().timeIntervalSince1970)
            guard !chunks.isEmpty else { return }
            takenBack(chunks)
        }
        func takenBack(_ chunks: [TalkReplyChunk]) {
            voice.stop()
            for chunk in chunks { toWatch(chunk) }
            relayed = relay
            drawDraft(relay.text)
            say(relay.takeSpeech())
        }
        func say(_ sentences: [StreamSentence]) {
            guard !stopped else { return }
            guard speakHere else {
                // Written, or said on the Watch: her face here shows how the last of it is meant.
                if let felt = sentences.compactMap({ Feeling.of(tone: $0.emotion, text: $0.text) }).last { AliveCue.feel(felt, for: 2) }
                return
            }
            for sentence in sentences {
                let feeling = Feeling.of(tone: sentence.emotion, text: sentence.text)
                // Her voice, or the system voice for a sentence whose voice failed (review r2 N3): never silent.
                if let audio = sentence.audio {
                    voice.enqueue(audio, words: BrainHeard.words(sentence.text), text: sentence.text, feeling: feeling)
                } else {
                    voice.enqueue(text: sentence.text, feeling: feeling)
                }
            }
        }
        do {
            for try await fed in feed {
                guard case .event(let event) = fed else {
                    applyLanded()
                    if relay.careReplaced { break }
                    continue
                }
                if stopped {
                    // Stopped: nothing more of this reply is shown or sent. Only the Bridge's end of the turn counts
                    // (it carries what he had heard); if that does not come in time the turn is closed below.
                    if Date() > stopDeadline { break }
                    switch event {
                    case .done, .error, .care: break  // M5: a flag that comes after a Stop is still a flag
                    default: continue
                    }
                }
                switch event {
                case .done, .error: await readAgain()  // the closing message carries the card
                default: break
                }
                let handling = TurnStages.started()  // proof C: one event's work on main, from here to the loop's end
                let chunks = relay.consume(event, now: Date().timeIntervalSince1970)  // a transcript is kept first
                // A crisis care event: her care hold now, so her face and body stay calm through the rest of the reply
                // (it was set only at the stream's end; crisis audit 2026-12-20, hole 13).
                if relay.takeCareHold() { SpeaksFirstPhone.turnRead(.flagged, care: relay.care?.notice, turn: relay.id) }
                if let care = relay.takeCard() { cardUp?(care) }  // M5: the card, then whatever this event brought
                if case .transcript(let heard) = event, !heard.isEmpty { onHeard?(heard) }
                if case .transcript(let heard) = event, divert?(heard) == true {
                    diverted = true
                    break
                }
                if relay.careReplaced, !draft.text.isEmpty {  // words already shown were taken back
                    takenBack(chunks)
                    break
                }
                for chunk in chunks { toWatch(chunk) }
                if !chunks.isEmpty { relayed = relay }
                // She waits for his yes: the card goes to Approvals and to the Watch now (SparksModel.refresh pushes it).
                if event.parksAnApproval { Task { @MainActor in await SparksModel.shared.refresh() } }
                say(relay.takeSpeech())  // a held sentence is not among them until the care check let it go
                status.phase = relay.phase
                drawDraft(relay.text)
                if !draft.text.isEmpty { status.stillThinking = false }  // her first words: no longer "still thinking"
                TurnStages.markSlow("event-slow", from: handling, "kind=\(event.probeKind)")
            }
        } catch {
            // A broken stream: StreamRelay.streamBroke below closes the turn for the Watch.
        }
        TurnStages.mark("relay-read")  // crash-hunt: the stream's end; her voice may still play
        if !diverted, wipedSerial != serial {  // a turn Delete All ended sends nothing more, its close included
            if relay.isRunning { await readAgain() }  // Stop or a broken stream closes the turn here
            let now = Date().timeIntervalSince1970
            let closing = stopped ? relay.stoppedHere(now: now) : relay.streamBroke(now: now)
            for chunk in closing { toWatch(chunk) }
            say(relay.takeSpeech())  // a care turn that broke off: what the check left of it
        }
        onFlag = { [weak self] in  // the stream is over: a flag now stops the words her voice is still saying
            if !relay.wordsMayStay { self?.voice.stop() }
        }
        applyLanded()
        while speakHere, voice.isSpeaking, !stopped {
            status.phase = .speaking
            await voice.untilIdle()  // a queued message never cuts her off; Stop does (and VoiceBound, a stuck sentence), and a flag on her own words
            TurnStages.mark("voice-idle")
            applyLanded()
        }
        draft.reset()
        draftChanged()
        status.phase = .idle
        current = nil
        watchTurn = nil
        currentFromWatch = false
        if fromWatch, !speakHere, !stopped, !diverted, relay.audioChunksSent > 0 {
            watchTurn = (id, sessionId, Date().addingTimeInterval(relay.spokenSeconds + Self.watchPlaybackSlack))
        }
        return (relay, diverted)
    }

    /// Delete All (review round 13, 13-1): the running turn ends now. Its event stream is closed (closing the Bridge's
    /// stream counts as Stop there; her mind's producer is cancelled by PhoneModel), her voice here stops, nothing
    /// more of it is shown, sent or kept for a resend, and the typed messages waiting go.
    func stopForDeleteAll() {
        if current != nil { wipedSerial = turnSerial }
        stopped = true
        endStream?()
        voice.stop()
        relayed = nil
        watchTurn = nil
        heardAtStop = nil
        draft.reset()
        draftChanged()
        interruption.dismiss()
        clearQueue()
    }

    /// How many of her words had begun to play on this iPhone when a Stop came for turn `id`; nil without one.
    func heardWords(_ id: String) -> Int? {
        guard let heard = heardAtStop, heard.id == id else { return nil }
        return heard.words
    }

    /// Stop: her voice here ends now. The caller also tells the Bridge (POST /talk/stop), which ends the stream.
    /// The Watch lost a chunk of her voice in a streamed turn: the message to send again, once per index.
    func retransmit(id: String, index: Int) -> TalkReplyChunk? {
        guard relayed?.id == id else { return nil }
        return relayed?.retransmit(index: index)
    }

    /// A Stop from the Watch for a turn whose stream already ended: the session to tell the Bridge about, once.
    func finishedWatchTurn(_ id: String) -> String? {
        guard let turn = watchTurn, turn.id == id else { return nil }
        watchTurn = nil
        return Date() <= turn.playsUntil ? turn.sessionId : nil
    }

    func markStopped() {
        // Fable-review-app round 5: a turn spoken here records what had begun to play, none included (a Stop before
        // her first sentence plays heard nothing: her turn keeps no reply, or an empty one when flagged, D-413). A
        // turn the Watch speaks records nothing here: the Watch says how far it played (round 10).
        if !stopped, let current, speakingHere { heardAtStop = (current.id, voice.startedWords) }
        stopped = true
        // bar-fix (run 50999910098): Stop, "thinking" and her words stood until the grace below ran out, then through
        // the end of the turn. What Chat shows changes with the tap, whatever her mind is still doing.
        status.phase = .idle
        stopDeadline = Date().addingTimeInterval(Self.stopGrace)
        let turn = turnSerial
        if madeHere { endStream?() }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.stopGrace))
            guard let self, self.turnSerial == turn, self.stopped else { return }
            self.endStream?()  // the Bridge did not end the turn in time: it is closed here
        }
        voice.stop()
        interruption.dismiss()
    }

    // MARK: - typed messages while she is busy

    /// False when the queue is full or the text is empty (the field keeps the text).
    /// `care`: the phrase backstop's flag on the words (round 42-2), shown as the card above the queue at once.
    func enqueue(_ text: String, id: String = UUID().uuidString, care: CareNotice? = nil) -> Bool {
        let added = queue.add(text, id: id, care: care)
        status.queued = queue.count
        if !added, queue.isFull { note = "\(ChatQueue.limit) messages are waiting - wait for Amika or cancel one" }
        return added
    }

    func takeNext() -> QueuedMessage? {
        let next = queue.next()
        status.queued = queue.count
        return next
    }

    /// Round 46-3: a waiting turn has ended (its line has the card): the queue's card goes unless another waits flagged.
    func settleCare() {
        queue.settle()
    }

    func cancelQueued(_ id: String) {
        queue.cancel(id)
        status.queued = queue.count
    }

    /// Send Now: the message goes to the front; the caller stops her turn so it is sent next.
    func sendNow(_ id: String) {
        queue.moveToFront(id)
    }

    func clearQueue() {
        queue.removeAll()
        status.queued = 0
    }

    // MARK: - the iPhone's Talk button

    /// Records one spoken turn (it ends when he stops talking). nil: nothing heard, cancelled, or no microphone.
    func record() async -> Data? {
        guard !recording else { return nil }
        guard await AVAudioApplication.requestRecordPermission() else {
            note = TalkFailure.micDenied.message
            return nil
        }
        note = nil
        capture.onRequest = { [weak self] data in Task { @MainActor in self?.recorded(data) } }
        do {
            try capture.start(.request)
        } catch {
            capture.stop()
            note = "Microphone not available"
            return nil
        }
        recording = true
        // review-62: the recorder's own limits count sound; a microphone that gives none is ended by the clock.
        recordings += 1
        let mine = recordings
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(AwaitBound.recording))
            guard let self, self.recording, self.recordings == mine else { return }
            self.recorded(nil)
        }
        return await withCheckedContinuation { (c: CheckedContinuation<Data?, Never>) in recordingDone = c }
    }

    /// A second tap on Talk while recording: forget this recording.
    func cancelRecording() {
        guard recording else { return }
        recorded(nil)
        note = nil  // he cancelled it himself: no "didn't hear you"
    }

    private func recorded(_ data: Data?) {
        guard recording else { return }
        capture.stop()
        recording = false
        if data == nil, !interruption.isInterrupted { note = TalkFailure.didNotHear.message }
        recordingDone?.resume(returning: data)
        recordingDone = nil
    }

    // MARK: - calls, Siri, timers (spec 16.4, 22.4)

    private func audioInterrupted() {
        guard interruption.began(speaking: voice.isSpeaking, recording: recording) else { return }
        voice.pause()
        if recording { recorded(nil) }
    }

    /// The banner's Resume: her voice goes on where it paused. A cut recording is not resumed (he taps Talk again).
    func resumeAfterInterruption() {
        if interruption.resume() == .speaking {
            try? AVAudioSession.sharedInstance().setActive(true)
            voice.resume()
        }
    }
}
