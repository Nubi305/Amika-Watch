import AmikaCore
import Foundation

/// Her motion as AmikaCore makes it, 30 frames a second, for tools/live3d/motion_judge.py: every formula clip on its own,
/// and MotionDirector's whole output (the clip with its layers) idle, thinking and talking. Made-up times and fixed
/// seeds, so a dump is the same every run (R-024).
enum MotionDump {
    struct Track: Encodable {
        var name: String
        /// Each frame: 22 bones x (pitch, yaw, roll) in degrees, then the hips' offset in metres.
        var frames: [[Double]]
        /// Each frame: her left fingers' curl, together and point, then her right's.
        var fingers: [[Double]] = []
        /// Each frame's expression weights, by MotionExpression.
        var face: [[Double]] = []
        /// The base idle, variant or gesture named by the trace, each frame.
        var playing: [String]
    }

    static let fps = 30.0

    /// The legs the judge walks down: the made-up humanoid's (make_test_humanoid.py), so what it reads off the feet is
    /// her motion and not a difference between two bodies.
    static let body = MotionBody(
        left: .init(thigh: MotionOffset(x: 0.08, y: -0.04), knee: MotionOffset(y: -0.36), ankle: MotionOffset(y: -0.38)),
        right: .init(thigh: MotionOffset(x: -0.08, y: -0.04), knee: MotionOffset(y: -0.36), ankle: MotionOffset(y: -0.38)))
        ?? .standard

    static func row(_ p: MotionPose) -> [Double] {
        (p.angles.flatMap { [$0.pitch, $0.yaw, $0.roll] } + [p.hipsOffset.x, p.hipsOffset.y, p.hipsOffset.z])
            .map { ($0 * 100_000).rounded() / 100_000 }
    }

    static func hands(_ p: MotionPose) -> [Double] {
        [p.leftFingers, p.rightFingers].flatMap { [$0.curl, $0.together, $0.point] }.map { ($0 * 1000).rounded() / 1000 }
    }

    static func clip(_ clip: MotionClip) -> Track {
        let frames = Int((clip.length > 0 ? clip.length : 5) * fps)
        return Track(name: "clip/" + clip.name, frames: (0...frames).map { row(clip.pose(at: Double($0) / fps)) },
                     fingers: (0...frames).map { hands(clip.pose(at: Double($0) / fps)) },
                     playing: Array(repeating: clip.name, count: frames + 1))
    }

    static func run(_ name: String, state: PetState, seconds: Double, seed: UInt64, plan: SpeechPlan? = nil,
                    body: MotionBody = body, loudness: ((Double) -> Double?)? = nil) -> Track {
        var director = MotionDirector(seed: seed, start: 0)
        director.body = body
        var told = plan == nil
        var track = Track(name: name, frames: [], playing: [])
        for i in 0...Int(seconds * fps) {
            let t = Double(i) / fps
            // The app tells her as the sound starts; the plan of a made-up turn starts at 0.
            if !told, let plan, t >= plan.start - 1e-6 { told = true; director.speak(plan, now: t) }
            // Her line's loudness as the stage hears it, or a made-up voice: syllables at about 4 a second, its pitch wandering.
            let voice = loudness.map { $0(t).map { MotionVoice(loudness: $0) } } ?? plan.map { _ in
                MotionVoice(loudness: 0.55 + 0.35 * sin(t * 2 * .pi * 3.9) * sin(t * 0.9), pitch: 0.6 * sin(t * 1.7) * sin(t * 0.43))
            }
            let f = director.frame(at: t, input: MotionInput(state: state, voice: voice))
            track.frames.append(row(f.pose))
            track.fingers.append(hands(f.pose))
            track.face.append(f.expressions.map { ($0 * 1000).rounded() / 1000 })
            track.playing.append(f.trace.gesture ?? f.trace.variant ?? f.trace.baseClip)
        }
        return track
    }

    /// A made-up turn of speech: a stress every 0.6-0.9 s.
    static func plan(seconds: Double, gestures: [GestureCue]) -> SpeechPlan {
        var stresses: [Double] = [], t = 0.5
        while t < seconds {
            stresses.append(t)
            t += 0.6 + 0.03 * Double((stresses.count * 7) % 11)
        }
        return SpeechPlan(start: 0, end: seconds, stresses: stresses, gestures: gestures)
    }

