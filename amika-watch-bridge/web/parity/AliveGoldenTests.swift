import Foundation
import Testing
@testable import AmikaCore

// Golden frames for the companion web app's TypeScript port of AliveDirector and LipSync
// (amika-watch-bridge/web/src/core/alive.ts, lipsync.ts, ulipsync.ts; docs/COMPANION_APP.md).
//
// Run by amika-watch-bridge/web/parity/generate.sh, which copies this file into AmikaCore/Tests/AmikaCoreTests of a
// checkout that has AliveDirector (branch claude/v15-alive until it is on the lead) and sets AMIKA_GOLDEN_OUT.
// Without that variable the test does nothing. The web unit tests (web/tests/unit/parity.test.ts) replay the same
// seeds, times and audio through the TypeScript port and compare every number.
@Suite struct AliveGoldenTests {
    /// The order of the numbers in each frame row (kept as rows, not objects: thousands of frames).
    static let frameFields = ["state", "from_state", "transition", "eyes", "eye_openness", "gaze_x", "gaze_y", "mouth", "mouth_open",
                              "brows", "blush", "scale", "sway_degrees", "bob_y", "still", "incoming_opacity"]

    func frameRow(_ f: AliveFrame) -> [Any] {
        [f.state.rawValue, f.fromState.map { $0.rawValue as Any } ?? NSNull(), f.transition, f.eyes.rawValue, f.eyeOpenness,
         f.gazeX, f.gazeY, f.mouth.rawValue, f.mouthOpen, f.brows.rawValue, f.blush, f.scale, f.swayDegrees, f.bobY, f.still,
         f.incomingOpacity]
    }

    struct Step {
        var t: Double
        var state: PetState
        var speech: MouthShape?
        var conditions = AliveConditions()
    }

    func scenario(name: String, seed: UInt64, start: Double, steps: [Step]) -> [String: Any] {
        var director = AliveDirector(seed: seed, start: start)
        var frames: [[Any]] = []
        for s in steps {
            let frame = director.frame(at: s.t, state: s.state, speech: s.speech, conditions: s.conditions)
            // One row per step: t, state, speech (mouth, open) or null, conditions (reduceMotion, luminanceReduced,
            // lowPower), the frame, the outgoing frame or null.
            let speech: Any = s.speech.map { [$0.mouth.rawValue, $0.open] as Any } ?? NSNull()
            let outgoing: Any = frame.outgoing.map { frameRow($0) as Any } ?? NSNull()
            frames.append([s.t, s.state.rawValue, speech,
                           [s.conditions.reduceMotion, s.conditions.luminanceReduced, s.conditions.lowPower],
                           frameRow(frame), outgoing])
        }
        // The seed as a string: it does not fit a JSON number.
        return ["name": name, "seed": String(seed), "start": start, "steps": frames]
    }

    func run(_ state: PetState, from: Double, to: Double, every: Double, speech: MouthShape? = nil,
                    conditions: AliveConditions = AliveConditions()) -> [Step] {
        var out: [Step] = []
        var k = 0
        while from + Double(k) * every < to {
            out.append(Step(t: from + Double(k) * every, state: state, speech: speech, conditions: conditions))
            k += 1
        }
        return out
    }

    func speechAudio() -> [Int16] {
        var samples: [Double] = []
        let gap = [Double](repeating: 0, count: Int(VowelSynth.rate * 0.06))
        for (vowel, f0, db) in [(AliveMouth.a, 210.0, -20.0), (.i, 230.0, -24.0), (.u, 190.0, -18.0), (.e, 250.0, -30.0), (.o, 170.0, -14.0)] {
            samples += VowelSynth.vowel(vowel, f0: f0, seconds: 0.2, rmsDB: db) + gap
        }
        return samples.map { Int16(max(-32_768, min(32_767, ($0 * 32_768).rounded()))) }
    }

    func keyframeJSON(_ k: MouthKeyframe) -> [String: Any] {
        ["time": k.time, "mouth": k.shape.mouth.rawValue, "open": k.shape.open, "level_db": k.levelDB]
    }

