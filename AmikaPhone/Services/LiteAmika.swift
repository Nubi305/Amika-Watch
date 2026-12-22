// Lite Amika on the iPhone (docs/LITE.md). Written on Linux; compiled and judged by the macOS CI (docs/DECISIONS.md D-07).
// Apple's Foundation Models framework (iOS 26): on-device, free, no network (project rule R-001). It is not on
// watchOS: the Watch only relays. The switching rules, prompt, budget and labels are AmikaCore's LiteMode.swift
// (tested on Linux); this file only calls the system.
// The simulator CI cannot run the model; on a real iPhone its behaviour is not measured yet.
import AVFoundation
import Foundation
import Speech
import UIKit
import AmikaCore
#if canImport(FoundationModels)
import FoundationModels
#endif

enum LiteError: Error {
    case unavailable(LiteAvailability)
    case speechUnavailable
    case nothingHeard
    case refused
    case failed
    case stalled  // its bound cut it (MindBound.apple)
}

/// The on-device session. One per lite conversation; renewed when LiteBudget says so.
@MainActor
final class LiteAmika {
    private var budget = LiteBudget()
    #if canImport(FoundationModels)
    private var session: LanguageModelSession?
    /// The reply the model writes now (`stop`).
    private var writing: Task<Void, Never>?
    #endif

    /// Checked before every lite turn (the model can be downloading, or Apple Intelligence turned off, at any time).
    var availability: LiteAvailability {
        #if canImport(FoundationModels)
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale() ? .available : .unsupportedLanguage
        case .unavailable(.deviceNotEligible):
            return .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled):
            return .appleIntelligenceNotEnabled
        case .unavailable(.modelNotReady):
            return .modelNotReady
        case .unavailable:
            return .unknown
        }
        #else
        return .unknown
        #endif
    }

    /// Her lite reply to `text`, streamed into `onPartial`. Throws LiteError; the caller then shows the old fallback text.
    func reply(to text: String, sessionId: String, persona: PersonaSummary, context: LiteContext,
               onPartial: @escaping @MainActor (String) -> Void) async throws -> String {
        let available = availability
        guard available.isAvailable else { throw LiteError.unavailable(available) }
        #if canImport(FoundationModels)
        let fresh = budget.beginTurn(sessionId: sessionId, now: Date().timeIntervalSince1970)
        if fresh || session == nil {
            session = LanguageModelSession(instructions: LitePrompt.build(persona: persona, context: context))
        }
        guard let session else { throw LiteError.failed }
        let options = GenerationOptions(sampling: nil, temperature: nil, maximumResponseTokens: LiteBudget.maxReplyTokens)
        let prompt = LitePrompt.turn(text, time: context.time)
        do {
            var latest = ""
            // crash-hunt: bounded. A model that never answers must not hold the turn (and Send) for good.
            let (raw, output) = AsyncThrowingStream<String, Error>.makeStream()
            let model = Task { @MainActor in
                do {
                    for try await snapshot in session.streamResponse(to: prompt, options: options) { output.yield(snapshot.content) }
                    output.finish()
                } catch {
                    output.finish(throwing: error)
                }
            }
            output.onTermination = { _ in model.cancel() }
            writing = model
            defer { if writing == model { writing = nil } }
            for try await partial in MindBound.apple.stream(raw) {
                latest = partial
                onPartial(latest)
            }
            try Task.checkCancellation()  // a cancelled caller ends the read quietly: part of a reply is not one
            let clipped = LiteBudget.clip(latest)
            guard !clipped.isEmpty else { throw LiteError.failed }
            return clipped
        } catch let error as LanguageModelSession.GenerationError {
            self.session = nil  // a full or broken session is never reused
            switch error {
            case .guardrailViolation, .refusal: throw LiteError.refused
            default: throw LiteError.failed  // e.g. exceededContextWindowSize: the next turn starts a fresh session
            }
        } catch let error as LiteError {
            throw error
        } catch is MindStalled {
            self.session = nil
            throw LiteError.stalled
        } catch {
            self.session = nil
            throw LiteError.failed
        }
        #else
        throw LiteError.unavailable(.unknown)
        #endif
    }

    /// Stop while she writes: the model's answer ends now and its session goes with it (one half-written reply in it, and
    /// a session answers one request at a time), so the next turn starts a fresh one.
    func stop() {
        #if canImport(FoundationModels)
        guard let writing else { return }
        writing.cancel()
        self.writing = nil
        session = nil
        #endif
    }

    /// Ends the conversation (Delete All, or the Bridge is back).
    func reset() {
        budget = LiteBudget()
        #if canImport(FoundationModels)
        session = nil
        #endif
    }
}

/// On-device speech to text for the Watch's spoken turn while the PC is asleep. Never sent anywhere.
/// Not @MainActor: Speech calls its handlers on its own queues, and a handler inferred as main-actor code would trap
/// there under Swift 6 (review note 2).
enum LiteListener {
    /// False when speech recognition is denied or not on this device. Asks only once, and only while the app is in
    /// front (a Watch turn usually arrives with the iPhone app in the background, where no prompt can show).
    static func authorize() async -> Bool {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return true
        case .notDetermined:
            guard await MainActor.run(body: { UIApplication.shared.applicationState == .active }) else { return false }
            let status = await withCheckedContinuation { (done: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
                SFSpeechRecognizer.requestAuthorization { @Sendable status in done.resume(returning: status) }
            }
            return status == .authorized
        default: return false
        }
    }

