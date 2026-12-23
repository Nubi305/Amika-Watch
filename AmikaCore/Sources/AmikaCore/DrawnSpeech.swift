import Foundation

// Her drawn figure follows what she is saying (docs/briefs/voice-motion.md, "the drawn figure"): the same line, the
// same stresses, phrases and pauses as the 3D body's (VoicePerformance), turned into what a drawing can do:
//
//   - her head dips on the strongest stress of most phrases, and is held a little differently each phrase;
//   - her brows lift on accents and through a question's end, where the pack draws raised brows; her eyes widen on good
//     news (or at a question's end, in a pack with no raised brows), where it draws wide eyes;
//   - she blinks at some of her pauses, breathes in before she speaks, and leans in once, on the strongest stress
//     with no clip around it;
//   - a talking clip (BodyClip.swift) starts early enough that its stroke frame falls on a stressed word: never two at
//     once, a rest of a few seconds between them, never the same twice running, none in a short reply.
//
// What a sentence means leans the choice of clip (LineMeaning): sad lines have none at all, soft sentences none in
// them. Seeded, and planned once when the line is set, so a frame only reads it. Nothing here in a care turn or as a
// calm still: AliveDirector plays her as it does without a line.

/// What a sentence of hers does, as far as her clips go. English words only; the first that fits, most careful first.
public enum LineMeaning: String, Sendable, CaseIterable, Codable {
    case sad, soft, dontKnow, question, joke, goodNews, fond, list, plain

    /// The clips that suit it best; another talking clip may still play. Empty for `sad` and `soft`: she is still.
    public var clips: [BodyClipName] {
        switch self {
        case .sad, .soft: []
        case .dontKnow: [.shrug]
        case .question: [.chin, .talkLeft]
        case .joke: [.laugh]
        case .goodNews: [.talkBoth, .chest]
        case .fond: [.chest, .clasped]
        case .list: [.talkRight]
        case .plain: BodyClipName.talking
        }
    }

    private static let sadWords = ["sorry", "sad", "hurt", "hurts", "hurting", "lonely", "grief", "died", "funeral", "cry",
                                   "crying", "miss them", "miss you", "miss her", "miss him", "passed away", "hard day",
                                   "rough day", "awful", "heartbroken", "scared", "afraid"]
    private static let softWords = ["here with you", "here for you", "take your time", "get some rest", "rest well",
                                    "sleep well", "good night", "goodnight", "deep breath", "breathe", "be gentle", "gently",
                                    "take it easy", "it's okay", "it's ok", "no rush", "quiet"]
    private static let unsureWords = ["i don't know", "i dont know", "not sure", "no idea", "hard to say", "who knows",
                                      "i can't tell", "can't say"]
    private static let goodWords = ["congratulations", "congrats", "you did it", "we did it", "proud of you", "good news",
                                    "great news", "amazing", "wonderful", "fantastic", "awesome", "yay", "hooray", "well done",
                                    "so happy", "so glad", "that's great", "brilliant"]
    private static let jokeWords = ["haha", "hahaha", "hehe", "just kidding", "i'm kidding", "joke", "joking", "teasing you", "so funny"]
    private static let fondWords = ["thank you", "thanks", "means a lot", "means so much", "i missed you", "i care", "i love",
                                    "my heart", "i'm glad", "i'm happy", "so sweet", "so kind", "i promise", "i hope"]
    private static let listWords = ["first", "second", "then", "after that", "finally", "next"]

    private static let openers: Set<String> = ["so", "well", "okay", "ok", "oh", "anyway", "now", "yes", "no", "and", "but", "hey", "wait"]

