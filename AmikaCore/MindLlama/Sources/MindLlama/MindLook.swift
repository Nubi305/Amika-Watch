import AmikaCore
import Foundation
import llama

// Her eyes on the phone (docs/briefs/phone-look.md): Gemma 3's vision projector (mmproj, downloaded with her mind)
// through llama.cpp's multimodal library, mtmd, the same b13004 build as her mind. One image at a time, in her own
// context: the projector turns the picture into 256 embeddings that are read where the prompt's marker is, then her
// words are sampled and streamed as any reply's (MindLlamaEngine.replyAfterPrefill), cancellable by the same Stop.
// - The image arrives as LookPixels: RGB pixels the app drew on the phone, downscaled to the model's side, with no
//   metadata (D-009). mtmd reads them as a bitmap; no file, no copy kept after the turn.
// - The projector runs where her mind runs: Metal when she is on the GPU (foreground), the CPU otherwise.

/// Thrown inside a MindLook prefill when Stop cut it.
struct MindLookAborted: Error {}

public enum MindLookError: Error, Equatable, CustomStringConvertible {
    /// The projector file is not there (not downloaded yet).
    case projectorMissing(String)
    /// llama.cpp could not read it as a projector for this model.
    case projectorLoadFailed(String)
    /// Her mind is not loaded: load it first.
    case mindNotLoaded
    /// The projector loaded but reads no images.
    case noVision
    /// The prompt has no image marker in it, or more than one (MindLook.marker).
    case marker(Int)
    /// mtmd's tokenize or its encode/decode of the chunks failed (its return code).
    case mtmd(stage: String, code: Int32)

    public var description: String {
        switch self {
        case .projectorMissing: "her eyes (the projector) are not on this iPhone yet"
        case .projectorLoadFailed: "her eyes (the projector) could not be read"
        case .mindNotLoaded: "her mind is not loaded"
        case .noVision: "the projector reads no images"
        case .marker(let n): "the prompt has \(n) image markers, not one"
        case .mtmd(let stage, let code): "mtmd \(stage) failed (\(code))"
        }
    }
}

/// What the last look cost, for the bench and the Lab (numbers only).
public struct MindLookTiming: Sendable, Equatable {
    /// Seconds from the call to the image's embeddings read into her context (the projector's encode and the
    /// decode of its tokens and the text around it).
    public var prefillSeconds: Double = 0
    /// Prompt positions read (the text and the image's tokens).
    public var promptTokens = 0
}

public final class MindLook: @unchecked Sendable {
    /// What the app writes where the picture goes in the person's message: mtmd puts the image there.
    public static var marker: String { String(cString: mtmd_default_marker()) }

    /// How many image markers `messages` hold: a look reads exactly one.
    public static func markers(in messages: [MindMessage]) -> Int {
        messages.reduce(0) { $0 + $1.content.components(separatedBy: marker).count - 1 }
    }

    public let engine: MindLlamaEngine
    public let projectorPath: String
    private let lock = NSLock()
    private var mtmd: OpaquePointer?
    /// Seconds the last load of the projector took (mtmd_init_from_file).
    public private(set) var loadSeconds: Double = 0
    public private(set) var lastTiming = MindLookTiming()

    public init(engine: MindLlamaEngine, projectorPath: String) {
        self.engine = engine
        self.projectorPath = projectorPath
    }

    deinit { if let mtmd { mtmd_free(mtmd) } }

    public var isLoaded: Bool { lock.lock(); defer { lock.unlock() }; return mtmd != nil }

