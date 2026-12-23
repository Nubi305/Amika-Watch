import Foundation

// Her brain answering on the iPhone (docs/PHONE_FIRST.md, the lead's round 3 for phone-turn). Plain logic, tested on
// Linux; the app (AmikaPhone PhoneModel.answerOnIPhone, PhoneHerMind) only wires it to llama.cpp, her MemoryStore and
// the bundled crisis screen.
// - Who answers a turn: her own mind (llama.cpp, once her GGUF is downloaded and verified) > Lite (Apple's Foundation
//   Models) > the Mac. With her mind ready the iPhone is the default and the Mac is the optional bigger brain;
//   a turn only the Mac can do (MacNeed: a Look, mail, approvals, her tools) still goes to the Mac.
// - Her reply as it grows, for PhoneBrainTurn.run (the same StreamingRelay as the Mac's stream).
// - One crisis verdict a turn (CrisisScreenChoice, made before the hands and her brain): it holds the hands, adds her
//   crisis note and gives the card when the Bridge gave none.

// MARK: - who answers

/// Which mind on the iPhone answers a turn the iPhone was chosen for.
public enum IPhoneMind: String, Sendable, Equatable {
    /// Her own model (llama.cpp and her GGUF) with her brain (BrainSession): her prompt, memory and rules.
    case her
    /// Apple's on-device model with the short Lite prompt: the labelled last resort.
    case lite
}

/// The decision for one live turn: the mind and why (BrainChoice), and which mind of the iPhone's when it answers.
public struct TurnAnswerer: Sendable, Equatable {
    public var choice: BrainChoice
    /// nil when the Mac answers.
    public var mind: IPhoneMind?

    public init(choice: BrainChoice, mind: IPhoneMind?) { (self.choice, self.mind) = (choice, mind) }

    /// - `herMindReady`: her GGUF is downloaded and verified and her mind is made (PhoneMind exists).
    /// - `liteAvailable`: Apple's model can run now (LiteAvailability.available).
    /// - the rest as BrainChoice.decide.
    /// With her mind ready: the Mac only when it is asked for (MacNeed, or the "Mac" setting with the
    /// Mac there); otherwise her mind, Auto included, whatever the Mac's speed. Without it: BrainChoice.decide, with
    /// Lite as the iPhone's mind, as before.
    public static func decide(setting: BrainSetting, need: MacNeed?, herMindReady: Bool, liteAvailable: Bool, macAway: Bool,
                              speed: BrainSpeed, now: TimeInterval) -> TurnAnswerer {
        guard herMindReady else {
            let choice = BrainChoice.decide(setting: setting, need: need, iPhoneAvailable: liteAvailable, macAway: macAway,
                                            speed: speed, now: now)
            return TurnAnswerer(choice: choice, mind: choice.brain == .iPhone ? .lite : nil)
        }
        if let need { return TurnAnswerer(choice: BrainChoice(brain: .mac, reason: .needsMac(need)), mind: nil) }
        switch setting {
        case .mac where !macAway: return TurnAnswerer(choice: BrainChoice(brain: .mac, reason: .setToMac), mind: nil)
        case .mac, .auto: return TurnAnswerer(choice: BrainChoice(brain: .iPhone, reason: macAway ? .macAway : .herMind), mind: .her)
        case .iPhone: return TurnAnswerer(choice: BrainChoice(brain: .iPhone, reason: .setToIPhone), mind: .her)
        }
    }
}

// MARK: - is the Mac there

/// Whether the Mac is there for a turn, known before the turn (the app review's finding: LiteSwitch starts `.full` at
/// each launch, so "not in Lite" did not mean the Mac was there, and with her mind ready a turn that needed the Mac
/// waited out the Bridge's timeouts against a Mac that was not there).
public enum MacPresence: Sendable, Equatable {
    case there, away, unknown

    /// A Bridge answer or /health this recent says the Mac is there.
    public static let fresh: TimeInterval = 300

    /// `paired`: a Bridge was set up on this iPhone (its address and key). Never paired: away.
    public static func of(paired: Bool, lite: LiteSwitch, now: TimeInterval) -> MacPresence {
        guard paired else { return .away }
        if lite.mode == .lite { return .away }
        return now - lite.lastBridgeTry <= fresh ? .there : .unknown
    }

    /// Whether the turn asks /health first (LiteSwitch.probeTimeout, 3 s): only with her mind ready, a turn he asked
    /// the Mac's part of, and nothing known. Every other turn waits for no Bridge.
    public static func probeFirst(_ presence: MacPresence, need: MacNeed?, herMindReady: Bool) -> Bool {
        herMindReady && need != nil && presence == .unknown
    }
}

