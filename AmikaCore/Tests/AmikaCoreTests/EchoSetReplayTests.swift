import Foundation
import Testing
@testable import AmikaCore

/// voice-turns echo (take 5): the echo set (amika-brain/tools/echo_set.py) through the iPhone's shipped barge-in
/// decision. Each version of each case's mic (as it is, or after echo cancellation) comes as Silero's probability per
/// 32 ms window (DIR/echo_vad.json); SpeechHysteresis with Silero's preset stands in for FluidAudio's speech flag, read
/// every 0.256 s as BargeInListener reads its 4096-sample chunks; BargeInGate and BargeIn decide as in the app. Writes
/// DIR/swift-echo.json: the times BargeIn would stop her, per case and version. Runs only with ECHO_SET_DIR.
@Suite("Echo set replay (ECHO_SET_DIR)")
struct EchoSetReplayTests {
    struct Manifest: Decodable {
        struct Case: Decodable { let name: String; let her_start_s: Double; let her_end_s: Double }
        let cases: [Case]
    }
    struct Probabilities: Decodable { let versions: [String]; let cases: [String: [String: [Float]]] }

    static let window = 512.0 / 16_000
    static let reading = 4_096.0 / 16_000

    /// The stops (at most one: the listener stops listening at the first) for one version of one case.
    static func stops(probabilities: [Float], herStart: Double, herEnd: Double) -> [Double] {
        var vad = SpeechHysteresis()
        var gate = BargeInGate()
        var machine = BargeIn()
        gate.replySent(id: "reply", seconds: herEnd - herStart, now: herStart)
        machine.herVoiceStarted(at: herStart)
        let perReading = Int((reading / window).rounded())
        var i = 0
        while i + perReading <= probabilities.count {
            for k in i..<i + perReading {
                _ = vad.feed(probability: probabilities[k], start: Double(k) * window, end: Double(k + 1) * window)
            }
            i += perReading
            let at = Double(i) * window
            guard at >= herStart else { continue }  // the listener starts with her reply
            guard gate.stillNeeded(now: at) else { break }
            for action in machine.mic(voiced: vad.voiced, at: at) {
                guard case .interrupt = action else { continue }
                return gate.speechStarted(now: at) == nil ? [] : [(at * 1000).rounded() / 1000]
            }
        }
        return []
    }

    @Test func aVoiceOverHerForAboveASecondIsCaughtAndHerEchoAloneIsNot() {
        // her echo at 0.4 (between Silero's thresholds, never onset): nothing; their voice at 0.9 from 1.0 s on: a stop
        let quiet = [Float](repeating: 0.4, count: 200)
        #expect(Self.stops(probabilities: quiet, herStart: 0, herEnd: 6).isEmpty)
        let them = [Float](repeating: 0.4, count: 31) + [Float](repeating: 0.9, count: 169)
        let got = Self.stops(probabilities: them, herStart: 0, herEnd: 6)
        #expect(got.count == 1)
        // speech from 0.992 s, confirmed 0.25 s later, read every 0.256 s, then 1.0 s and the 0.4 s recovery
        #expect((got.first ?? 0) > 2.3 && (got.first ?? 0) < 3.0)
    }

    @Test func theSetReplaysThroughTheShippedBargeIn() throws {
        guard let dir = ProcessInfo.processInfo.environment["ECHO_SET_DIR"], !dir.isEmpty else { return }
        let folder = URL(fileURLWithPath: dir)
        let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
        let probabilities = try JSONDecoder().decode(Probabilities.self,
                                                     from: Data(contentsOf: folder.appendingPathComponent("echo_vad.json")))
        var cases: [String: [String: [Double]]] = [:]
        for item in manifest.cases {
            var versions: [String: [Double]] = [:]
            for version in probabilities.versions {
                versions[version] = Self.stops(probabilities: probabilities.cases[item.name]?[version] ?? [],
                                               herStart: item.her_start_s, herEnd: item.her_end_s)
            }
            cases[item.name] = versions
        }
        let out = try JSONSerialization.data(withJSONObject: ["versions": probabilities.versions, "cases": cases],
                                             options: [.prettyPrinted, .sortedKeys])
        try out.write(to: folder.appendingPathComponent("swift-echo.json"))
        #expect(cases.count == manifest.cases.count)
    }
}
