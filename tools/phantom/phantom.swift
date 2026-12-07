// talk-flow, the phantom-text measurement (the lead's ruling): does the iPhone's speech to text give words for audio
// with no speech in it? Made-up audio only, made here: silence, mains hum, a fan, and babble (several system voices
// saying made-up lines at once, low, the way a room of talk sounds from across it). Each fixture goes through both
// engines the iPhone uses (AnalyzerSpeech: SpeechTranscriber; OnDeviceTranscriber: SFSpeechRecognizer, on-device
// only) and the counts are printed, with any text they gave (made-up audio, so the text is not private).
// A closed drop list is built only from phantoms seen here (D-431); none seen, none built.
// Runs on a macOS runner (.github/workflows/phantom-text.yml); speech recognition may not be allowed there: then
// every line says "not measured" and why. It is not the iPhone: what an iPhone gives is not measured by this.
import AVFoundation
import Foundation
import Speech

let rate = 16_000
let seconds = 4.0
let work = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : NSTemporaryDirectory())

// MARK: fixtures (mono Int16 at 16 kHz)

struct Rand { var s: UInt64; mutating func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 11) / Double(1 << 53) } }

func clip(_ x: Double) -> Int16 { Int16(max(-32767, min(32767, x * 32767))) }
func dbfs(_ db: Double) -> Double { pow(10, db / 20) }

func silence(seed: UInt64, dither: Bool) -> [Int16] {
    var r = Rand(s: seed)
    return (0..<Int(seconds * Double(rate))).map { _ in dither ? clip((r.next() - 0.5) * dbfs(-80)) : 0 }
}

func hum(seed: UInt64, mains: Double, level: Double) -> [Int16] {
    var r = Rand(s: seed)
    return (0..<Int(seconds * Double(rate))).map { i in
        let t = Double(i) / Double(rate)
        let tone = sin(2 * .pi * mains * t) + 0.5 * sin(2 * .pi * 2 * mains * t) + 0.3 * sin(2 * .pi * 3 * mains * t)
        return clip(dbfs(level) * tone / 1.8 + (r.next() - 0.5) * dbfs(-60))
    }
}

func fan(seed: UInt64, level: Double) -> [Int16] {
    var r = Rand(s: seed), brown = 0.0
    return (0..<Int(seconds * Double(rate))).map { _ in
        brown = 0.98 * brown + (r.next() - 0.5) * 0.2
        return clip(dbfs(level) * brown * 4)
    }
}

let madeUp = [
    "the blue kettle was on the third shelf by the window", "we planted seven rows of beans before the rain came",
    "my cousin drove the old van down to the harbour", "they painted the fence a pale green colour last spring",
    "a paper boat floated past the bakery door", "the train to the coast leaves twice an hour on weekdays",
]

func say(_ text: String, voice: String?, to url: URL) -> [Int16]? {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    p.arguments = (voice.map { ["-v", $0] } ?? []) + ["-o", url.path, "--data-format=LEI16@16000", text]
    do { try p.run(); p.waitUntilExit() } catch { return nil }
    guard p.terminationStatus == 0, let file = try? AVAudioFile(forReading: url),
          let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
          (try? file.read(into: buf)) != nil, let ch = buf.floatChannelData?[0] else { return nil }
    return (0..<Int(buf.frameLength)).map { clip(Double(ch[$0])) }
}

func babble(seed: UInt64, level: Double) -> [Int16]? {
    var r = Rand(s: seed)
    let n = Int(seconds * Double(rate))
    var mix = [Double](repeating: 0, count: n)
    let voices: [String?] = [nil, "Samantha", "Daniel", "Karen", "Moira", "Fred"]
    var made = 0
    for (k, line) in madeUp.enumerated() {
        let url = work.appendingPathComponent("babble_\(seed)_\(k).aiff")
        guard let pcm = say(line, voice: voices[k % voices.count], to: url) ?? say(line, voice: nil, to: url) else { continue }
        made += 1
        let shift = Int(r.next() * Double(rate))
        for (i, s) in pcm.enumerated() where i + shift < n { mix[i + shift] += Double(s) / 32767 }
    }
    guard made >= 3 else { return nil }
    let peak = max(mix.map(abs).max() ?? 1, 1e-9)
    return mix.map { clip($0 / peak * dbfs(level)) }
}

