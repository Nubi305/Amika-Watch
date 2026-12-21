import Foundation

// A second look (docs/briefs/buddies.md, D-27805): the person may pick one of eleven original plush buddies to show
// instead of Amika's own look. Only the look changes: her name, voice, memory and personality stay hers.
//
// Plain values, tested on Linux: the catalog (names and what VoiceOver says), the person's choice as it is stored and
// synced, the moods and which picture each falls back to, the mood chosen from her state, and how a buddy moves
// (breathing squash-and-stretch, a gentle bob, a blink, her mouth with her voice). The SwiftUI player in
// Shared/BuddyFace.swift only reads a BuddyFrame. Every function takes its clock: nothing here reads the real time.

/// The pictures a buddy can have, as the lead draws them (ArtSource/buddies/<buddy>/<mood>.png, art/buddies.py MOODS:
/// the same names in the same order). `blink` (eyes closed) and `talk` (mouth open) are frames, not moods.
public enum BuddyMood: String, CaseIterable, Sendable, Codable {
    case neutral, happy, sleepy, excited, listening, thinking, caring, blink, talk

    /// The moods that must never show beside the crisis card or in care.
    public var isPlayful: Bool { self == .happy || self == .excited }

    /// What shows when this picture is not drawn yet. nil: the mood's own picture stays (blink and talk: nothing
    /// changes) or, for neutral, nothing is left to fall back to.
    var fallback: BuddyMood? {
        switch self {
        case .neutral, .blink, .talk: nil
        case .excited: .happy
        case .happy, .sleepy, .listening, .thinking, .caring: .neutral
        }
    }
}

/// One buddy: its file name stem, its name and what VoiceOver says about it.
public struct Buddy: Sendable, Equatable, Hashable, Identifiable {
    /// The art's folder and file stem (ArtSource/buddies/<id>, Buddies/<id>_<mood>.webp).
    public let id: String
    public let name: String
    /// What it is, for the picker's tile and the face's label ("seal", "star bunny-cat").
    public let kind: String
    /// A short description for VoiceOver.
    public let about: String

    public init(id: String, name: String, kind: String, about: String) {
        self.id = id
        self.name = name
        self.kind = kind
        self.about = about
    }

    /// The bundled picture's resource name for a mood, without its extension.
    public func file(_ mood: BuddyMood) -> String { "\(id)_\(mood.rawValue)" }

    /// The picker's tile and VoiceOver: "Mochi, a pale blue seal with a heart-shaped nose".
    public var spoken: String { "\(name), \(about)" }
}

public enum BuddyCatalog {
    /// The folder the pictures are in, in each bundle (project.yml), and their extension.
    public static let folder = "Buddies"
    public static let fileExtension = "webp"

    /// The lead's eleven, in the picker's order. The ids are ArtSource/buddies' folders (art/test_buddies.py and
    /// BuddiesTests hold the two to each other).
    public static let all: [Buddy] = [
        Buddy(id: "cloud", name: "Puff", kind: "cloud buddy",
              about: "a round mint buddy with a little white cloud on its head"),
        Buddy(id: "seal", name: "Mochi", kind: "seal", about: "a pale blue seal with a heart-shaped nose"),
        Buddy(id: "chick", name: "Pip", kind: "chick", about: "a yellow chick with a pink bow"),
        Buddy(id: "axolotl", name: "Lulu", kind: "axolotl", about: "a pink axolotl with frilly coral gills"),
        Buddy(id: "fox", name: "Maple", kind: "fox", about: "a fluffy brown fox with a big bushy tail"),
        Buddy(id: "jelly", name: "Bloop", kind: "jellyfish", about: "a lilac jellyfish with pastel tentacles"),
        Buddy(id: "dragon", name: "Ember", kind: "dragon", about: "a teal baby dragon with tiny wings"),
        Buddy(id: "snow", name: "Flurry", kind: "snow buddy", about: "a snowy white buddy in a warm red scarf"),
        Buddy(id: "turtle", name: "Shelly", kind: "turtle", about: "a mint turtle with a patterned shell"),
        Buddy(id: "starbun", name: "Twinkle", kind: "star bunny-cat",
              about: "a coral bunny-cat holding a star, with a star on its forehead"),
        Buddy(id: "moon", name: "Luna", kind: "moon bear", about: "a lilac bear with a crescent moon on its head"),
    ]

