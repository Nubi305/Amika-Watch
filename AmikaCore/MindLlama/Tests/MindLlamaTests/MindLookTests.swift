import AmikaCore
import Foundation
import Testing
@testable import MindLlama

// Her eyes on the phone (MindLook, docs/briefs/phone-look.md). The pictures are made up (LookMadeUp: shapes, never a
// photo of anyone). The look itself needs her GGUF and Gemma 3's projector (tools/mind/fetch_test_models.sh full);
// without them only the mechanics run, unless AMIKA_MIND_REQUIRE_MODELS=1, where their absence fails.

extension TestModels {
    /// Gemma 3 4B's vision projector, the file the phone downloads with her mind (PhoneModels "eyes").
    static let projector = folder.appendingPathComponent("mmproj-model-f16.gguf").path
    static var eyesPresent: Bool {
        FileManager.default.fileExists(atPath: her) && FileManager.default.fileExists(atPath: projector)
    }
}

@Suite("MindLook: her eyes' mechanics", .serialized)
struct MindLookMechanicsTests {
    @Test func theMarkerIsMtmdsOwnAndCountedInEveryMessage() {
        #expect(MindLook.marker == "<__media__>")
        let one = [MindMessage(role: "system", content: "Be kind."), MindMessage(role: "user", content: "\(MindLook.marker) look")]
        #expect(MindLook.markers(in: one) == 1)
        #expect(MindLook.markers(in: [MindMessage(role: "user", content: "no picture")]) == 0)
        #expect(MindLook.markers(in: [MindMessage(role: "user", content: "\(MindLook.marker)\(MindLook.marker)")]) == 2)
    }

    @Test func aMissingProjectorSaysSoBeforeAnythingLoads() throws {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: "/nonexistent.gguf", modelSHA256: "", stateFolder: nil))
        let eyes = MindLook(engine: e, projectorPath: "/nonexistent/mmproj.gguf")
        #expect(throws: MindLookError.projectorMissing("/nonexistent/mmproj.gguf")) { try eyes.load(threads: 1) }
        #expect(!eyes.isLoaded)
        #expect(throws: MindLookError.projectorMissing("/nonexistent/mmproj.gguf")) {
            try eyes.reply(MindRequest(messages: [], prefixCount: 0, sampling: MindSampling()), image: LookMadeUp.dark()) { _ in true }
        }
    }

    @Test(.enabled(if: TestModels.present))
    func theProjectorWaitsForHerMind() throws {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: nil))
        let eyes = MindLook(engine: e, projectorPath: TestModels.tiny)  // a file that is there; her mind is not loaded
        #expect(throws: MindLookError.mindNotLoaded) { try eyes.load(threads: 1) }
    }

    @Test(.enabled(if: TestModels.present))
    func aFileThatIsNoProjectorIsRefused() throws {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: TestModels.tiny, modelSHA256: TestModels.tinySHA, stateFolder: nil,
                                                        contextTokens: 256, batchTokens: 64))
        try e.load(compute: .cpu, threads: 1)
        defer { e.unload() }
        let eyes = MindLook(engine: e, projectorPath: TestModels.tiny)  // a language model's GGUF, not a projector
        #expect(throws: MindLookError.projectorLoadFailed(TestModels.tiny)) { try eyes.load(threads: 1) }
        #expect(!eyes.isLoaded)
    }

    @Test func modelsArePresentWhenRequired() {
        if TestModels.required {
            #expect(TestModels.eyesPresent, "run tools/mind/fetch_test_models.sh full")
        }
    }
}

/// Her GGUF and its projector on the CPU: about a minute a look on four cores (the projector's encode is most of it).
@Suite("MindLook: she sees a made-up picture", .serialized, .enabled(if: TestModels.eyesPresent))
struct MindLookSeesTests {
    static func eyes() throws -> (MindLlamaEngine, MindLook) {
        let e = MindLlamaEngine(config: MindLlamaConfig(modelPath: TestModels.her, modelSHA256: TestModels.herSHA, stateFolder: nil,
                                                        contextTokens: 1024, batchTokens: 512))
        try e.load(compute: .cpu, threads: max(2, ProcessInfo.processInfo.activeProcessorCount))
        let eyes = MindLook(engine: e, projectorPath: TestModels.projector)
        try eyes.load(threads: max(2, ProcessInfo.processInfo.activeProcessorCount))
        return (e, eyes)
    }

    static func describe(max: Int) -> MindRequest {
        var sampling = MindSampling(temperature: 0, maxTokens: max)
        sampling.seed = 1
        return MindRequest(messages: [MindMessage(role: "user", content: "\(MindLook.marker)\nDescribe this picture in one plain sentence.")],
                           prefixCount: 0, sampling: sampling)
    }

    @Test func sheDescribesTheMeadowStreamingAndHerNextTextTurnStartsClean() throws {
        let (e, eyes) = try Self.eyes()
        defer { eyes.unload(); e.unload() }
        var pieces: [String] = []
        let (counts, stop) = try eyes.reply(Self.describe(max: 40), image: LookMadeUp.meadow()) { pieces.append($0); return true }
        let text = pieces.joined().lowercased()
        print("MindLook meadow:", text.replacingOccurrences(of: "\n", with: " "), String(format: "(first token %.0f ms)", counts.firstTokenMs))
        #expect(pieces.count > 1)  // streamed, not one block at the end
        #expect(stop == .end || stop == .length)
        #expect(LookMadeUp.meadowWords.contains { text.contains($0) }, "\(text)")
        #expect(counts.promptTokens > 256)  // Gemma 3 reads an image as 256 tokens, plus the words around it
        #expect(e.heldTokens == 0)  // nothing of the picture is kept for the next turn
        // A text turn after it reads from a clean context and answers.
        var after = ""
        let (_, next) = try e.reply(MindRequest(messages: [MindMessage(role: "user", content: "Say hello.")], prefixCount: 0,
                                                sampling: MindSampling(temperature: 0, maxTokens: 8))) { after += $0; return true }
        #expect(next != .stopped && !after.isEmpty)
    }

    @Test func stopCutsALookAndTheFlagClearsForTheNext() throws {
        let (e, eyes) = try Self.eyes()
        defer { eyes.unload(); e.unload() }
        // A Stop before the projector runs: nothing is read and no words come.
        eyes.cancel()
        var words = 0
        let (_, cut) = try eyes.reply(Self.describe(max: 40), image: LookMadeUp.meadow()) { _ in words += 1; return true }
        #expect(cut == .stopped && words == 0)
        // onToken returning false (barge-in) ends it after the first words.
        let (_, barged) = try eyes.reply(Self.describe(max: 40), image: LookMadeUp.meadow()) { _ in words += 1; return words < 2 }
        #expect(barged == .stopped && words == 2)
    }

    @Test func aRequestWithoutOneMarkerIsRefused() throws {
        let (e, eyes) = try Self.eyes()
        defer { eyes.unload(); e.unload() }
        let none = MindRequest(messages: [MindMessage(role: "user", content: "no picture here")], prefixCount: 0, sampling: MindSampling())
        #expect(throws: MindLookError.marker(0)) { try eyes.reply(none, image: LookMadeUp.meadow()) { _ in true } }
    }
}
