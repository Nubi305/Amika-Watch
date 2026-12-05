import Foundation
import Testing
@testable import AmikaCore

/// Listen-ahead's pause set (amika-brain/tools/pause_set.py, docs/briefs/listen-ahead.md) through the shipped logic:
/// the Watch's VoiceActivity decides his end (1.5 s of quiet, then the 0.3 s stop tail) and sends 0.2 s chunks; the
/// iPhone's SpeculativeTurn reads each chunk once it is whole. Runs only with PAUSE_SET_DIR (the clips and
/// manifest.json); writes PAUSE_SET_DIR/swift.json for `pause_set.py judge`. Without it there is nothing to replay.
@Suite("Listen-ahead pause set replay (PAUSE_SET_DIR)")
struct PauseSetReplayTests {
    struct Manifest: Decodable {
        struct Talk: Decodable { let name: String }
        let rate: Int
        let chunk_s: Double
        let talks: [Talk]
    }

    /// One Talk: when the Watch's turn ends (its final chunk) and what SpeculativeTurn did, chunk by chunk.
    static func replay(pcm: Data, rate: Int, chunkSeconds: Double) -> (finalSeconds: Double, actions: [[String: Any]]) {
        let bytesPerSlice = Int(Double(rate) * PhoneSpeechEnd.slice) * 2
        var watch = VoiceActivity(startedAt: 0)
        var ended: Double?
        var offset = 0
        var time = 0.0
        while offset < pcm.count, ended == nil {
            let piece = pcm.subdata(in: offset..<min(pcm.count, offset + bytesPerSlice))
            offset += bytesPerSlice
            time += Double(piece.count / 2) / Double(rate)
            if watch.feed(peak: VoiceActivity.peak(ofPCM16: piece), at: time).speechEnded { ended = time }
        }
        let total = Double(pcm.count / 2) / Double(rate)
        let finalSeconds = min(total, (ended ?? total) + MicStop.tail)
        let sent = pcm.prefix(Int(finalSeconds * Double(rate)) * 2)
        let bytesPerChunk = Int(Double(rate) * chunkSeconds) * 2
        let count = (sent.count + bytesPerChunk - 1) / bytesPerChunk
        var turn = SpeculativeTurn()
        var actions: [[String: Any]] = []
        for index in 0..<count {
            let start = sent.startIndex + index * bytesPerChunk
            let chunk = sent.subdata(in: start..<min(sent.endIndex, start + bytesPerChunk))
            let at = min(Double(index + 1) * chunkSeconds, finalSeconds)
            for action in turn.add(index: index, data: chunk, isFinal: index == count - 1, sampleRate: rate) {
                var row: [String: Any] = ["at_s": (at * 1000).rounded() / 1000]
                switch action {
                case .start(let attempt, let chunks): row["kind"] = "start"; row["attempt"] = attempt; row["chunks"] = chunks
                case .drop(let attempt): row["kind"] = "drop"; row["attempt"] = attempt
                case .confirm(let attempt): row["kind"] = "confirm"; row["attempt"] = attempt
                case .sendWhole: row["kind"] = "sendWhole"
                }
                actions.append(row)
            }
        }
        return ((finalSeconds * 1000).rounded() / 1000, actions)
    }

    @Test func aMadeUpTalkIsStartedAtItsPauseAndConfirmedAtTheWatchesEnd() {
        // 1 s of voice, then quiet: the Watch ends at 2.5 s + 0.3 s; the guess at 1.5 s is judged when chunk 7 is whole
        var samples = [Int16](repeating: 40, count: 16_000 * 4)
        for i in stride(from: 0, to: 16_000, by: 2) { samples[i] = 9_000 }
        let pcm = samples.withUnsafeBytes { Data($0) }
        let (final, actions) = Self.replay(pcm: pcm, rate: 16_000, chunkSeconds: 0.2)
        #expect(abs(final - 2.8) < 0.06)
        #expect(actions.map { $0["kind"] as? String } == ["start", "confirm"])
        #expect(actions.first?["at_s"] as? Double == 1.6)
    }

    @Test func theSetReplaysThroughTheShippedLogic() throws {
        guard let dir = ProcessInfo.processInfo.environment["PAUSE_SET_DIR"], !dir.isEmpty else { return }
        let folder = URL(fileURLWithPath: dir)
        let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
        var talks: [[String: Any]] = []
        for talk in manifest.talks {
            let pcm = try Data(contentsOf: folder.appendingPathComponent("\(talk.name).pcm"))
            let (final, actions) = Self.replay(pcm: pcm, rate: manifest.rate, chunkSeconds: manifest.chunk_s)
            talks.append(["name": talk.name, "final_s": final, "actions": actions])
        }
        let out = try JSONSerialization.data(withJSONObject: ["talks": talks], options: [.prettyPrinted, .sortedKeys])
        try out.write(to: folder.appendingPathComponent("swift.json"))
        #expect(talks.count == manifest.talks.count)
    }
}