    /// Microseconds a frame over ten minutes at 60 a second, for each seed the best of three goes (what else the machine
    /// is doing only ever adds), and the first and last minute of the first seed's.
    static func timed() -> String {
        func go(_ seed: UInt64) -> [Double] {
            var director = MotionDirector(seed: seed, start: 0), minutes: [Double] = []
            for minute in 0..<10 {
                let began = ContinuousClock.now
                for i in 0..<3600 {
                    let t = Double(minute * 60) + Double(i) / 60
                    if director.frame(at: t, input: MotionInput(state: .idle)).pose.hipsOffset.x.isNaN { return [.infinity] }
                }
                let took = (ContinuousClock.now - began).components
                minutes.append((Double(took.seconds) * 1e6 + Double(took.attoseconds) / 1e12) / 3600)
            }
            return minutes
        }
        func mean(_ x: [Double]) -> Double { x.reduce(0, +) / Double(x.count) }
        let best = [1, 7, 42, 1234, 98765].map { seed in (0..<3).map { _ in go(seed) }.min { mean($0) < mean($1) } ?? [] }
        return "us a frame: " + best.map { String(format: "%.2f", mean($0)) }.joined(separator: " ")
            + String(format: "; first minute %.2f, last %.2f", best[0].first ?? 0, best[0].last ?? 0)
    }

    /// A recorded line: its words, every token's phoneme and time, and its audio, 16-bit, one channel.
    struct Line: Decodable {
        struct Token: Decodable { var p: String; var s: Double; var e: Double }
        var text: String
        var seconds: Double
        var timings: [Token]
    }

    /// Her saying one recorded line, for each seed, to a second after it, told as the app tells her (Live3DSpeech,
    /// Live3DStage): the plan from Kokoro's tokens as the sound starts, half a second in, then the sound's loudness each
    /// frame. LINE.json's audio is LINE.wav, 24 kHz.
    static func talk(_ line: URL, to url: URL, body: MotionBody) throws {
        let said = try JSONDecoder().decode(Line.self, from: Data(contentsOf: line))
        let bytes = [UInt8](try Data(contentsOf: line.deletingPathExtension().appendingPathExtension("wav")).dropFirst(44))
        let samples = stride(from: 0, to: bytes.count - 1, by: 2).map { Double(Int16(bitPattern: UInt16(bytes[$0]) | UInt16(bytes[$0 + 1]) << 8)) }
        let window = 960  // 40 ms
        let levels = stride(from: 0, to: samples.count, by: window).map { i in
            let part = samples[i..<min(samples.count, i + window)]
            return (part.reduce(0) { $0 + $1 * $1 } / Double(part.count)).squareRoot()
        }
        let top = max(1, levels.sorted()[levels.count * 95 / 100])
        // Kokoro's own steps again, rounded where each token ends, so no error adds up.
        func at(_ t: Double) -> Int { Int((t / SpeechPlanner.kokoroFrame).rounded()) }
        let begins = 0.5
        let plan = SpeechPlanner.kokoro(text: said.text, tokens: said.timings.map(\.p), durations: said.timings.map { at($0.e) - at($0.s) },
                                        audioSeconds: said.seconds, start: begins)
        let tracks = ([1, 7, 42, 1234, 98765] as [UInt64]).map { seed in
            run("line/\(seed)", state: .talking, seconds: begins + said.seconds + 1, seed: seed, plan: plan, body: body, loudness: { t in
                let k = Int((t - begins) * 24_000 / Double(window))
                return t >= begins && k < levels.count ? min(1, levels[k] / top) : nil
            })
        }
        try JSONEncoder().encode(tracks).write(to: url)
    }

    static func write(to url: URL, body: MotionBody = body) throws {
        var tracks = (MotionClip.baseIdles + MotionClip.variants
            + [.wave, .shrug, .openPalms, .nod, .handUp, .index, .side, .giggle, .laugh]).map(clip)
        for seed: UInt64 in [1, 7, 42] {
            tracks.append(run("idle/\(seed)", state: .idle, seconds: 60, seed: seed, body: body))
            tracks.append(run("thinking/\(seed)", state: .thinking, seconds: 60, seed: seed, body: body))
            tracks.append(run("talking/\(seed)", state: .talking, seconds: 60, seed: seed, plan: plan(seconds: 60, gestures: []), body: body))
        }
        try JSONEncoder().encode(tracks).write(to: url)
    }
}