    @Test func writeGoldens() throws {
        guard let out = ProcessInfo.processInfo.environment["AMIKA_GOLDEN_OUT"], !out.isEmpty else { return }

        // 1. The random generator.
        var randoms: [[String: Any]] = []
        for seed in [UInt64(0), 1, 42, 0xDEAD_BEEF_CAFE_F00D, UInt64.max] {
            var r = AliveRandom(seed: seed)
            let raw = (0..<4).map { _ in String(r.next()) }
            let units = (0..<4).map { _ in r.unit() }
            let ranged = (0..<2).map { _ in r.uniform(-0.45...0.45) }
            randoms.append(["seed": String(seed), "next": raw, "unit": units, "uniform": ranged])
        }

        // 2. The director.
        var scenarios: [[String: Any]] = []
        let talkA = MouthShape(mouth: .a, open: 0.8), talkO = MouthShape(mouth: .o, open: 0.35)
        scenarios.append(scenario(name: "idle 30 s at 20 fps", seed: 7, start: 100, steps: run(.idle, from: 100, to: 120, every: 0.05)))
        scenarios.append(scenario(name: "a conversation", seed: 20_261_202, start: 0, steps:
            run(.idle, from: 0, to: 3, every: 1.0 / 30)
            + run(.listening, from: 3, to: 5, every: 1.0 / 30)
            + run(.thinking, from: 5, to: 8, every: 1.0 / 30)
            + run(.talking, from: 8, to: 9, every: 1.0 / 30)
            + run(.talking, from: 9, to: 10, every: 1.0 / 30, speech: talkA)
            + run(.talking, from: 10, to: 10.5, every: 1.0 / 30, speech: talkO)
            + run(.talking, from: 10.5, to: 11, every: 1.0 / 30, speech: .closed)
            + run(.happy, from: 11, to: 13, every: 1.0 / 30)
            + run(.idle, from: 13, to: 20, every: 1.0 / 30)))
        scenarios.append(scenario(name: "every state, 3 s each", seed: 99, start: 50, steps:
            PetState.allCases.enumerated().flatMap { i, s in run(s, from: 50 + Double(i) * 3, to: 53 + Double(i) * 3, every: 0.08) }))
        scenarios.append(scenario(name: "calm conditions", seed: 5, start: 0, steps:
            run(.idle, from: 0, to: 1, every: 0.1, conditions: AliveConditions(reduceMotion: true))
            + run(.talking, from: 1, to: 2, every: 0.1, speech: talkA, conditions: AliveConditions(reduceMotion: true))
            + run(.talking, from: 2, to: 3, every: 0.1, speech: talkA, conditions: AliveConditions(lowPower: true))
            + run(.talking, from: 3, to: 4, every: 0.1, speech: talkA, conditions: AliveConditions(luminanceReduced: true))
            + run(.sleeping, from: 4, to: 5, every: 0.1, speech: talkA)
            + run(.idle, from: 5, to: 9, every: 0.05)))
        scenarios.append(scenario(name: "long unseen (suspended 2 days)", seed: 31, start: 10, steps:
            run(.idle, from: 10, to: 14, every: 0.05) + run(.idle, from: 172_810, to: 172_822, every: 0.05)))

        var blinks: [[String: Any]] = []
        for seed in [UInt64(1), 2, 3, 12_345] {
            var schedule = BlinkSchedule(seed: seed, start: 0)
            blinks.append(["seed": String(seed), "starts": schedule.blinks(from: 0, to: 120)])
        }

        var intervals: [[String: Any]] = []
        for state in PetState.allCases {
            for speaking in [false, true] {
                for (rm, lr, lp) in [(false, false, false), (true, false, false), (false, true, false), (false, false, true)] {
                    let c = AliveConditions(reduceMotion: rm, luminanceReduced: lr, lowPower: lp)
                    var row: [String: Any] = ["state": state.rawValue, "speaking": speaking, "reduce_motion": rm,
                                              "luminance_reduced": lr, "low_power": lp]
                    row["interval"] = AliveDirector.frameInterval(state: state, speaking: speaking, conditions: c).map { $0 as Any } ?? NSNull()
                    intervals.append(row)
                }
            }
        }

        var stills: [[Any]] = []
        for state in PetState.allCases { stills.append(frameRow(AliveDirector.still(state))) }

        // 3. Lip-sync: the same PCM16 audio (stored here, so the port reads identical samples), fed whole and in
        // odd-sized chunks.
        let audio = speechAudio()
        var pcm = Data(capacity: audio.count * 2)
        for s in audio {
            let u = UInt16(bitPattern: s)
            pcm.append(UInt8(u & 0xFF))
            pcm.append(UInt8(u >> 8))
        }
        var whole = MouthTrack()
        whole.append(samples: audio)
        whole.finish()
        var chunked = MouthTrack()
        var i = 0
        while i < audio.count {
            let n = min(1_001, audio.count - i)
            chunked.append(samples: Array(audio[i..<(i + n)]))
            i += n
        }
        chunked.finish()
        #expect(whole.keyframes == chunked.keyframes)
        var lookups: [[String: Any]] = []
        var t = -0.05
        while t < whole.duration + 0.1 {
            let s = whole.shape(at: t)
            lookups.append(["t": t, "mouth": s.mouth.rawValue, "open": s.open])
            t += 0.0137
        }
        // MFCCs of a few 512-sample frames at 12 kHz (pair-averaged from the audio above).
        var down: [Double] = []
        var k = 0
        while k + 1 < audio.count {
            down.append((Double(audio[k]) / 32_768 + Double(audio[k + 1]) / 32_768) / 2)
            k += 2
        }
        var mfccs: [[String: Any]] = []
        for start in [0, 600, 1_200, 3_000, 5_000, 9_000] where start + ULipSync.frameSamples <= down.count {
            let frame = Array(down[start..<(start + ULipSync.frameSamples)])
            let m = ULipSync.mfcc(frame)
            mfccs.append(["start": start, "mfcc": m, "scores": LipSyncProfile.default.scores(m),
                          "match": LipSyncProfile.default.match(m).map { $0.rawValue as Any } ?? NSNull()])
        }
        let profile = LipSyncProfile.default
        var profileJSON: [String: Any] = [
            "name": profile.name,
            "entries": profile.entries.map { ["phoneme": $0.phoneme.rawValue, "mouth": $0.phoneme.mouth.rawValue, "mfcc": $0.mfcc] as [String: Any] },
        ]
        profileJSON["means"] = profile.means.map { $0 as Any } ?? NSNull()
        profileJSON["standard_deviations"] = profile.standardDeviations.map { $0 as Any } ?? NSNull()

        let alive: [String: Any] = [
            "frame_fields": Self.frameFields, "random": randoms, "scenarios": scenarios, "blinks": blinks, "frame_intervals": intervals, "stills": stills,
            "constants": ["transition_time": AliveDirector.transitionTime, "breath_period": AliveDirector.breathPeriod,
                          "breath_amplitude": AliveDirector.breathAmplitude, "sway_amplitude": AliveDirector.swayAmplitude],
        ]
        let lipsync: [String: Any] = [
            "sample_rate": LipSyncAnalyzer.sampleRate, "pcm16_base64": pcm.base64EncodedString(), "chunk_samples": 1_001,
            "keyframes": whole.keyframes.map { keyframeJSON($0) }, "duration": whole.duration, "lookups": lookups, "mfcc": mfccs,
            "profile": profileJSON,
            "vowel_opening": Dictionary(uniqueKeysWithValues: AliveMouth.allCases.map { ($0.rawValue, VowelOpening.maxOpen($0)) }),
        ]
        let folder = URL(fileURLWithPath: out, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, value) in [("alive.json", alive), ("lipsync.json", lipsync)] {
            let data = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
            try data.write(to: folder.appendingPathComponent(name))
        }
    }
}
