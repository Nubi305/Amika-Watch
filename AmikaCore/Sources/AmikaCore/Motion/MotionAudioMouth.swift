import Foundation

// Her 3D mouth from her audio alone, when no plan says what she says (a streamed sentence; take sheet live-3d take 2;
// AIRI's vowel driver, MIT, ideas and numbers only, no code). The loudness sets how open; only the strongest vowel
// (at most 0.7) and the runner-up (at most 0.35, and 0.6 of its own weight) show. Quiet audio is silence, held
// 160 ms after the last loud frame and then let go. Weights rise at 50/s and fall at 30/s, and the result is scaled
// by 0.7, so no weight is above 0.49.

/// The five VRM mouth weights from loudness and vowel scores, frame by frame.
public struct MotionAudioMouth: Sendable, Equatable {
    static let gain = 0.9, exponent = 0.7
    static let winnerMost = 0.7, runnerMost = 0.35, runnerShare = 0.6
    static let quietAmplitude = 0.04, quietWinner = 0.05
    public static let hold: TimeInterval = 0.16
    static let riseRate = 50.0, fallRate = 30.0
    public static let scale = 0.7
    static let floor = 0.01

    private var current = [Double](repeating: 0, count: MotionExpression.mouth.count)
    private var target = [Double](repeating: 0, count: MotionExpression.mouth.count)
    private var quietFor: TimeInterval = .infinity

    public init() {}

    /// One frame `dt` after the last: `volume` 0...1, `vowels` each mouth shape's score 0...1. The weights to set,
    /// VRM order (aa ih ou ee oh).
    public mutating func step(volume: Double, vowels: [MotionExpression: Double], dt: TimeInterval) -> [Double] {
        let amplitude = pow(min(Self.gain * max(0, volume), 1), Self.exponent)
        var ranked: [(shape: MotionExpression, weight: Double)] = []
        for (shape, score) in vowels where score > 0 && MotionExpression.mouth.contains(shape) {
            ranked.append((shape, score * amplitude))
        }
        ranked.sort { a, b in a.weight != b.weight ? a.weight > b.weight : a.shape.rawValue < b.shape.rawValue }
        let winner = ranked.first
        if amplitude < Self.quietAmplitude || (winner?.weight ?? 0) < Self.quietWinner {
            quietFor += dt
            if quietFor >= Self.hold { target = target.map { _ in 0 } }
        } else {
            quietFor = 0
            target = target.map { _ in 0 }
            for (i, pick) in ranked.prefix(2).enumerated() {
                guard let k = MotionExpression.mouth.firstIndex(of: pick.shape) else { continue }
                target[k] = i == 0 ? min(Self.winnerMost, pick.weight) : min(Self.runnerMost, Self.runnerShare * pick.weight)
            }
        }
        for k in current.indices {
            let rate = target[k] > current[k] ? Self.riseRate : Self.fallRate
            current[k] += (target[k] - current[k]) * (1 - exp(-rate * max(0, dt)))
        }
        return current.map { $0 * Self.scale <= Self.floor ? 0 : $0 * Self.scale }
    }
}