    public static func of(_ sentence: String) -> LineMeaning {
        let words = BodyCue.words(sentence)
        func has(_ phrases: [String]) -> Bool {
            phrases.contains { p in
                guard let at = words.range(of: " \(p) ") else { return false }
                // "not great news", "wasn't amazing": the word before turns it round.
                let before = words[..<at.lowerBound].split(separator: " ").last ?? ""
                return before != "not" && before != "no" && before != "never" && !before.hasSuffix("n't")
            }
        }
        if has(sadWords) { return .sad }
        if has(unsureWords) { return .dontKnow }
        if has(softWords) { return .soft }
        if sentence.trimmingCharacters(in: CharacterSet(charactersIn: " \n\t\"'\u{201D}\u{2019})")).hasSuffix("?") { return .question }
        if has(jokeWords) { return .joke }
        if has(goodWords) { return .goodNews }
        if has(fondWords) { return .fond }
        // Three parts or more, an opener ("So,", "Okay,") not counted.
        var parts = sentence.split(whereSeparator: { $0 == "," || $0 == ";" }).map { $0.split(whereSeparator: \.isWhitespace) }
        if let first = parts.first, first.count == 1, openers.contains(first[0].lowercased()) { parts.removeFirst() }
        if parts.count >= 3, let last = parts.last?.first, last == "and" || last == "or" { return .list }
        if listWords.filter({ has([$0]) }).count >= 2 { return .list }
        return .plain
    }

    /// `text` in sentences, each with its meaning and how many words it has.
    static func sentences(_ text: String) -> [(meaning: LineMeaning, words: Int)] {
        var out: [(LineMeaning, Int)] = []
        var open = ""
        func close() {
            let words = open.split(whereSeparator: \.isWhitespace).filter { $0.contains { $0.isLetter || $0.isNumber } }.count
            if words > 0 { out.append((of(open), words)) }
            open = ""
        }
        var last: Character = " "
        for c in text {
            // A sentence ends at the space after its mark ("3.5" and "?!" do not end one).
            if c.isNewline || (c.isWhitespace && ".!?\u{2026}\"\u{201D}".contains(last)) { close() } else { open.append(c) }
            last = c
        }
        close()
        return out
    }
}

/// A sentence of a line, when it is said, and what it does.
public struct SpokenSentence: Sendable, Equatable {
    public var start: TimeInterval
    public var end: TimeInterval
    public var meaning: LineMeaning

    public init(start: TimeInterval, end: TimeInterval, meaning: LineMeaning) {
        (self.start, self.end, self.meaning) = (start, end, meaning)
    }
}

/// How long a clip of the pack's plays and when its stroke (the far point of the move) falls in it.
public struct ClipTiming: Sendable, Equatable {
    public var length: TimeInterval
    public var stroke: TimeInterval
    /// Whether it can be shown backwards: a video is read in order only (ClipVideoDecoder).
    public var rewinds: Bool

    public init(length: TimeInterval, stroke: TimeInterval, rewinds: Bool = true) {
        (self.length, self.stroke, self.rewinds) = (length, stroke, rewinds)
    }
}

/// What the pack's face can show while she speaks (AliveManifest.speechFace).
public struct SpeechFace: Sendable, Equatable {
    public var raisedBrows: Bool
    public var wideEyes: Bool

    public init(raisedBrows: Bool = false, wideEyes: Bool = false) {
        (self.raisedBrows, self.wideEyes) = (raisedBrows, wideEyes)
    }
}

/// What a pack gives her to speak with: its talking clips and what its face can show.
public struct SpeechArt: Sendable, Equatable {
    public var clips: [BodyClipName: ClipTiming]
    public var face: SpeechFace

    public init(clips: [BodyClipName: ClipTiming] = [:], face: SpeechFace = SpeechFace()) {
        (self.clips, self.face) = (clips, face)
    }
}

/// One line of hers, measured as soon as its audio is made and before it plays. Making one reads the whole audio
/// (`VoiceProsody.measure`): do it off the main thread.
public struct SpokenLine: Sendable, Equatable {
    /// Her body needs this long before the voice: she breathes in, and her first move can start. Told this much ahead
    /// of the audio she has it; told as it starts she does without the breath and moves a little later. Never delay
    /// the audio for it.
    public static let headStart: TimeInterval = 0.5

    public let text: String
    /// Its plan, as if its audio started at 0.
    public let plan: SpeechPlan