// MARK: engines

/// Why an engine could not answer (printed as "not measured: <why>").
struct Why: Error, CustomStringConvertible { let description: String; init(_ d: String) { description = d } }

func buffer(_ pcm: [Int16]) -> AVAudioPCMBuffer? {
    guard let f = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(rate), channels: 1, interleaved: true),
          let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(pcm.count)), let d = b.int16ChannelData?[0] else { return nil }
    for (i, s) in pcm.enumerated() { d[i] = s }
    b.frameLength = AVAudioFrameCount(pcm.count)
    return b
}

func sfSpeech(_ pcm: [Int16]) async -> Result<[String], Why> {
    guard let rec = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) else { return .failure(Why("no recognizer for en-US")) }
    guard rec.supportsOnDeviceRecognition else { return .failure(Why("on-device recognition not supported here")) }
    guard let b = buffer(pcm) else { return .failure(Why("bad audio")) }
    let req = SFSpeechAudioBufferRecognitionRequest()
    req.requiresOnDeviceRecognition = true
    req.contextualStrings = ["Amika", "Hey Amika"]
    req.append(b)
    req.endAudio()
    return await withCheckedContinuation { (c: CheckedContinuation<Result<[String], Why>, Never>) in
        let once = Once(c)
        rec.recognitionTask(with: req) { result, error in
            if let result, result.isFinal {
                once.resume(.success(result.transcriptions.map(\.formattedString).filter { !$0.isEmpty }))
            } else if let error {
                let ns = error as NSError
                // "No speech detected" is the engine saying nothing was said: no text.
                once.resume(ns.code == 1110 ? .success([]) : .failure(Why("error \(ns.domain) \(ns.code): \(ns.localizedDescription)")))
            }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 30) { once.resume(.failure(Why("timeout"))) }
    }
}

final class Once: @unchecked Sendable {
    private var c: CheckedContinuation<Result<[String], Why>, Never>?
    private let lock = NSLock()
    init(_ c: CheckedContinuation<Result<[String], Why>, Never>) { self.c = c }
    func resume(_ r: Result<[String], Why>) { lock.lock(); let k = c; c = nil; lock.unlock(); k?.resume(returning: r) }
}

func analyzer(_ pcm: [Int16]) async -> Result<[String], Why> {
    guard #available(macOS 26.0, *) else { return .failure(Why("SpeechAnalyzer needs macOS 26")) }
    guard SpeechTranscriber.isAvailable else { return .failure(Why("SpeechTranscriber not available here")) }
    guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) else { return .failure(Why("en-US not supported")) }
    let t = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.alternativeTranscriptions], attributeOptions: [])
    if await AssetInventory.status(forModules: [t]) != .installed {
        do { try await AssetInventory.assetInstallationRequest(supporting: [t])?.downloadAndInstall() } catch { return .failure(Why("model install: \(error)")) }
    }
    guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [t]), let src = buffer(pcm) else { return .failure(Why("no format")) }
    var input = src
    if src.format != format {
        guard let conv = AVAudioConverter(from: src.format, to: format),
              let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(pcm.count) * format.sampleRate / Double(rate)) + 1024) else { return .failure(Why("no converter")) }
        var given = false
        var err: NSError?
        _ = conv.convert(to: out, error: &err) { _, st in
            if given { st.pointee = .endOfStream; return nil }
            given = true; st.pointee = .haveData; return src
        }
        if let err { return .failure(Why("convert: \(err)")) }
        input = out
    }
    do {
        let a = SpeechAnalyzer(modules: [t])
        let ctx = AnalysisContext()
        ctx.contextualStrings = [.general: ["Amika", "Hey Amika"]]
        try await a.setContext(ctx)
        nonisolated(unsafe) let results = t
        nonisolated(unsafe) let item = AnalyzerInput(buffer: input)
        return try await withThrowingTaskGroup(of: [String]?.self, returning: Result<[String], Why>.self) { g in
            g.addTask {
                var texts: [String] = []
                for try await r in results.results where r.isFinal {
                    texts.append(String(r.text.characters))
                    texts += r.alternatives.map { String($0.characters) }
                }
                return texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            }
            g.addTask {
                let (s, feed) = AsyncStream.makeStream(of: AnalyzerInput.self)
                feed.yield(item); feed.finish()
                if let last = try await a.analyzeSequence(s) { try await a.finalizeAndFinish(through: last) } else { await a.cancelAndFinishNow() }
                return nil
            }
            g.addTask { try await Task.sleep(for: .seconds(30)); throw CancellationError() }
            defer { g.cancelAll() }
            while let next = try await g.next() { if let texts = next { return .success(texts) } }
            return .success([])
        }
    } catch { return .failure(Why("analyzer: \(error)")) }
}