    public static func buddy(id: String) -> Buddy? { all.first { $0.id == id } }
}

/// Her look, as the person chose it in Settings > Her look. Amika's own look is the default.
public enum HerLook: Sendable, Equatable, Hashable {
    case amika
    case buddy(Buddy)

    /// Where the choice is kept: the App Group's defaults (PetStore.shared), so the widgets and the complication see
    /// it; the Watch app writes what the iPhone sends into its own group's defaults; the Mac keeps its own.
    public static let defaultsKey = "amika.look.buddy"

    /// "" is Amika; a buddy's id is that buddy; anything else (a buddy a later build removed) is Amika.
    public init(stored: String?) {
        if let stored, let buddy = BuddyCatalog.buddy(id: stored) { self = .buddy(buddy) } else { self = .amika }
    }

    public var stored: String {
        switch self {
        case .amika: ""
        case .buddy(let buddy): buddy.id
        }
    }

    public var buddy: Buddy? {
        if case .buddy(let buddy) = self { return buddy }
        return nil
    }

    /// The face's VoiceOver label: her state as always, and which buddy she looks like. Her name stays hers.
    public func spokenLabel(_ state: PetState) -> String {
        guard let buddy else { return state.spokenLabel }
        return "\(state.spokenLabel), looking like \(buddy.name) the \(buddy.kind)"
    }
}

/// Settings > Her look: the words on screen.
public enum HerLookText {
    public static let title = "Her look"
    public static let amika = "Amika"
    public static let aBuddy = "A buddy"
    public static let footer = "A buddy changes only how she looks: her name, voice and memory stay hers."
    public static let chosen = "Chosen"
}

/// Which pictures a buddy has: the lead adds moods over time, and every missing one falls back (BuddyMood.fallback).
public enum BuddyPictures {
    /// The picture to draw for `mood`, given what is bundled. `base`: what a frame (blink, talk) that is not drawn
    /// shows instead, the mood it was drawn over. nil only when the buddy has no neutral picture at all.
    public static func resolve(_ mood: BuddyMood, base: BuddyMood = .neutral, has: (BuddyMood) -> Bool) -> BuddyMood? {
        var next: BuddyMood? = mood
        while let candidate = next {
            if has(candidate) { return candidate }
            next = candidate.fallback
        }
        if mood == .blink || mood == .talk { return resolve(base, has: has) }
        return nil
    }
}

/// When the buddy must be still and calm, and why.
public struct BuddyConditions: Sendable, Equatable {
    public var reduceMotion: Bool
    /// The Watch's Always On (and any dimmed screen): the still neutral picture, dimmed (R-016).
    public var luminanceReduced: Bool
    public var lowPower: Bool
    /// The crisis card is up, or she is in care: caring or neutral, still and calm (docs/briefs/buddies.md step 4).
    public var care: Bool
    /// Widgets and complications: WidgetKit draws still frames.
    public var stillFrame: Bool
    /// Idle animation: Still (BuddyIdle): no breath, bob, blink or beat; her mouth still moves with her voice.
    public var idleStill: Bool

    public init(reduceMotion: Bool = false, luminanceReduced: Bool = false, lowPower: Bool = false, care: Bool = false,
                stillFrame: Bool = false, idleStill: Bool = false) {
        self.reduceMotion = reduceMotion
        self.luminanceReduced = luminanceReduced
        self.lowPower = lowPower
        self.care = care
        self.stillFrame = stillFrame
        self.idleStill = idleStill
    }

    /// Nothing moves: no breath, no bob, no blink, no mouth.
    public var still: Bool { reduceMotion || luminanceReduced || lowPower || stillFrame }
}

/// Her voice, as the buddy's mouth sees it.
public enum BuddyVoice: Sendable, Equatable {
    case silent
    /// The mouth's openness now, 0...1, from the mouth timing the app already has (VoiceMouth, LipSync).
    case open(Double)
    /// She is speaking and nothing says how: the mouth alternates gently (as her drawn face flaps).
    case untimed
}