    /// Reads the projector for the loaded mind, on the GPU when she is on it. Her mind must be loaded first.
    public func load(threads: Int) throws {
        lock.lock(); defer { lock.unlock() }
        if let mtmd { mtmd_free(mtmd); self.mtmd = nil }
        guard FileManager.default.fileExists(atPath: projectorPath) else { throw MindLookError.projectorMissing(projectorPath) }
        guard let compute = engine.loaded else { throw MindLookError.mindNotLoaded }
        MindLlamaEngine.backendInit()
        var params = mtmd_context_params_default()
        params.use_gpu = compute == .gpu
        params.n_threads = Int32(threads)
        params.print_timings = false
        params.warmup = false  // the first look pays its own graph; a load that does no work it may not need
        let started = Date()
        let made: OpaquePointer? = try engine.withModel { model in
            guard let model else { throw MindLookError.mindNotLoaded }
            return mtmd_init_from_file(projectorPath, model, params)
        }
        loadSeconds = Date().timeIntervalSince(started)
        guard let made else { throw MindLookError.projectorLoadFailed(projectorPath) }
        guard mtmd_support_vision(made) else { mtmd_free(made); throw MindLookError.noVision }
        mtmd = made
    }

    public func unload() {
        lock.lock(); defer { lock.unlock() }
        if let mtmd { mtmd_free(mtmd) }
        mtmd = nil
    }

    /// Ends the look in progress at its next step (the same flag as a reply's Stop).
    public func cancel() { engine.cancel() }

    /// Her reply to `request`, whose last message holds `MindLook.marker` once, where `image` goes. Streams like a
    /// reply; Stop cuts it. The image is downscaled to the model's side here if the app has not done it.
    public func reply(_ request: MindRequest, image: LookPixels, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        lock.lock(); defer { lock.unlock() }
        guard let mtmd else { throw MindLookError.projectorMissing(projectorPath) }
        guard let vocab = engine.tokenizer else { throw MindLookError.mindNotLoaded }
        let markers = Self.markers(in: request.messages)
        guard markers == 1 else { throw MindLookError.marker(markers) }
        let prompt = try vocab.render(request.messages, addAssistant: true, template: engine.config.chatTemplate)
        let pixels = image.downscaled()
        let started = Date()
        var timing = MindLookTiming()
        defer { lastTiming = timing }
        return try engine.replyAfterPrefill(request, prefill: { ctx in
            guard let bitmap = pixels.rgb.withUnsafeBufferPointer({
                mtmd_bitmap_init(UInt32(pixels.width), UInt32(pixels.height), $0.baseAddress)
            }) else { throw MindLookError.mtmd(stage: "bitmap", code: -1) }
            defer { mtmd_bitmap_free(bitmap) }
            guard let chunks = mtmd_input_chunks_init() else { throw MindLookError.mtmd(stage: "chunks", code: -1) }
            defer { mtmd_input_chunks_free(chunks) }
            let rc: Int32 = prompt.withCString { text in
                var input = mtmd_input_text(text: text, text_len: strlen(text), add_special: true, parse_special: true)
                var bitmaps: [OpaquePointer?] = [bitmap]
                return bitmaps.withUnsafeMutableBufferPointer { list in
                    list.baseAddress!.withMemoryRebound(to: OpaquePointer?.self, capacity: 1) {
                        mtmd_tokenize(mtmd, chunks, &input, $0, 1)
                    }
                }
            }
            guard rc == 0 else { throw MindLookError.mtmd(stage: "tokenize", code: rc) }
            let tokens = Int(mtmd_helper_get_n_tokens(chunks))
            guard tokens + request.sampling.maxTokens + 1 <= Int(engine.config.contextTokens) else {
                throw MindError.tooLong(tokens: tokens + request.sampling.maxTokens + 1, context: Int(engine.config.contextTokens))
            }
            if engine.abortRequested { throw MindLookAborted() }
            var past: llama_pos = 0
            let eval = mtmd_helper_eval_chunks(mtmd, ctx, chunks, 0, 0, Int32(llama_n_batch(ctx)), true, &past)
            if engine.abortRequested { throw MindLookAborted() }
            guard eval == 0 else { throw MindLookError.mtmd(stage: "eval", code: eval) }
            timing.prefillSeconds = Date().timeIntervalSince(started)
            timing.promptTokens = tokens
            return (tokens, past)
        }, onToken: onToken)
    }
}