    /// Audio Kokoro made: every token's phoneme and predicted duration, and the samples (16-bit, one channel).
    public init(text: String, tokens: [String], durations: [Int], samples: [Int16], rate: Double) {
        self.text = text
        let seconds = rate > 0 ? Double(samples.count) / rate : 0
        plan = SpeechPlanner.kokoro(text: text, tokens: tokens, durations: durations, audioSeconds: seconds > 0 ? seconds : nil, start: 0)
            .voiced(by: VoiceProsody.measure(samples, rate: rate))
    }

    /// Audio with no timings (another voice's): the spelling's estimate stretched to it.
    public init(text: String, samples: [Int16], rate: Double) {
        self.text = text
        plan = SpeechPlanner.systemVoice(text: text, start: 0).stretched(to: rate > 0 ? Double(samples.count) / rate : 0)
            .voiced(by: VoiceProsody.measure(samples, rate: rate))
    }

    /// The system voice, which gives no audio ahead: the spelling's estimate at its pace.
    public init(systemVoice text: String, lettersPerSecond: Double = SpeechPlanner.systemLettersPerSecond) {
        self.text = text
        plan = SpeechPlanner.systemVoice(text: text, start: 0, lettersPerSecond: lettersPerSecond)
    }

    /// The plan with its audio starting at `t` on the director's clock.
    public func starting(at t: TimeInterval) -> SpeechPlan { plan.moved(to: t) }
}

/// A line as her drawn figure plays it.
struct DrawnSpeech: Sendable, Equatable {
    /// A reply this short, or its first words, brings no clip.
    static let shortReply: TimeInterval = 4
    /// Lines closer together than this are one reply (it plays sentence by sentence).
    static let sameReply: TimeInterval = 1.5
    /// She is at rest this long between one clip's end and the next one's start.
    static let rest: ClosedRange<Double> = 2.2...4.2
    /// A clip may end this long after her voice, no more.
    static let tail: TimeInterval = 0.8
    /// The strongest stress within this long of the first one she could make takes the clip.
    static let choice: TimeInterval = 2.2
    /// A clip whose start was missed by more than this (the screen was away) does not play: its stroke would be late.
    static let late: TimeInterval = 0.15
    /// Hundredths of the face's width her head moves down, and sideways, for a degree of the 3D head's nod and turn.
    static let nodShare = 1.25
    static let turnShare = 0.22
    /// Her lean on the strongest stress: this many of the listening lean, her shoulders turned this many degrees.
    static let leanSize = 1.6
    static let leanRoll = 0.9

    struct Clip: Sendable, Equatable {
        var name: BodyClipName
        var start: TimeInterval
        var length: TimeInterval
        /// When its stroke falls: a stressed syllable.
        var stroke: TimeInterval
        var end: TimeInterval { start + length }
    }

    /// A move of her standing body on the start of a phrase: where her weight goes (-1...1), and how far her shoulders turn after
    /// her head (degrees). Every pack's body can do it.
    struct Move: Sendable, Equatable {
        var at: TimeInterval
        var weight: Double
        var roll: Double
    }

    /// From one move to the next: long enough to land and stand in it, short enough that she never stands stiff.
    static let moveEvery: ClosedRange<Double> = 2.4...4.3
    /// A move starts this long before its phrase, so it lands on its first words.
    static let moveAhead: TimeInterval = 0.12
    /// The least her hips or her neck travel in one, body units (she is about 400 tall).
    static let moveLeast = 5.0
    /// She looks up this long before her voice, if she was told that early, and is back at you as it starts.
    static let lookUpBefore: TimeInterval = 1.5

    private var random: AliveRandom
    private(set) var moves: [Move] = []
    /// The last move planned, and the last one she made: the next one leaves from there.
    private var stance = Move(at: -.infinity, weight: 0, roll: 0)
    private var made = Move(at: -.infinity, weight: 0, roll: 0)
    private var lastCross = true
    private var up: VoicePerformance.Bump?
    private(set) var performance: VoicePerformance
    private(set) var plan: SpeechPlan?
    private(set) var clips: [Clip] = []
    private(set) var lean: VoicePerformance.Bump?
    private var leanSide = 1.0
    /// Leans of the lines before that still ease away, each to its own side.
    private var leaving: [Leaving] = []
    private struct Leaving: Sendable, Equatable {
        var lean: VoicePerformance.Bump
        var side: Double
    }
    private(set) var wide: [ClosedRange<TimeInterval>] = []
    /// Where she takes a breath in.
    private(set) var breaths: [TimeInterval] = []
    /// The words her head goes with, still to come (HeadWords).
    private(set) var headWords: [HeadWord] = []
    /// Her head starts this long before the word, so the nod is at its lowest on it.
    static let headWordAhead: TimeInterval = 0.12
    /// How long this reply's voice was before the line, and when that ended.
    private var saidBefore: TimeInterval = 0
    private var lastEnd: TimeInterval = -.infinity

