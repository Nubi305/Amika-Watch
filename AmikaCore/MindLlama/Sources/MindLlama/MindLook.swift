import AmikaCore
import Foundation
import llama

// Her eyes on the phone (docs/briefs/phone-look.md): Gemma 3's vision projector (mmproj, downloaded with her mind)
// through llama.cpp's multimodal library, mtmd, the same b13004 build as her mind. One image at a time, in her own
// context: the projector turns the picture into 256 embeddings that are read where the prompt's marker is, then her
// words are sampled and streamed as any reply's (MindLlamaEngine.replyAfterPrefillLocked), cancellable by the same Stop.
// - The image arrives as LookPixels: RGB pixels the app drew on the phone, downscaled to the model's side, with no
//   metadata (D-009). mtmd reads them as a bitmap; no file, no copy kept after the turn.
// - The projector runs where her mind runs: Metal when she is on the GPU (foreground), the CPU otherwise.

/// Thrown inside a look's prefill when Stop cut it.
struct MindLookAborted: Error {}

public enum MindLookError: Error, Equatable, CustomStringConvertible, LookTroubling {
    /// The projector file is not there (not downloaded yet), or no path was given.
    case projectorMissing(String)
    /// llama.cpp could not read it as a projector for this model.
    case projectorLoadFailed(String)
    /// Her mind is not loaded: load it first.
    case mindNotLoaded
    /// The projector loaded but reads no images.
    case noVision
    /// The prompt has no image marker in it, or more than one (MindLook.marker).
    case marker(Int)
    /// The picture has no pixels mtmd can read.
    case picture
    /// mtmd's tokenize or its encode/decode of the chunks failed (its return code).
    case mtmd(stage: String, code: Int32)

    public var description: String {
        switch self {
        case .projectorMissing: "her eyes (the projector) are not on this iPhone yet"
        case .projectorLoadFailed: "her eyes (the projector) could not be read"
        case .mindNotLoaded: "her mind is not loaded"
        case .noVision: "the projector reads no images"
        case .marker(let n): "the prompt has \(n) image markers, not one"
        case .picture: "the picture has no pixels to read"
        case .mtmd(let stage, let code): "mtmd \(stage) failed (\(code))"
        }
    }