// MARK: run

func authorize() async -> SFSpeechRecognizerAuthorizationStatus {
    let now = SFSpeechRecognizer.authorizationStatus()
    if now != .notDetermined { return now }
    return await withCheckedContinuation { c in
        let lock = NSLock(); var done = false
        func finish(_ s: SFSpeechRecognizerAuthorizationStatus) { lock.lock(); defer { lock.unlock() }; if !done { done = true; c.resume(returning: s) } }
        SFSpeechRecognizer.requestAuthorization { finish($0) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20) { finish(.notDetermined) }
    }
}

let status = await authorize()
let names: [SFSpeechRecognizerAuthorizationStatus: String] = [.authorized: "authorized", .denied: "denied", .restricted: "restricted", .notDetermined: "not determined (no answer in 20 s)"]
print("PHANTOM speech authorization: \(names[status] ?? "unknown")")

var fixtures: [(cls: String, name: String, pcm: [Int16])] = []
for s in 1...3 { fixtures.append(("silence", "silence_\(s)", silence(seed: UInt64(s), dither: s > 1))) }
for (i, m) in [50.0, 60.0].enumerated() { for (j, l) in [-40.0, -25.0].enumerated() { fixtures.append(("hum", "hum_\(Int(m))hz_\(Int(-l))db", hum(seed: UInt64(10 + i * 2 + j), mains: m, level: l))) } }
for (j, l) in [-40.0, -25.0].enumerated() { fixtures.append(("hum", "fan_\(Int(-l))db", fan(seed: UInt64(20 + j), level: l))) }
for (j, l) in [-35.0, -25.0, -15.0].enumerated() {
    if let b = babble(seed: UInt64(30 + j), level: l) { fixtures.append(("babble", "babble_\(Int(-l))db", b)) }
    else { print("PHANTOM babble_\(Int(-l))db not made: the system voice (say) failed") }
}

var counts: [String: (files: Int, text: Int, notMeasured: Int)] = [:]
for f in fixtures {
    for (engine, run) in [("sfspeech", sfSpeech), ("analyzer", analyzer)] as [(String, ([Int16]) async -> Result<[String], Why>)] {
        let key = "\(engine) \(f.cls)"
        var c = counts[key] ?? (0, 0, 0)
        c.files += 1
        if engine == "sfspeech", status != .authorized {
            c.notMeasured += 1
            print("PHANTOM \(engine) \(f.name): not measured: speech recognition \(names[status] ?? "?") on this runner")
        } else {
            switch await run(f.pcm) {
            case .success(let texts) where texts.isEmpty: print("PHANTOM \(engine) \(f.name): no text")
            case .success(let texts): c.text += 1; print("PHANTOM \(engine) \(f.name): TEXT \(texts.map { "\"\($0)\"" }.joined(separator: " | "))")
            case .failure(let why): c.notMeasured += 1; print("PHANTOM \(engine) \(f.name): not measured: \(why)")
            }
        }
        counts[key] = c
    }
}
print("PHANTOM_COUNTS (engine class: gave text / measured / not measured)")
for key in counts.keys.sorted() {
    let c = counts[key]!
    print("PHANTOM_COUNT \(key): \(c.text) / \(c.files - c.notMeasured) / \(c.notMeasured)")
}