    init(seed: UInt64) {
        random = AliveRandom(seed: seed ^ 0xD4A3)
        performance = VoicePerformance(seed: seed ^ 0xD4A3)
    }

    /// Takes a line at `now`. `last`: the clip she played last, and `free`: when she is at rest after it.
    mutating func set(_ plan: SpeechPlan, now: TimeInterval, timings: [BodyClipName: ClipTiming], face: SpeechFace,
                      last: BodyClipName?, free: TimeInterval) {
        saidBefore = plan.start - lastEnd <= Self.sameReply ? saidBefore : 0
        self.plan = plan
        performance.set(plan, now: now, busy: [])
        performance.thinDips(VoicePerformance.phrases(of: plan), after: now)
        letLeanGo(at: now)
        let leanSize = random.uniform(0.75...1)
        leanSide = random.unit() < 0.5 ? -1 : 1
        // In before she speaks, when she was told ahead; then at the pauses (BreathCycle keeps their number down).
        breaths = (plan.start - now > 0.1 ? [max(now, plan.start - SpokenLine.headStart)] : []) + performance.pauses.filter { $0 > now }
        headWords = plan.isSad ? [] : plan.headWords.filter { $0.at > now }
        planEyes(plan, now: now, face: face)
        planClips(plan, now: now, timings: timings, last: last, free: free)
        planMoves(plan, now: now)
        // The look up is for the first line of a reply: the next ones go straight on.
        let lead = min(Self.lookUpBefore, plan.start - now)
        up = saidBefore == 0 && !plan.isSad && lead > 0.3
            ? VoicePerformance.Bump(at: plan.start - lead * 0.55, rise: lead * 0.4, hold: lead * 0.2, fall: lead * 0.35 + 0.15, size: 1) : nil
        // She leans in on the strongest stress, unhurried: a turn of her shoulders may fall on it too. A clip's picture leans with her.
        let rise = 0.65, hold = 0.25, fall = 0.8
        let clear = performance.accents.filter { $0.time > now + rise }
        lean = plan.isSad ? nil : clear.max { $0.strength < $1.strength }.map {
            VoicePerformance.Bump(at: $0.time, rise: rise, hold: hold, fall: fall, size: leanSize)
        }
        saidBefore += plan.end - plan.start
        lastEnd = plan.end
    }

    /// She stops mid-line: what shows eases away; a clip that plays is left to end.
    mutating func stop(at t: TimeInterval) {
        guard plan != nil else { return }
        performance.stop(at: t)
        letLeanGo(at: t)
        plan = plan.map { p in var p = p; p.end = min(p.end, max(t, p.start)); return p }
        clips = []
        moves = []
        up = nil
        wide = []
        breaths = []
        headWords = []
        lastEnd = min(lastEnd, t)
    }

    /// The lean she is in eases away from where it is, whatever comes next.
    private mutating func letLeanGo(at t: TimeInterval) {
        leaving.removeAll { $0.lean.end <= t }
        if let l = lean?.ending(at: t, over: 0.5) { leaving.append(Leaving(lean: l, side: leanSide)) }
        lean = nil
    }

    /// The audio starts later (or sooner) than she was told: everything still to come moves with it.
    mutating func move(by d: TimeInterval) {
        guard let p = plan else { return }
        plan = p.moved(to: p.start + d)
        performance.move(by: d)
        lean?.at += d
        up?.at += d
        moves = moves.map { var m = $0; m.at += d; return m }
        clips = clips.map { var c = $0; c.start += d; c.stroke += d; return c }
        wide = wide.map { $0.lowerBound + d...$0.upperBound + d }
        breaths = breaths.map { $0 + d }
        headWords = headWords.map { HeadWord(at: $0.at + d, reason: $0.reason) }
        lastEnd += d
    }