    /// Mono PCM16 (the Watch's upload) -> text, on device only. SpeechAnalyzer first (AnalyzerSpeech.swift,
    /// finalized at the end of the turn, "Amika" as a contextual string); SFSpeechRecognizer when it can't run.
    /// `sampleRate`: the Watch's upload rate (D-47: 16 kHz; a chunk from an older Watch says 24 kHz).
    static func transcribe(_ pcm: Data, sampleRate: Int = AudioFormat.uploadSampleRate) async throws -> String {
        // review-62: its set-up has no limit of its own and its task group waits for each part, so the whole of it is
        // bounded here. nil: unavailable, model not installed yet, failed or late: the SFSpeechRecognizer path below.
        let texts = await Deadline.value(within: AwaitBound.speechToText) {
            try? await AnalyzerSpeech.transcripts(pcm: pcm, sampleRate: sampleRate, timeout: 10)
        }
        if let texts {
            guard let best = texts.first else { throw LiteError.nothingHeard }
            await PhoneDeviceDay.heard(best, path: .analyzer)  // counts only, for the Device day report
            return best
        }
        let heard = try await transcribeWithSFSpeech(pcm, sampleRate: sampleRate)
        await PhoneDeviceDay.heard(heard, path: .recognizer)  // counts only, for the Device day report
        return heard
    }

    static func transcribeWithSFSpeech(_ pcm: Data, sampleRate: Int = AudioFormat.uploadSampleRate) async throws -> String {
        guard await authorize(), let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else { throw LiteError.speechUnavailable }
        guard let buffer = floatBuffer(pcm, sampleRate: sampleRate) else { throw LiteError.nothingHeard }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.addsPunctuation = true  // sentence ends for the crisis screen's last-sentence read (the lead, crisis-reach)
        request.shouldReportPartialResults = false
        request.append(buffer)
        request.endAudio()
        let once = Once()
        let cancel = Cancel()
        return try await withCheckedThrowingContinuation { (done: CheckedContinuation<String, Error>) in
            // Spec 16.10: no spinner forever. Cancelled when an answer comes, so it does not sleep on for nothing
            // (swiftui-pro round 3, C13).
            let timeout = Task {
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled else { return }
                cancel.run()
                once.run { done.resume(throwing: LiteError.nothingHeard) }
            }
            let task = recognizer.recognitionTask(with: request) { @Sendable result, error in
                if let result, result.isFinal {
                    timeout.cancel()
                    let text = result.bestTranscription.formattedString
                    once.run { text.isEmpty ? done.resume(throwing: LiteError.nothingHeard) : done.resume(returning: text) }
                } else if error != nil {
                    timeout.cancel()
                    once.run { done.resume(throwing: LiteError.nothingHeard) }
                }
            }
            // The recognition task is not Sendable, so the timeout reaches it through a locked box: Swift 6.2 (Xcode
            // 26.3) refuses a Task closure that captures it, even as `nonisolated(unsafe)` (CI run 46957712756).
            cancel.set { task.cancel() }
        }
    }

    private static func floatBuffer(_ pcm: Data, sampleRate: Int) -> AVAudioPCMBuffer? {
        let frames = pcm.count / 2
        guard frames > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(sampleRate), channels: 1,
                                         interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let out = buffer.floatChannelData?[0] else { return nil }
        pcm.withUnsafeBytes { raw in
            for i in 0..<frames {
                let sample = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))
                out[i] = Float(sample) / 32_768
            }
        }
        buffer.frameLength = AVAudioFrameCount(frames)
        return buffer
    }
}

/// Resumes a continuation once, whichever callback comes first.
/// Holds one action (cancel the recognition) so another task can run it once. The lock makes it safe to share.
private final class Cancel: @unchecked Sendable {
    private let lock = NSLock()
    // isolation: set by LiteAmika's own non-isolated recognition code, never a literal from @MainActor code
    private var action: (() -> Void)?

    func set(_ action: @escaping () -> Void) {
        lock.lock()
        self.action = action
        lock.unlock()
    }

    func run() {
        lock.lock()
        let pending = action
        action = nil
        lock.unlock()
        pending?()
    }
}

private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func run(_ body: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !done else { return }
        done = true
        body()
    }
}

// her-messages step 1 (docs/briefs/her-messages.md): one short text drafted by the same on-device model, in a session
// of its own (the instructions are AmikaCore HerMessages.instructions; the one persona prompt stays LitePrompt's).
extension LiteAmika {
    /// The model's text for `prompt`, or nil: not available, refused, failed or empty. Never throws.
    nonisolated static func draftText(instructions: String, prompt: String) async -> String? {
        #if canImport(FoundationModels)
        let model = SystemLanguageModel.default
        guard case .available = model.availability else { return nil }
        let session = LanguageModelSession(instructions: instructions)
        let options = GenerationOptions(sampling: nil, temperature: nil, maximumResponseTokens: 120)
        do {
            let text = try await session.respond(to: prompt, options: options).content
            return text.isEmpty ? nil : text
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}
