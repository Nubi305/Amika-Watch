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
        /// The base idle, variant or gesture named by the trace, each frame.
        var playing: [String]
    }

    static let fps = 30.0

    static func row(_ p: MotionPose) -> [Double] {
        (p.angles.flatMap { [$0.pitch, $0.yaw, $0.roll] } + [p.hipsOffset.x, p.hipsOffset.y, p.hipsOffset.z])
            .map { ($0 * 100_000).rounded() / 100_000 }
    }

    static func clip(_ clip: MotionClip) -> Track {
        let frames = Int((clip.length > 0 ? clip.length : 5) * fps)
        return Track(name: "clip/" + clip.name, frames: (0...frames).map { row(clip.pose(at: Double($0) / fps)) },
                     playing: Array(repeating: clip.name, count: frames + 1))
    }

    static func run(_ name: String, state: PetState, seconds: Double, seed: UInt64, plan: SpeechPlan? = nil) -> Track {
        var director = MotionDirector(seed: seed, start: 0)
        if let plan { director.speak(plan, now: 0) }
        var track = Track(name: name, frames: [], playing: [])
        for i in 0...Int(seconds * fps) {
            let t = Double(i) / fps
            // A made-up voice: syllables at about 4 a second, its pitch wandering.
            let voice = plan.map { _ in
                MotionVoice(loudness: 0.55 + 0.35 * sin(t * 2 * .pi * 3.9) * sin(t * 0.9), pitch: 0.6 * sin(t * 1.7) * sin(t * 0.43))
            }
            let f = director.frame(at: t, input: MotionInput(state: state, voice: voice))
            track.frames.append(row(f.pose))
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

    static func write(to url: URL) throws {
        var tracks = (MotionClip.baseIdles + MotionClip.variants
            + [.wave, .shrug, .openPalms, .nod, .handUp, .index, .side]).map(clip)
        for seed: UInt64 in [1, 7, 42] {
            tracks.append(run("idle/\(seed)", state: .idle, seconds: 60, seed: seed))
            tracks.append(run("thinking/\(seed)", state: .thinking, seconds: 60, seed: seed))
            tracks.append(run("talking/\(seed)", state: .talking, seconds: 60, seed: seed, plan: plan(seconds: 60, gestures: [])))
        }
        try JSONEncoder().encode(tracks).write(to: url)
    }
}