    /// Nothing of the line is left (a care turn); a lean she was in eases away.
    mutating func drop(at t: TimeInterval) {
        guard plan != nil else { return }
        stop(at: t)
        plan = nil
    }

    /// Her standing body goes with the line: now her weight to the other leg, now a turn of her shoulders, each on the start
    /// of a phrase, never two alike apart by the same time. None in a sad line.
    private mutating func planMoves(_ plan: SpeechPlan, now: TimeInterval) {
        // What an older line had still to come never happened; past its end her shoulders came back.
        stance = made
        if now >= lastEnd { stance.roll = 0 }
        moves = []
        guard !plan.isSad else { return }
        let starts = VoicePerformance.phrases(of: plan).map { $0.start - Self.moveAhead }
        let stresses = plan.stresses.map { $0 - Self.moveAhead }
        let soonest = max(now, plan.start - Self.moveAhead)
        var first = soonest - stance.at > Self.moveEvery.upperBound
        while true {
            let from = max(soonest, stance.at + Self.moveEvery.lowerBound), to = first ? from + 1.2 : max(from, stance.at + Self.moveEvery.upperBound)
            // On a phrase's start; in a long phrase on a stress; else when it is time.
            func pick(_ times: [TimeInterval]) -> TimeInterval? {
                let near = times.filter { $0 >= from - 1e-6 && $0 <= to }
                return near.isEmpty ? nil : near[min(near.count - 1, Int(random.unit() * Double(near.count)))]
            }
            let at = pick(starts) ?? pick(stresses) ?? to
            first = false
            guard at < plan.end - 0.3 else { return }
            let soft = plan.meaning(at: at + Self.moveAhead) == .soft
            moves.append(next(at: at, soft: soft))
        }
    }

    private mutating func next(at t: TimeInterval, soft: Bool) -> Move {
        let was = stance
        let side = was.weight == 0 ? (random.unit() < 0.5 ? -1.0 : 1) : (was.weight < 0 ? -1.0 : 1)
        // Three in a row are never of one kind.
        let cross = lastCross ? random.unit() < 0.35 : random.unit() < 0.7
        var m = Move(at: t, weight: 0, roll: 0)
        if cross {
            m.weight = -side * random.uniform(0.35...0.7)
            m.roll = -side * random.uniform(0.2...0.9)
        } else {
            m.weight = side * random.uniform(0.15...0.4)
            m.roll = (was.roll == 0 ? side : was.roll < 0 ? 1 : -1) * random.uniform(1.2...2.1)
        }
        if soft { m.roll *= 0.6 }
        // Too small to be seen, it becomes a whole step onto the other leg.
        if Self.travel(was, m) < Self.moveLeast { (m.weight, m.roll) = (was.weight <= 0 ? 0.6 : -0.6, was.roll <= 0 ? 0.8 : -0.8) }
        lastCross = (m.weight < 0) != (was.weight < 0)
        stance = m
        return m
    }

    /// How far a move carries her hips or her neck, whichever more (body units).
    static func travel(_ a: Move, _ b: Move) -> Double {
        let hips = BodyLife.hipShift * (b.weight - a.weight)
        let tilt = (BodyLife.torsoLean * (b.weight - a.weight) + b.roll - a.roll) * .pi / 180
        return max(abs(hips), abs(BodySkeleton.waistFollows * hips + tilt * (BodySkeleton.waist.y - BodySkeleton.neck.y)))
    }

    /// The move that starts now, if one does (one long missed is forgotten).
    mutating func moveDue(at t: TimeInterval) -> Move? {
        let due = moves.last { $0.at <= t }
        moves.removeAll { $0.at <= t }
        guard let due, t - due.at < 0.5 else { return nil }
        made = due
        return due
    }