/// One frame of a buddy, for the player.
public struct BuddyFrame: Sendable, Equatable {
    /// The mood the state asks for (before any fallback).
    public var mood: BuddyMood
    /// What to draw now: the mood, or a blink or talk frame over it (before the art's fallback: BuddyPictures).
    public var picture: BuddyMood
    /// Squash-and-stretch about the bottom centre: wider as it squashes, taller as it stretches.
    public var scaleX: Double
    public var scaleY: Double
    /// Up and down, in fractions of the buddy's height; negative is up.
    public var bobY: Double
    /// Always On: drawn dimmed.
    public var dimmed: Bool
    /// True when nothing moves: the player can stop its timeline.
    public var still: Bool
    /// Sideways, in fractions of the buddy's size; positive is right (an idle beat: BuddyBeats.swift).
    public var offsetX: Double = 0
    /// Degrees, clockwise on screen, about the bottom centre (an idle beat).
    public var rotation: Double = 0
}

public enum BuddyMotion {
    /// One breath, in seconds, and how far it stretches (3 %, as her own breath: spec 19.1).
    public static let breathPeriod: TimeInterval = 3.6
    public static let breathStretch = 0.03
    /// A blink: one in each `blinkCell` seconds, at a place in the cell set by the seed, `blinkLength` long.
    public static let blinkCell: TimeInterval = 4.5
    public static let blinkLength: TimeInterval = 0.15
    /// Her mouth: open past this shows the talk picture; untimed speech alternates every `flap` seconds.
    public static let talkOpenAt = 0.3
    public static let flap: TimeInterval = 0.18
    /// Always On's dimming (the player draws the picture at this opacity).
    public static let dimmedOpacity = 0.55

    /// The bob for a mood: (period in seconds, height in fractions of the buddy). Calm moods sit still.
    public static func bob(_ mood: BuddyMood) -> (period: TimeInterval, height: Double) {
        switch mood {
        case .excited: (0.9, 0.05)
        case .happy: (1.6, 0.03)
        case .neutral, .listening, .blink, .talk: (2.6, 0.015)
        case .thinking: (3.2, 0.01)
        case .sleepy, .caring: (0, 0)
        }
    }

    /// The breath for a mood: slower when sleepy.
    public static func breath(_ mood: BuddyMood) -> TimeInterval { mood == .sleepy ? 5.2 : breathPeriod }

    /// True while a blink is under way at `t`. One blink in every cell, at a place the seed and the cell decide
    /// (an LCG step: the same seed and time always blink alike).
    public static func blinking(at t: TimeInterval, seed: UInt64 = 0) -> Bool {
        guard t.isFinite else { return false }
        let cell = (t / blinkCell).rounded(.down)
        let golden: UInt64 = 0x9E37_79B9_7F4A_7C15
        let multiplier: UInt64 = 6_364_136_223_846_793_005
        let increment: UInt64 = 1_442_695_040_888_963_407
        let unit: UInt64 = 1 << 53
        var x = seed &+ UInt64(bitPattern: Int64(cell)) &* golden
        x = x &* multiplier &+ increment
        let place = Double(x >> 11) / Double(unit) * (blinkCell - blinkLength)
        let within = t - cell * blinkCell
        return within >= place && within < place + blinkLength
    }