    /// What the app says (AmikaCore LookTrouble): never this error's own text, which can hold a path.
    public var trouble: LookTrouble {
        switch self {
        case .projectorMissing: .noEyes(bytes: 0)
        case .picture: .unreadable
        default: .failed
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
    public init() {}
}

// MARK: - Her eyes inside the engine, under its lock

extension MindLlamaEngine {
    /// The projector file her eyes read (the app sets it once her eyes are downloaded; nil: she has none). A new path
    /// frees the eyes made from the old one. Their context is made at the first picture, for the model loaded then,
    /// and freed with that model (unload, a reload on the other compute, Delete All's forget does not touch it).
    public var projectorPath: String? {
        get { lock.lock(); defer { lock.unlock() }; return eyesPath }
        set {
            lock.lock(); defer { lock.unlock() }
            guard newValue != eyesPath else { return }
            freeEyesLocked()
            eyesPath = newValue
        }
    }

    /// Whether her eyes are made for the model loaded now.
    public var eyesLoaded: Bool { lock.lock(); defer { lock.unlock() }; return eyes != nil }
    /// Seconds the last making of her eyes took (mtmd_init_from_file).
    public var eyesLoadSeconds: Double { lock.lock(); defer { lock.unlock() }; return eyesLoadSecondsValue }
    public var lastLookTiming: MindLookTiming { lock.lock(); defer { lock.unlock() }; return lastLookTimingValue }

    /// Makes her eyes now for the loaded model (the bench times it; a look makes them itself when needed).
    public func loadEyes(threads: Int? = nil) throws {
        lock.lock(); defer { lock.unlock() }
        if let threads { eyesThreads = threads }
        freeEyesLocked()
        try loadEyesLocked()
    }

    public func unloadEyes() {
        lock.lock(); defer { lock.unlock() }
        freeEyesLocked()
    }

    func freeEyesLocked() {
        if let eyes { mtmd_free(eyes) }
        eyes = nil
        eyesCompute = nil
    }

    /// With `lock` held: mtmd's context on the compute her mind is loaded on (Metal in front, the CPU otherwise).
    func loadEyesLocked() throws {
        guard let path = eyesPath, FileManager.default.fileExists(atPath: path) else {
            throw MindLookError.projectorMissing(eyesPath ?? "")
        }
        guard let model, let compute = _loaded else { throw MindLookError.mindNotLoaded }
        Self.backendInit()
        var params = mtmd_context_params_default()
        params.use_gpu = compute == .gpu
        params.n_threads = Int32(max(1, eyesThreads))
        params.print_timings = false
        params.warmup = false  // the first look pays its own graph; a load that does no work it may not need
        let started = Date()
        let made = mtmd_init_from_file(path, model, params)
        eyesLoadSecondsValue = Date().timeIntervalSince(started)
        guard let made else { throw MindLookError.projectorLoadFailed(path) }
        guard mtmd_support_vision(made) else { mtmd_free(made); throw MindLookError.noVision }
        eyes = made
        eyesCompute = compute
    }

    /// Her reply to `request` with `image` read where its one marker is. Streams and stops as any reply.
    func look(_ request: MindRequest, image: LookPixels, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        lock.lock(); defer { lock.unlock() }
        // No eyes on this iPhone is said first: it is the one the person can fix (download them).
        guard let path = eyesPath, FileManager.default.fileExists(atPath: path) else {
            throw MindLookError.projectorMissing(eyesPath ?? "")
        }
        guard _loaded != nil, let vocab else { throw MindLookError.mindNotLoaded }
        if eyes == nil || eyesCompute != _loaded {
            freeEyesLocked()
            try loadEyesLocked()
        }
        guard let mtmd = eyes else { throw MindLookError.projectorMissing(eyesPath ?? "") }
        let markers = MindLook.markers(in: request.messages)
        guard markers == 1 else { throw MindLookError.marker(markers) }
        let prompt = try vocab.render(request.messages, addAssistant: true, template: config.chatTemplate)
        let pixels = image.downscaled()
        guard pixels.width > 0, pixels.height > 0, pixels.rgb.count == pixels.width * pixels.height * 3 else {
            throw MindLookError.picture
        }
        let started = Date()
        var timing = MindLookTiming()
        defer { lastLookTimingValue = timing }
        let contextTokens = Int(config.contextTokens)
        return try replyAfterPrefillLocked(request, prefill: { ctx in
            let made: OpaquePointer? = pixels.rgb.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return nil }
                return mtmd_bitmap_init(UInt32(pixels.width), UInt32(pixels.height), base)
            }
            guard let bitmap = made else { throw MindLookError.mtmd(stage: "bitmap", code: -1) }
            defer { mtmd_bitmap_free(bitmap) }
            guard let chunks = mtmd_input_chunks_init() else { throw MindLookError.mtmd(stage: "chunks", code: -1) }
            defer { mtmd_input_chunks_free(chunks) }
            let rc: Int32 = prompt.withCString { text in
                var input = mtmd_input_text(text: text, text_len: strlen(text), add_special: true, parse_special: true)
                var bitmaps: [OpaquePointer?] = [bitmap]
                return bitmaps.withUnsafeMutableBufferPointer { list -> Int32 in
                    guard let base = list.baseAddress else { return -1 }
                    return base.withMemoryRebound(to: OpaquePointer?.self, capacity: 1) {
                        mtmd_tokenize(mtmd, chunks, &input, $0, 1)
                    }
                }
            }
            guard rc == 0 else { throw MindLookError.mtmd(stage: "tokenize", code: rc) }
            let tokens = Int(mtmd_helper_get_n_tokens(chunks))
            guard tokens + request.sampling.maxTokens + 1 <= contextTokens else {
                throw MindError.tooLong(tokens: tokens + request.sampling.maxTokens + 1, context: contextTokens)
            }
            if self.abortRequested { throw MindLookAborted() }
            var past: llama_pos = 0
            let eval = mtmd_helper_eval_chunks(mtmd, ctx, chunks, 0, 0, Int32(llama_n_batch(ctx)), true, &past)
            if self.abortRequested { throw MindLookAborted() }
            guard eval == 0 else { throw MindLookError.mtmd(stage: "eval", code: eval) }
            timing.prefillSeconds = Date().timeIntervalSince(started)
            timing.promptTokens = tokens
            return (tokens, past)
        }, onToken: onToken)
    }
}

/// Her eyes as one object, for the bench and the tests: the engine's own eyes underneath (a reply with
/// `MindRequest.image` set reads the picture the same way, which is how the app's governor runs a look).
public final class MindLook: @unchecked Sendable {
    /// What the app writes where the picture goes in the person's message: mtmd puts the image there.
    public static var marker: String { String(cString: mtmd_default_marker()) }

    /// How many image markers `messages` hold: a look reads exactly one.
    public static func markers(in messages: [MindMessage]) -> Int {
        messages.reduce(0) { $0 + $1.content.components(separatedBy: marker).count - 1 }
    }

    public let engine: MindLlamaEngine
    public let projectorPath: String

    public init(engine: MindLlamaEngine, projectorPath: String) {
        self.engine = engine
        self.projectorPath = projectorPath
        engine.projectorPath = projectorPath
    }

    public var isLoaded: Bool { engine.eyesLoaded }
    public var loadSeconds: Double { engine.eyesLoadSeconds }
    public var lastTiming: MindLookTiming { engine.lastLookTiming }

    /// Reads the projector for the loaded mind, on the GPU when she is on it. Her mind must be loaded first.
    public func load(threads: Int) throws {
        engine.projectorPath = projectorPath
        try engine.loadEyes(threads: threads)
    }

    public func unload() { engine.unloadEyes() }

    /// Ends the look in progress at its next step (the same flag as a reply's Stop).
    public func cancel() { engine.cancel() }

    /// Her reply to `request`, whose last message holds `MindLook.marker` once, where `image` goes.
    public func reply(_ request: MindRequest, image: LookPixels, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        engine.projectorPath = projectorPath
        var asked = request
        asked.image = image
        return try engine.reply(asked, onToken: onToken)
    }
}