    /// The word her head goes with now, if there is one (one long missed is forgotten).
    mutating func headWordDue(at t: TimeInterval) -> MoveReason? {
        let due = headWords.last { $0.at - Self.headWordAhead <= t }
        headWords.removeAll { $0.at - Self.headWordAhead <= t }
        return due.flatMap { t - ($0.at - Self.headWordAhead) < 0.3 ? $0.reason : nil }
    }

    /// How far she looks up before she speaks, 0...1.
    func lookUp(at t: TimeInterval) -> Double { up?.value(t) ?? 0 }

    private mutating func planEyes(_ plan: SpeechPlan, now: TimeInterval, face: SpeechFace) {
        wide = []
        guard face.wideEyes, !plan.isSad else { return }
        for s in plan.sentences where s.end > now {
            if s.meaning == .goodNews, let a = performance.accents.filter({ $0.time > now && $0.time >= s.start - 0.05 && $0.time < s.end })
                .max(by: { $0.strength < $1.strength }) {
                wide.append(a.time - 0.08...a.time + random.uniform(0.45...0.7))
            } else if s.meaning == .question, !face.raisedBrows, s.end - s.start > 0.6 {
                wide.append(s.end - random.uniform(0.4...0.55)...s.end + 0.2)
            }
        }
    }

    private mutating func planClips(_ plan: SpeechPlan, now: TimeInterval, timings: [BodyClipName: ClipTiming],
                                    last: BodyClipName?, free: TimeInterval) {
        clips = []
        // A pack without talking clips: what it has stands in for them in a sentence that says nothing special.
        let any = BodyClipName.talking.contains { timings[$0] != nil } ? BodyClipName.talking : BodyClipName.insteadOfTalking
        let talking = BodyClipName.talking + [.laugh, .shrug, .chin, .chest, .clasped, .hips]
        guard !plan.isSad, saidBefore + plan.end - plan.start >= Self.shortReply, talking.contains(where: { timings[$0] != nil }) else { return }
        var last = last
        // The first words of a reply go by with her at rest.
        var from = max(now + BodyLife.settleTime, free, plan.start - SpokenLine.headStart + (saidBefore > 0 ? 0 : random.uniform(0...0.8)))
        while true {
            // Each accent she could still reach, with the clips that would land on it and be over in time.
            var able: [(accent: VoicePerformance.Accent, names: [(BodyClipName, Double)])] = []
            for a in performance.accents where a.strength > 0.4 {
                let meaning = plan.meaning(at: a.time)
                guard !meaning.clips.isEmpty else { continue }
                let names = talking.compactMap { n -> (BodyClipName, Double)? in
                    guard n != last, let c = timings[n], c.length > 0 else { return nil }
                    let start = a.time - c.stroke
                    guard start >= from, start + c.length <= plan.end + Self.tail else { return nil }
                    // The meaning leans the draw; a gesture with a meaning of its own plays only where it belongs.
                    if meaning.clips.contains(n) { return (n, meaning == .plain ? 1 : 4) }
                    return any.contains(n) && (BodyClipName.talking.contains(n) || meaning == .plain || meaning == .list) ? (n, 1) : nil
                }
                // A clip runs into no sentence she says softly.
                .filter { n, _ in
                    let c = timings[n].map { a.time - $0.stroke...a.time - $0.stroke + $0.length }
                    return !plan.sentences.contains { s in s.meaning == .soft && (c?.overlaps(s.start...max(s.start, s.end)) ?? false) }
                }
                if !names.isEmpty { able.append((a, names)) }
                if let first = able.first, a.time > first.accent.time + Self.choice { able.removeAll { $0.accent.time > first.accent.time + Self.choice }; break }
            }
            guard let best = able.max(by: { $0.accent.strength < $1.accent.strength }) else { return }
            var u = random.unit() * best.names.reduce(0) { $0 + $1.1 }
            let name = best.names.first { u -= $0.1; return u < 0 }?.0 ?? best.names[0].0
            guard let c = timings[name] else { return }
            let clip = Clip(name: name, start: best.accent.time - c.stroke, length: c.length, stroke: best.accent.time)
            clips.append(clip)
            last = name
            from = clip.end + random.uniform(Self.rest)
        }
    }

    // MARK: Reading a frame