    /// The frame at `t` (seconds on the caller's clock) for `mood`, with the idle `beat` playing (BuddyBeatPlanner),
    /// if any. A beat never shows in care, as a still, or while she speaks.
    public static func frame(at t: TimeInterval, mood: BuddyMood, voice: BuddyVoice = .silent,
                             conditions: BuddyConditions = BuddyConditions(), seed: UInt64 = 0,
                             beat: BuddyBeatNow? = nil) -> BuddyFrame {
        // Always On: the still neutral picture, dimmed (R-016), whatever she is doing.
        if conditions.luminanceReduced {
            return BuddyFrame(mood: .neutral, picture: .neutral, scaleX: 1, scaleY: 1, bobY: 0, dimmed: true, still: true)
        }
        // Care: never a playful mood (the chooser gives caring; this holds even if a caller does not).
        let mood: BuddyMood = conditions.care && (mood.isPlayful || mood == .blink || mood == .talk) ? .caring : mood
        if conditions.still {
            return BuddyFrame(mood: mood, picture: mood, scaleX: 1, scaleY: 1, bobY: 0, dimmed: false, still: true)
        }
        if conditions.care {
            // Still and calm: no breath, no bob, no mouth; only a slow natural blink.
            let picture: BuddyMood = blinking(at: t, seed: seed) ? .blink : mood
            return BuddyFrame(mood: mood, picture: picture, scaleX: 1, scaleY: 1, bobY: 0, dimmed: false, still: false)
        }
        if conditions.idleStill {
            // The person chose Still: only her mouth moves, and only while she speaks.
            let talking: Bool = switch voice {
            case .open(let open): open >= talkOpenAt
            case .untimed: Int64((t / flap).rounded(.down)) % 2 == 0
            case .silent: false
            }
            return BuddyFrame(mood: mood, picture: talking ? .talk : mood, scaleX: 1, scaleY: 1, bobY: 0, dimmed: false,
                              still: voice == .silent)
        }
        let breathPhase = sin(2 * .pi * t / breath(mood))
        let stretch = breathStretch * (mood == .sleepy ? 0.6 : 1) * breathPhase
        let (period, height) = bob(mood)
        // A bob that only rises: |sin| lifts and lands, as a plush hop does.
        let bobY = period > 0 ? -height * abs(sin(.pi * t / period)) : 0
        var picture = mood
        var pose = BuddyBeatPose()
        switch voice {
        case .open(let open) where open >= talkOpenAt: picture = .talk
        case .untimed where Int64((t / flap).rounded(.down)) % 2 == 0: picture = .talk  // Int64: the Watch's Int is 32 bits
        case .open, .untimed: if blinking(at: t, seed: seed) { picture = .blink }
        case .silent:
            if let beat { pose = beat.beat.pose(beat.progress) }
            if let shown = pose.picture { picture = shown } else if blinking(at: t, seed: seed) { picture = .blink }
        }
        return BuddyFrame(mood: mood, picture: picture, scaleX: (1 - stretch * 0.6) * pose.scaleX,
                          scaleY: (1 + stretch) * pose.scaleY, bobY: bobY + pose.offsetY, dimmed: false, still: false,
                          offsetX: pose.offsetX, rotation: pose.rotation)
    }

    /// A still for widgets and complications: the mood's picture, no motion.
    public static func still(_ mood: BuddyMood, care: Bool = false) -> BuddyFrame {
        frame(at: 0, mood: mood, conditions: BuddyConditions(care: care, stillFrame: true))
    }
}

/// The buddy's mood, from her state (docs/briefs/buddies.md step 3).
public enum BuddyMoods {
    /// Good news shows as excited this long, then as happy.
    public static let excitedFor: TimeInterval = 2.5
    /// Night, for the sleepy look when she is idle: from 22:00 to 06:00.
    public static let nightStarts = 22.0
    public static let nightEnds = 6.0

    /// - care: the crisis card is up or she is in care. Caring, always: never playful beside the card.
    /// - quietHours: the person's quiet hours hold now.
    /// - hour: the local hour, 0..<24; nil, no time-of-day behaviour.
    /// - inState: how long she has been in `state` (excited, then happy, on good news).
    public static func mood(for state: PetState, care: Bool, quietHours: Bool = false, hour: Double? = nil,
                            inState: TimeInterval = .infinity) -> BuddyMood {
        if care { return .caring }
        switch state {
        case .listening, .listeningForWakeWord, .waitingForYou: return .listening
        case .thinking, .working: return .thinking
        case .talking: return .neutral
        case .happy: return inState < excitedFor ? .excited : .happy
        case .sad: return .caring
        case .sleeping: return .sleepy
        case .idle:
            if quietHours { return .sleepy }
            if let hour, hour >= nightStarts || hour < nightEnds { return .sleepy }
            return .neutral
        }
    }
}