extension MacAway {
    /// For her prompt when she answers a turn whose Mac part can't be done (BrainContextLine `extra`): the app has
    /// said so already, she answers the rest and never says she did it.
    public static func contextNote(_ need: MacNeed) -> String {
        "his Mac can't be reached now, so \(need.line); the app has just told him so in its own words before yours: " +
            "don't repeat it, never say you did it, and answer the rest of what he said"
    }

    /// The fixed true line, then her own reply to the rest, as one reply of hers: the line first, then the line with
    /// each snapshot of hers after it. Her mind failing ends the reply with the line alone; Stop and barge-in end hers.
    public static func withHer(_ line: String, _ her: AsyncThrowingStream<String, Error>) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { go in
            go.yield(line)
            let task = Task {
                do {
                    for try await said in her where !said.isEmpty { go.yield(line + " " + said) }
                } catch {}
                go.finish()
            }
            go.onTermination = { _ in task.cancel() }
        }
    }
}

// MARK: - a turn over a turn still going

/// A new turn while her last reply is still going (the app review's finding B): the older one is stopped and given a
/// moment; a turn that still cannot start was returned as done with nothing said, after its hands line may already
/// have been booked. Now the wait comes before the hands, and a turn that cannot start gets an honest line.
public enum TurnOverlap {
    public enum Outcome: Sendable, Equatable {
        case go
        /// The Watch stopped this turn before it started: nothing is said (he asked for that).
        case stoppedByWatch
        /// Her last reply would not end: this turn gets `busyLine`, and nothing of it is booked.
        case busy
    }

    public static let busyLine = "I'm still finishing what I was saying. Say that again in a moment?"

    public static func outcome(stillBusy: Bool, stoppedByWatch: Bool) -> Outcome {
        if stoppedByWatch { return .stoppedByWatch }
        return stillBusy ? .busy : .go
    }
}

extension BrainSetting {
    /// The line under the picker. The picker's own words stay short (`title`: Auto, Mac, iPhone; "Bigger brain (Mac)"
    /// was cut to "Bigger brain (M…"), so what the Mac is to her is said here. No Mac paired: nothing is promised of one.
    public func explanation(herMind: Bool, macPaired: Bool) -> String {
        guard macPaired else {
            return self == .mac ? "No Mac is paired, so this iPhone answers. You can pair one in Settings." : "This iPhone answers."
        }
        guard herMind else { return explanation }
        switch self {
        case .auto, .iPhone: return "She answers on this iPhone, with her memory here. Your Mac still does what only it can: a Look, mail, approvals, her tools."
        case .mac: return "Your Mac answers when it can be reached, as her bigger brain. When it can't, she answers on this iPhone."
        }
    }

    /// The section's footer: where what they say is kept.
    public static func keptLine(herMind: Bool, macPaired: Bool) -> String {
        let label = "A reply made on this iPhone is labelled \"on iPhone\". "
        switch (herMind, macPaired) {
        case (true, true): return label + "Her mind and her memory of you are on this iPhone; what you say to her here is kept here, and also filed in her memory on your Mac when it can be reached. Delete All removes both."
        case (false, true): return label + "She still has her memory here: your Mac sends what she remembers for each message, and this iPhone keeps a few facts about you for when the Mac is away. What you said is filed in her memory on the Mac."
        case (true, false): return label + "Her mind and her memory of you are on this iPhone, and what you say to her is kept here. Delete All removes it."
        case (false, false): return label + "What you say to her is kept on this iPhone. Delete All removes it."
        }
    }
}

// MARK: - her reply as it grows

/// Her turn failed before a word: the turn can go to the Mac or Lite's error path (BrainChoice.afterIPhoneFailure).
public struct BrainTurnFailed: Error, Equatable {
    public var reason: String
    /// Her memory was deleted while the turn waited: the turn was dropped, not failed (nothing goes to the Mac or Lite).
    public static let deleted = "deleted before it ran"
}