    /// She is in the line, or easing out of it.
    func plays(at t: TimeInterval) -> Bool { plan.map { t < $0.end + 1.2 } ?? false }

    /// The turn, shift and dip of her head (degrees, hundredths of the face's width).
    func head(at t: TimeInterval) -> (roll: Double, x: Double, y: Double) {
        let p = performance.bodyPose(at: t)
        let neck = p[.neck], head = p[.head]
        // The 3D chin comes up as the chest leans in; a drawing has no such lean to make up for.
        let pitch = neck.pitch + head.pitch + 2 * p[.spine].pitch / 1.2
        return (neck.roll + head.roll, Self.turnShare * (neck.yaw + head.yaw), Self.nodShare * pitch)
    }

    /// Her lean: how far in (in listening leans) and her shoulders' turn, degrees.
    func leaning(at t: TimeInterval) -> (leanIn: Double, roll: Double) {
        var (size, turn) = (lean?.value(t) ?? 0, leanSide * (lean?.value(t) ?? 0))
        for l in leaving {
            let v = l.lean.value(t)
            size += v
            turn += l.side * v
        }
        return (Self.leanSize * size, Self.leanRoll * turn)
    }

    /// How solid her raised brows are drawn, 0...1: they come and go quickly, so the drawing never shows two pairs long.
    func brow(at t: TimeInterval) -> Double {
        guard plan?.isSad == false else { return 0 }
        return performance.drawnBrow(at: t)
    }

    func wideEyes(at t: TimeInterval) -> Bool { wide.contains { $0.contains(t) } }

    /// The blinks and breaths that fell due since the last call (one long missed is forgotten).
    mutating func blinksDue(at t: TimeInterval) -> [TimeInterval] { performance.blinksDue(at: t).filter { t - $0 < 0.3 } }

    mutating func breathDue(at t: TimeInterval) -> Bool {
        let due = breaths.filter { $0 <= t }
        breaths.removeAll { $0 <= t }
        return due.contains { t - $0 < 0.3 }
    }

    /// The clip that starts within `ahead`, if there is one: she eases into its stance first.
    mutating func clipDue(at t: TimeInterval, ahead: TimeInterval = 0) -> Clip? {
        let due = clips.last { $0.start - ahead <= t }
        clips.removeAll { $0.start - ahead <= t }
        return due.flatMap { t - $0.start <= Self.late ? $0 : nil }
    }
}

extension SpeechPlan {
    /// A sad line: she is still in it (LineMeaning.sad, or her mind's own sad face).
    public var isSad: Bool { face == .sad || sentences.contains { $0.meaning == .sad } }

    /// What the sentence at `t` does.
    public func meaning(at t: TimeInterval) -> LineMeaning { (sentences.last { $0.start <= t + 0.02 } ?? sentences.first)?.meaning ?? .plain }
}

extension AliveManifest {
    /// When each of the pack's clips has its stroke, for the talking clips (DrawnSpeech). A clip with its own head is
    /// left out: no mouth of hers would move on it.
    public var clipTimings: [BodyClipName: ClipTiming] {
        var out: [BodyClipName: ClipTiming] = [:]
        for c in clips ?? [] where !c.ownHead { if let n = BodyClipName(rawValue: c.name) { out[n] = c.timing } }
        return out
    }

    /// Her whole figure's, for a view that plays the pack's clips; a view that does not takes the face alone.
    public var speechArt: SpeechArt { SpeechArt(clips: clipTimings, face: speechFace) }

    /// The talking clips this pack does not draw yet, in the order they are wanted: she speaks with her standing body and the
    /// clips she has, and gains each of these as a pack brings it. Nothing asks for them.
    public var missingTalkingClips: [BodyClipName] {
        [.talkRight, .talkLeft, .talkBoth, .laugh, .chin, .shrug, .chest, .clasped].filter { clipTimings[$0] == nil }
    }

    /// Whether the pack draws raised brows and wide eyes.
    public var speechFace: SpeechFace {
        SpeechFace(raisedBrows: brows(.focused) != nil, wideEyes: layers["eyes"]?.states["surprised"]?.file != nil)
    }
}
