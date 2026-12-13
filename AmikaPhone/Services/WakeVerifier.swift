// The iPhone checks wake snippets (D-007): on-device SFSpeechRecognizer (requiresOnDeviceRecognition, so audio never
// goes to Apple's servers) + AmikaCore's WakePhraseMatcher. Snippet audio lives only in RAM and is released after the
// check (not reliably zeroed: Swift copies buffers); the transcript is never stored, sent or logged: only "matched" goes back to the Watch.
// NOT COMPILED YET on Linux; judged by the macOS CI. Background recognition is undocumented: not measured.
import AVFoundation
import Foundation
import Speech
import AmikaCore

/// Speech to candidate texts. The real one is on-device only; tests and UI tests inject a fake (CI simulators are
/// not reliable for speech recognition).
protocol WakeTranscriber: Sendable {
    func transcripts(pcm: Data, sampleRate: Int, contextualStrings: [String]) async throws -> [String]
}

enum WakeVerifierError: Error, Equatable {
    case notAuthorized
    case onDeviceUnavailable
    case badAudio
    case timeout

    var code: String {
        switch self {
        case .notAuthorized: "speech_not_authorized"
        case .onDeviceUnavailable: "on_device_unavailable"
        case .badAudio: "bad_audio"
        case .timeout: "timeout"
        }
    }
}

/// SFSpeechRecognizer on the device, never the server.
struct OnDeviceTranscriber: WakeTranscriber {
    var locale = Locale(identifier: "en-US")
    var timeout: TimeInterval = 4

    func transcripts(pcm: Data, sampleRate: Int, contextualStrings: [String]) async throws -> [String] {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else { throw WakeVerifierError.notAuthorized }
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            throw WakeVerifierError.onDeviceUnavailable
        }
        guard let buffer = Self.floatBuffer(pcm, sampleRate: sampleRate) else { throw WakeVerifierError.badAudio }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        request.contextualStrings = contextualStrings
        request.taskHint = .confirmation
        request.append(buffer)
        request.endAudio()

        let once = ResumeOnce()
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[String], Error>) in
            once.set(continuation)
            let task = recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    let texts = [result.bestTranscription.formattedString] + result.transcriptions.map(\.formattedString)
                    once.resume(returning: texts)
                } else if error != nil {
                    once.resume(returning: [])  // "no speech" is an error to the recognizer: not a wake
                }
            }
            once.hold(task, recognizer: recognizer)
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
                once.cancelTask()
                once.resume(throwing: WakeVerifierError.timeout)
            }
        }
    }

    static func floatBuffer(_ pcm: Data, sampleRate: Int) -> AVAudioPCMBuffer? {
        let frames = pcm.count / 2
        guard frames > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(sampleRate), channels: 1, interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(frames)
        pcm.withUnsafeBytes { raw in
            // read unaligned: a Data slice can start at an odd address (binding it as Int16 was undefined behaviour)
            for i in 0..<frames {
                channel[i] = Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32_768
            }
        }
        return buffer
    }
}

/// Resumes a continuation exactly once, whichever of the result, the error or the timeout comes first.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<[String], Error>?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?  // kept alive until the task ends

    func set(_ c: CheckedContinuation<[String], Error>) { lock.withLock { continuation = c } }

    func hold(_ t: SFSpeechRecognitionTask, recognizer r: SFSpeechRecognizer) {
        lock.withLock {
            task = t
            recognizer = r
        }
    }

    func cancelTask() { lock.withLock { task }?.cancel() }

    func resume(returning value: [String]) {
        take()?.resume(returning: value)
    }

    func resume(throwing error: Error) {
        take()?.resume(throwing: error)
    }

    private func take() -> CheckedContinuation<[String], Error>? {
        lock.withLock {
            let c = continuation
            continuation = nil
            task = nil
            recognizer = nil
            return c
        }
    }
}

/// A recognizer that always "hears" the given texts (UI tests, and checking the wiring without a voice).
struct FixedTranscriber: WakeTranscriber {
    var texts: [String]

    func transcripts(pcm: Data, sampleRate: Int, contextualStrings: [String]) async throws -> [String] { texts }
}

/// Reassembles the Watch's snippets and checks them. Counts only.
@MainActor
final class WakeVerifier {
    private var assembler = WakeSnippetAssembler()
    private let transcriber: WakeTranscriber
    private(set) var checked = 0
    private(set) var matched = 0
    private(set) var lastError = ""

    init(transcriber: WakeTranscriber = AnalyzerWakeTranscriber()) {
        self.transcriber = transcriber
    }

    /// One wake_snippet chunk from the Watch. Returns the answer once the whole snippet is here and checked.
    func receive(_ chunk: WakeSnippetChunk, phrase: String) async -> WakeResult? {
        guard var pcm = assembler.add(chunk, now: Date().timeIntervalSince1970) else { return nil }
        let (isMatch, error) = await check(pcm, sampleRate: WakeSnippetChunk.sampleRate, phrase: phrase)
        pcm.resetBytes(in: 0..<pcm.count)
        return WakeResult(id: chunk.id, matched: isMatch, error: error, timestamp: Date().timeIntervalSince1970)
    }

    /// Checks one snippet (also used by the iPhone's own engine). The caller zeroes `pcm` afterwards.
    func check(_ pcm: Data, sampleRate: Int, phrase: String) async -> (matched: Bool, error: String) {
        let matcher = WakePhraseMatcher(phrase: phrase)
        checked += 1
        do {
            let texts = try await transcriber.transcripts(pcm: pcm, sampleRate: sampleRate, contextualStrings: matcher.contextualStrings)
            let isMatch = matcher.matchesAny(texts)
            if isMatch { matched += 1 }
            lastError = ""
            return (isMatch, "")
        } catch let error as WakeVerifierError {
            lastError = error.code
            return (false, error.code)
        } catch {
            lastError = "recognizer"
            return (false, "recognizer")
        }
    }
}