extension BrainPhoneTurn {
    /// Her Talk on this iPhone as the spoken text so far, each time it grows (her first sentence as soon as she has
    /// it, then her whole reply), for PhoneBrainTurn.run. `verdict`: the turn's one crisis verdict, made before the
    /// hands. The stream ends with `BrainTurnFailed` when she said nothing (the model failed or gave nothing).
    /// Ending the stream (Stop, barge-in) cancels her turn and with it the model's reply. `finished` gets the turn.
    /// `tones` gets how she says each part (her mind's own tags), for her face.
    public func snapshots(_ text: String, verdict: CareNotice?, context: BrainTalkContext, includeHealth: Bool = false,
                          closing: (@Sendable (Bool) -> ForgetSaid?)? = nil, extra: [String] = [], turnId: String = UUID().uuidString,
                          tones: LineTones? = nil,
                          finished: @escaping @Sendable (BrainPhoneTurnResult) -> Void = { _ in }) -> AsyncThrowingStream<String, Error> {
        let box = UncheckedBox(self)
        // The epoch he asked in (review fable-core round 7): read now, not when the turn's place in the chain comes.
        let asked = MemoryRules.turnEpoch ?? MemoryRules.forgets
        return AsyncThrowingStream { go in
            let spoken = SpokenSoFar(tones: tones)
            // His Stop or barge-in ends the stream: what had reached him by then is what he heard (D-2).
            let heard = HeardWords()
            // After the turn before has ended on her session (B-4): it may still be keeping its words.
            chain.yieldAside()  // speaks-first: a line she writes ahead gives way to them at once
            let task = chain.then { await MemoryRules.forgettingAgainIfEmptied(since: asked) {
                // Stopped while it waited its place (review round 2, B-4): it reads nothing of her memory and asks
                // her model nothing.
                if Task.isCancelled {
                    go.finish()
                    return
                }
                // Delete All came while this turn waited its place: his message was said before it, so it never
                // reaches her model or her gates, and nothing of it is kept.
                if box.value.memoryClosed {
                    go.finish(throwing: BrainTurnFailed(reason: BrainTurnFailed.deleted))
                    return
                }
                box.value.hisTurnBegins?(box.value.session)  // speaks-first: her rung lines go before their words
                // review 67 A: `closing` does what a spoken Forget asks (MemoryStore.closeForget), here in its place in the
                // chain, so the turn before it has been kept. The line is said after the delete was read back, never
                // before. Her turn still runs: nothing of her own reply is said, and what is kept is the line with
                // nothing named, so her next prompt does not hold the thing. In the careful time nothing is deleted by
                // voice: `closing` is told (true), and gives crisis_care's careful line (`later`).
                let closed = closing?((box.value.inCare?(turnId) ?? false) || box.value.session.memory.inCare())
                let line = closed?.line ?? ""
                if let closed {
                    box.value.session.forget(said: closed, name: (box.value.session.memory as? MemoryStoreBrainMemory)?.store.statedNameFact())
                    spoken.say(line)
                    tones?.note(line, closed.state == .later ? BrainRules.careLater.1 : "casual_smile")  // as the segment below
                    go.yield(line)
                }
                var result = await box.value.talk(text, verdict: verdict, context: context, includeHealth: includeHealth,
                                                  extra: extra, turnId: turnId) { event in
                    if closed == nil, let grown = spoken.take(event) { go.yield(grown) }
                }
                TurnStages.mark("talk-done")
                result.forgot = closed
                if let closed {
                    if result.turn.kept != nil {
                        box.value.session.said(turnId, instead: closed.keptLine)
                        result.turn.kept = box.value.session.kept(turnId)
                    }
                    result.turn.segments = [BrainSegment(line, closed.state == .later ? BrainRules.careLater.1 : "casual_smile")]  // said, also when her mind gave nothing
                }
                // A stopped turn keeps only what he heard: in her history (the next prompt) and her memory, and the
                // app (her learn call) is handed the turn as he heard it, never words he did not (review round 2, D-2).
                if let words = heard.words, result.turn.kept != nil {
                    switch box.value.session.heard(turnId, words: words) {
                    case .cut:
                        result.turn.kept = box.value.session.kept(turnId)
                        if closed == nil { result.turn.kept?.text = text }  // her-sense: a Forget not done yet is learned from as said
                    case .dropped: result.turn.kept = nil
                    case .none, .whole: break
                    }
                }
                finished(result)
                if result.turn.segments.isEmpty {
                    let reason = result.turn.events.compactMap { if case .error(let e) = $0 { e } else { nil } }.first ?? "nothing said"
                    go.finish(throwing: BrainTurnFailed(reason: reason))
                } else {
                    go.finish()
                }
            } }
            go.onTermination = { ending in
                if case .cancelled = ending { heard.stop(at: spoken.sent) }
                task.cancel()
            }
        }
    }
}

/// Her spoken text so far from her turn's events: the first sentence (`surface`), then the rest (`deep`).
final class SpokenSoFar: @unchecked Sendable {
    private let lock = NSLock()
    private let tones: LineTones?
    private var text = ""
    private var _sent = ""

    init(tones: LineTones? = nil) { self.tones = tones }

    /// The text once it grew, else nil.
    func take(_ event: BrainEvent) -> String? {
        lock.lock(); defer { lock.unlock() }
        switch event {
        case .surface(_, let reply, let tone) where !reply.isEmpty:
            text = reply
            tones?.note(reply, tone)
        case .deep(let segments, _) where !segments.isEmpty:
            for segment in segments { tones?.note(segment.text, segment.tone) }
            text = ([text] + segments.map(\.text)).filter { !$0.isEmpty }.joined(separator: " ")
        default:
            return nil
        }
        _sent = text
        return text
    }

