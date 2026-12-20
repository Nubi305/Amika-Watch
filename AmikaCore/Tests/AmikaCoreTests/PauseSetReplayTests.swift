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
    /// `endAfter`: the Watch's quiet to end (review-53 options a and b); `heard`: her ears' words at each pause guess,
    /// by audio ms (`pause_set.py heard`), which set that pause's end by ThoughtEnd (option c).
    static func replay(pcm: Data, rate: Int, chunkSeconds: Double, endAfter: TimeInterval = VoiceActivity.silenceToEnd,
                       heard: [Int: String]? = nil) -> (finalSeconds: Double, actions: [[String: Any]]) {
        let bytesPerSlice = Int(Double(rate) * PhoneSpeechEnd.slice) * 2
        var watch = VoiceActivity(startedAt: 0, endAfter: endAfter)
        var ended: Double?
        var offset = 0
        var time = 0.0
        while offset < pcm.count, ended == nil {
            let piece = pcm.subdata(in: offset..<min(pcm.count, offset + bytesPerSlice))
            offset += bytesPerSlice
            time += Double(piece.count / 2) / Double(rate)
            let reading = watch.feed(peak: VoiceActivity.peak(ofPCM16: piece), at: time)
            if reading.speechEnded { ended = time }
            if reading.pauseGuessed, let heard {
                watch.endThisPause(after: ThoughtEnd.endAfter(heard: heard[Int((time * 1000).rounded())]))
            }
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

    /// Smart Turn's answers, as `pause_set.py turns` wrote them: per Talk, P(done) and the model's time at each slice
    /// TurnEnd asks at.
    /// `slice` (the peak rule's 0.05 s slices) or `end` (the audio's end sample: the two-threshold rule's windows).
    struct Verdict: Decodable {
        var slice: Int? = nil
        var end: Int? = nil
        let p: Double
        let model_s: Double
        func endSample(rate: Int) -> Int { end ?? ((slice ?? -1) + 1) * Int(Double(rate) * PhoneSpeechEnd.slice) }
    }
    struct Verdicts: Decodable { let talks: [String: [Verdict]] }

    /// One Talk with end of turn by meaning (voice-turns): the Watch's own end is the 2 s cap; the iPhone reads each
    /// 0.2 s chunk when it is whole, asks at each 0.2 s pause and gets the answer `model_s` later (the WatchConnectivity
    /// hop is not measured: 0 here), and on a yes tells the Watch, which stops after its 0.3 s tail. Her ears start
    /// at the yes (SpeculativeTurn.turnEnded) or at the 0.5 s guess, whichever is first. A missing answer fails.
    /// `speech`: Silero's probabilities per 32 ms window (`pause_set.py listen`): the iPhone hears voice through
    /// SpeechHysteresis (PhoneSpeechEnd.listening) instead of the peak rule.
    static func replayByMeaning(pcm: Data, rate: Int, chunkSeconds: Double, verdicts: [Verdict], doneAbove: Double,
                                speech: [Float]? = nil, asksAfter: TimeInterval = TurnEnd.askAfter) throws -> (finalSeconds: Double, actions: [[String: Any]], asks: Int) {
        struct Missing: Error { let endSample: Int }
        let bytesPerSlice = Int(Double(rate) * PhoneSpeechEnd.slice) * 2
        var watch = VoiceActivity(startedAt: 0, endAfter: TurnEnd.silenceCap)
        var watchEnd: Double?
        var offset = 0
        var time = 0.0
        while offset < pcm.count, watchEnd == nil {
            let piece = pcm.subdata(in: offset..<min(pcm.count, offset + bytesPerSlice))
            offset += bytesPerSlice
            time += Double(piece.count / 2) / Double(rate)
            if watch.feed(peak: VoiceActivity.peak(ofPCM16: piece), at: time).speechEnded { watchEnd = time }
        }
        let total = Double(pcm.count / 2) / Double(rate)
        let bytesPerChunk = Int(Double(rate) * chunkSeconds) * 2
        let byEnd = Dictionary(verdicts.map { ($0.endSample(rate: rate), $0) }, uniquingKeysWith: { a, _ in a })
        var phone = PhoneSpeechEnd(judged: true, doneAbove: doneAbove, listens: speech == nil ? nil : PhoneSpeechEnd.listening,
                                   asksAfter: asksAfter)
        // past the recorded windows (none: a Talk's last part window is never framed) the script says quiet
        let silero = speech.map { ScriptedSpeech($0 + [Float](repeating: 0, count: 1_000)) }
        var turn = SpeculativeTurn()
        var phoneEnd: Double?
        var pendingAnswers: [(at: Double, pause: Int, p: Double)] = []
        var actions: [[String: Any]] = []
        var asks = 0
        func stopAt() -> Double { min(total, min(watchEnd ?? total, phoneEnd ?? total) + MicStop.tail) }
        func record(_ action: SpeculativeTurn.Action, at: Double) {
            var row: [String: Any] = ["at_s": (at * 1000).rounded() / 1000]
            switch action {
            case .start(let attempt, let chunks): row["kind"] = "start"; row["attempt"] = attempt; row["chunks"] = chunks
            case .drop(let attempt): row["kind"] = "drop"; row["attempt"] = attempt
            case .confirm(let attempt): row["kind"] = "confirm"; row["attempt"] = attempt
            case .sendWhole: row["kind"] = "sendWhole"
            }
            actions.append(row)
        }
        // answers due before `time`, in order: a yes ends the turn there
        func answer(before time: Double) {
            pendingAnswers.sort { $0.at < $1.at }
            while let next = pendingAnswers.first, next.at <= time + 1e-9 {
                pendingAnswers.removeFirst()
                guard phoneEnd == nil else { continue }
                if !phone.verdict(pause: next.pause, probability: next.p).isEmpty {
                    phoneEnd = next.at
                    for action in turn.turnEnded() { record(action, at: next.at) }
                }
            }
        }
        var index = 0
        while true {
            let start = index * bytesPerChunk
            let final = stopAt()
            guard Double(start) / 2 / Double(rate) < final - 1e-9 else { break }
            let arrival = min(Double(index + 1) * chunkSeconds, final)
            answer(before: arrival)
            let finalNow = stopAt()  // a yes before this chunk arrived may make it the last
            let endByte = min(pcm.count, Int(finalNow * Double(rate)) * 2)
            guard start < endByte else { break }
            let chunk = pcm.subdata(in: start..<min(endByte, start + bytesPerChunk))
            let isFinal = start + bytesPerChunk >= endByte
            let at = min(arrival, finalNow)
            if phoneEnd == nil {
                for step in phone.steps(index: index, data: chunk, sampleRate: rate, speech: silero) {
                    guard case .ask(let pause, let heard, _) = step else { continue }
                    asks += 1
                    // the audio PhoneSpeechEnd holds ends where it asked (all of a Talk under 8 s)
                    precondition(heard.count < Int(Double(rate) * PhoneSpeechEnd.judgeWindow) * 2, "Talks are under 8 s")
                    guard let v = byEnd[heard.count / 2] else { throw Missing(endSample: heard.count / 2) }
                    pendingAnswers.append((at: at + v.model_s, pause: pause, p: v.p))
                }
            }
            for action in turn.add(index: index, data: chunk, isFinal: isFinal, sampleRate: rate) { record(action, at: at) }
            if isFinal { break }
            index += 1
        }
        return ((stopAt() * 1000).rounded() / 1000, actions, asks)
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

    struct Heard: Decodable {
        struct Row: Decodable { let at_ms: Int; let heard: String }
        let talks: [String: [Row]]
    }

    /// review-53: (a) PAUSE_SET_END=1.5, (b) 2.0, (c) words (ThoughtEnd on DIR/heard.json). Writes PAUSE_SET_END_OUT.
    @Test func theSetReplaysWithAFixedOrWordAwareEnd() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["PAUSE_SET_DIR"], !dir.isEmpty, let end = env["PAUSE_SET_END"] else { return }
        let folder = URL(fileURLWithPath: dir)
        let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
        var heard: Heard?
        if end == "words" {
            heard = try JSONDecoder().decode(Heard.self, from: Data(contentsOf: folder.appendingPathComponent("heard.json")))
        }
        var talks: [[String: Any]] = []
        for talk in manifest.talks {
            let pcm = try Data(contentsOf: folder.appendingPathComponent("\(talk.name).pcm"))
            let map = heard.map { h in Dictionary((h.talks[talk.name] ?? []).map { ($0.at_ms, $0.heard) }, uniquingKeysWith: { a, _ in a }) }
            let (final, actions) = Self.replay(pcm: pcm, rate: manifest.rate, chunkSeconds: manifest.chunk_s,
                                               endAfter: Double(end) ?? VoiceActivity.silenceToEnd, heard: map)
            talks.append(["name": talk.name, "final_s": final, "actions": actions])
        }
        let out = try JSONSerialization.data(withJSONObject: ["talks": talks], options: [.prettyPrinted, .sortedKeys])
        try out.write(to: folder.appendingPathComponent(env["PAUSE_SET_END_OUT"] ?? "swift-end-\(end).json"))
        #expect(talks.count == manifest.talks.count)
    }

    /// A yes at the first pause ends the turn there: her ears start at the yes, the Watch stops after its tail.
    @Test func aYesAtThePauseEndsTheTurnAndStartsHerEars() throws {
        var samples = [Int16](repeating: 40, count: 16_000 * 4)
        for i in stride(from: 0, to: 16_000, by: 2) { samples[i] = 9_000 }
        let pcm = samples.withUnsafeBytes { Data($0) }
        // 1 s of voice: the 0.2 s pause is the slice ending at 1.2 s (index 23)
        let yes = [Verdict(slice: 23, p: 0.9, model_s: 0.05)]
        let (final, actions, asks) = try Self.replayByMeaning(pcm: pcm, rate: 16_000, chunkSeconds: 0.2, verdicts: yes,
                                                              doneAbove: 0.5)
        #expect(asks == 1)
        #expect(abs(final - 1.55) < 0.001)  // the yes at 1.2 s + 0.05 s, then the 0.3 s tail
        #expect(actions.map { $0["kind"] as? String } == ["start", "confirm"])
        #expect(actions.first?["at_s"] as? Double == 1.25)
        // a no waits for the cap: 1 s + 2 s of quiet + the tail, capped at the clip's 4 s
        let no = [Verdict(slice: 23, p: 0.1, model_s: 0.05)]
        let (capped, later, _) = try Self.replayByMeaning(pcm: pcm, rate: 16_000, chunkSeconds: 0.2, verdicts: no,
                                                          doneAbove: 0.5)
        #expect(abs(capped - 3.3) < 0.06)
        #expect(later.map { $0["kind"] as? String } == ["start", "confirm"])
        #expect(later.first?["at_s"] as? Double == 1.6)  // listen-ahead's 0.5 s guess, as before
    }

    struct Probabilities: Decodable { let talks: [String: [Float]] }

    /// The same with voice by Silero and two thresholds (take 3): DIR/silero.json and DIR/smart_turn_listen.json from
    /// `pause_set.py listen`; writes DIR/swift-listen.json (or PAUSE_SET_LISTEN_OUT).
    @Test func theSetReplaysWithTwoThresholdVoice() throws {
        guard let dir = ProcessInfo.processInfo.environment["PAUSE_SET_DIR"], !dir.isEmpty else { return }
        let folder = URL(fileURLWithPath: dir)
        let answers = folder.appendingPathComponent(ProcessInfo.processInfo.environment["PAUSE_SET_LISTEN_ANSWERS"] ?? "smart_turn_listen.json")
        let probabilities = folder.appendingPathComponent("silero.json")
        guard FileManager.default.fileExists(atPath: answers.path),
              FileManager.default.fileExists(atPath: probabilities.path) else { return }
        let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
        let verdicts = try JSONDecoder().decode(Verdicts.self, from: Data(contentsOf: answers))
        let speech = try JSONDecoder().decode(Probabilities.self, from: Data(contentsOf: probabilities))
        let env = ProcessInfo.processInfo.environment
        let doneAbove = env["PAUSE_SET_DONE_ABOVE"].flatMap(Double.init) ?? PhoneSpeechEnd.listeningDoneAbove
        let asksAfter = env["PAUSE_SET_ASK_AFTER"].flatMap(Double.init) ?? PhoneSpeechEnd.listeningAsksAfter
        var talks: [[String: Any]] = []
        for talk in manifest.talks {
            let pcm = try Data(contentsOf: folder.appendingPathComponent("\(talk.name).pcm"))
            let (final, actions, asks) = try Self.replayByMeaning(pcm: pcm, rate: manifest.rate, chunkSeconds: manifest.chunk_s,
                                                                  verdicts: verdicts.talks[talk.name] ?? [], doneAbove: doneAbove,
                                                                  speech: speech.talks[talk.name] ?? [], asksAfter: asksAfter)
            talks.append(["name": talk.name, "final_s": final, "actions": actions, "asks": asks])
        }
        let out = try JSONSerialization.data(withJSONObject: ["talks": talks, "done_above": doneAbove, "ask_after": asksAfter],
                                             options: [.prettyPrinted, .sortedKeys])
        try out.write(to: folder.appendingPathComponent(env["PAUSE_SET_LISTEN_OUT"] ?? "swift-listen.json"))
        #expect(talks.count == manifest.talks.count)
    }

    @Test func theSetReplaysWithEndOfTurnByMeaning() throws {
        guard let dir = ProcessInfo.processInfo.environment["PAUSE_SET_DIR"], !dir.isEmpty else { return }
        let folder = URL(fileURLWithPath: dir)
        let answers = folder.appendingPathComponent("smart_turn.json")
        guard FileManager.default.fileExists(atPath: answers.path) else { return }
        let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
        let verdicts = try JSONDecoder().decode(Verdicts.self, from: Data(contentsOf: answers))
        let env = ProcessInfo.processInfo.environment
        let doneAbove = env["PAUSE_SET_DONE_ABOVE"].flatMap(Double.init) ?? TurnEnd.doneAbove
        var talks: [[String: Any]] = []
        for talk in manifest.talks {
            let pcm = try Data(contentsOf: folder.appendingPathComponent("\(talk.name).pcm"))
            let (final, actions, asks) = try Self.replayByMeaning(pcm: pcm, rate: manifest.rate, chunkSeconds: manifest.chunk_s,
                                                                  verdicts: verdicts.talks[talk.name] ?? [], doneAbove: doneAbove)
            talks.append(["name": talk.name, "final_s": final, "actions": actions, "asks": asks])
        }
        let out = try JSONSerialization.data(withJSONObject: ["talks": talks, "done_above": doneAbove],
                                             options: [.prettyPrinted, .sortedKeys])
        try out.write(to: folder.appendingPathComponent(env["PAUSE_SET_TURNS_OUT"] ?? "swift-turns.json"))
        #expect(talks.count == manifest.talks.count)
    }
}