    /// A closed line said in place of her reply.
    func say(_ line: String) { lock.withLock { (text, _sent) = (line, line) } }

    /// What was handed on so far.
    var sent: String { lock.withLock { _sent } }
}

/// Where his Stop or barge-in cut her reply, in words (nil: it was not cut).
final class HeardWords: @unchecked Sendable {
    private let lock = NSLock()
    private var _words: Int?
    var words: Int? { lock.withLock { _words } }
    func stop(at text: String) { lock.withLock { if _words == nil { _words = BrainHeard.words(text) } } }
}

/// Carries a value that is used from one task at a time (her session runs one turn at a time).
struct UncheckedBox<Value>: @unchecked Sendable {
    let value: Value
    init(_ value: Value) { self.value = value }
}

// MARK: - one verdict a turn: the card and the hands

extension PhoneCare {
    /// The card on her reply: the Bridge's verdict when it screened his words in time, else the phone's own verdict
    /// (CrisisScreenChoice.care: the card only with his switch on, the medical note either way).
    public static func onReply(screen: BrainScreenResponse?, verdict: CareNotice?, userText: String, cardEnabled: Bool) -> StreamCare? {
        if let screen, screen.screened { return screen.care }
        return CrisisScreenChoice.care(verdict: verdict, userText: userText, cardEnabled: cardEnabled)
    }
}

extension HandsVet {
    /// The verdict the hands get (D-138: a flagged turn books nothing): the Bridge's when it flagged the turn, else the
    /// phone's own when it did, else the Bridge's (or nil). A crisis either one saw holds the hands: the phone's screen
    /// runs whether or not the Mac is there, and his card switch never turns the holds off.
    public static func care(bridge: StreamCare?, screened: CareNotice?) -> StreamCare? {
        if let bridge, bridge.kind == "crisis", !bridge.sources.isEmpty { return bridge }
        if let screened, screened.kind == "crisis", !screened.sources.isEmpty {
            return StreamCare(kind: screened.kind, categories: screened.categories.map(\.rawValue), sources: screened.sources,
                              version: screened.version)
        }
        return bridge
    }
}

// MARK: - her turn made for the app

public enum BrainOnIPhone {
    /// Her turn on this iPhone: her persona, her memory on the phone's MemoryStore (MemoryStoreBrainMemory, D-352),
    /// her model, and the crisis screen the app screens with (its verdict is made once a turn, before the hands).
    /// After a restart her name for him is the one he told her before (brain.py's start: the "name" fact).
    public static func turn(persona: BrainPersona, store: MemoryStore, model: BrainModel, screen: BrainCrisisScreen,
                            maxTurns: Int = 12, learnsAtKeep: Bool = true, clock: @escaping @Sendable () -> BrainClock) -> BrainPhoneTurn {
        if persona.userName.isEmpty { persona.userName = BrainPersona.plainName(store.statedNameFact()) }
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: learnsAtKeep)
        let session = BrainSession(persona: persona, memory: memory, model: model,
                                   maxTurns: maxTurns, clock: clock)
        return BrainPhoneTurn(session: session, screen: screen)
    }
}

extension MemoryStore {
    /// brain.py at its start: the name he told her before (`His name is …` under the "name" fact), "" when none or
    /// when the store cannot be read.
    public func statedNameFact() -> String {
        guard let fact = (try? facts())?.first(where: { $0.key == "name" }) else { return "" }
        var name = Substring(fact.text.dropFirst("His name is ".count))
        while name.last == "." { name = name.dropLast() }
        return String(name)
    }
}

extension BrainClock {
    /// The wall clock in `timeZone` (her day, her greeting): the phone's own time.
    public static func at(_ date: Date, timeZone: TimeZone) -> BrainClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return BrainClock(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1, hour: c.hour ?? 0, minute: c.minute ?? 0,
                          second: c.second ?? 0)
    }
}

extension BrainTalkContext {
    /// The app's context for a turn (what it sends the Bridge as `context`), for her context line on the iPhone.
    /// Health values reach her line only with his Health Context switch on (BrainContextLine.build's `includeHealth`).
    public init(_ talk: TalkContext) {
        self.init(time: talk.time, timezone: talk.timezone, device: talk.device)
        (heartRate, workoutActive, workoutType, stepsToday) = (talk.heartRate, talk.workoutActive, talk.workoutType, talk.stepsToday)
        (locationCity, lastLookDescription, digestSummary, quietHours) = (talk.locationCity, talk.lastLookDescription, talk.digestSummary, talk.quietHours)
    }
}
