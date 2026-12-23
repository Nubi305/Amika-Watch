import AmikaCore
import Foundation
import llama

// Her mind on llama.cpp (docs/briefs/phone-mind.md). The same file runs on the iPhone (the XCFramework, Metal in
// the foreground), on a Mac (the runner proxy, CPU) and on Linux (CI, CPU): the GGUF the eval scores is the GGUF
// the phone runs, through the same code.
// - Her messages are rendered with the GGUF's own chat template (llama_chat_apply_template) and tokenized by the
//   GGUF's own tokenizer, BOS and special tokens as Ollama does.
// - Her fixed prefix (persona, examples) is read once and saved with llama_state_seq_save_file under a key of the
//   model's SHA-256, the prefix tokens' SHA-256, this build and the KV layout (MindPrefixKey). Each Talk restores it
//   and reads only the new tokens; llama.cpp's own counter (n_p_eval) says how many were read.
// - Stop and resign-active cut a reply through llama.cpp's abort callback (MindGovernor decides when).
// - The CPU engine loads with an empty device list: no GPU device is ever touched, so a background turn cannot
//   start Metal work (F-phone-01).

/// The engine's settings. The context is 4K, as the eval's num_ctx (testkit character `--num-ctx 4096`).
public struct MindLlamaConfig: Sendable {
    public var modelPath: String
    /// The GGUF's SHA-256 (from its pinned download): part of the prefix state's key.
    public var modelSHA256: String
    /// Where the prefix state is saved (Application Support/Mind on the iPhone). nil: never saved or restored.
    public var stateFolder: URL?
    public var contextTokens: Int32
    public var batchTokens: Int32
    /// llama.cpp's build: part of the prefix state's key (its state format can change between builds).
    public var engineTag: String
    /// Let llama.cpp repack CPU weights into its own buffers (faster on some CPUs; costs RAM the size of them).
    public var cpuRepack: Bool
    /// Keep every cell of the sliding-window layers (llama.cpp's swa_full): more KV memory.
    public var swaFull: Bool = false
    /// How her messages become text (MindChatTemplate): by default the format her GGUF's own template names,
    /// resolved once at load (Ollama's gemma3 for gemma3, Gemma 4's, Qwen3.5's; MindChatTemplate.detect). Settable:
    /// MindBench and PhoneEval may force one.
    public var chatTemplate: MindChatTemplate = .auto
    /// Keep the context's KV after a reply and, on the next, read only what follows the longest common prefix with
    /// it (llama.cpp server's reuse). On since D-403: with it on, phone-eval's run (a54aedc3) met every eval bar within
    /// reuse off's spread (held-out, week, follow-up, memory-long, crisis; 168/168 Swift replies the same), her first
    /// token on turns 2 and later at 0.44x / 0.47x of reuse off's, peak memory within + 10% (D-381, F-mind-29/30).
    /// Greedy replies on gemma can differ from a fresh read (counted, F-mind-29); off reads every turn from the restore.
    public var reuseAcrossTurns = true
    /// A request with no prefix (the learn call) runs in a second sequence of the same context, so her conversation's
    /// KV in the first stays for cross-turn reuse. The KV is shared by both (unified), and llama.cpp sizes the
    /// sliding-window cache for two sequences (about 1,024 more cells). Off by default; D-381's eval decides it.
    public var sideSequence = false
    /// With sideSequence: 0 runs the learn call in a second sequence of her context, as above. N > 0 runs it in a
    /// context of its own, N tokens, on the same model, and leaves her context as it is with one sequence. llama.cpp
    /// b13004 cannot size one sequence of a context apart from another: a unified KV sizes its sliding-window cache
    /// for n_swa x n_seq_max + n_ubatch cells (gemma3 4B: 1,024 more cells in 29 layers, 266 -> 388 MB, Mind run
    /// 47581414656), and a split KV gives every sequence n_ctx / n_seq_max. A learn call that does not fit in N with
    /// its whole reply runs in her context's first sequence, as with sideSequence off.
    public var sideContextTokens: Int32 = 0

    public init(modelPath: String, modelSHA256: String, stateFolder: URL?, contextTokens: Int32 = 4096,
                batchTokens: Int32 = 512, engineTag: String = MindLlamaConfig.llamaBuild, cpuRepack: Bool = false) {
        self.cpuRepack = cpuRepack
        self.modelPath = modelPath
        self.modelSHA256 = modelSHA256
        self.stateFolder = stateFolder
        self.contextTokens = contextTokens
        self.batchTokens = batchTokens
        self.engineTag = engineTag
    }

    /// The llama.cpp release this engine is built and pinned against.
    public static let llamaBuild = "b13004"

    /// What shapes the saved KV beyond the model and the tokens.
    var layout: String { "ctx\(contextTokens)-ub\(batchTokens)-f16" + (swaFull ? "-swafull" : "") }
}

/// llama.cpp's log, kept for the budget's numbers (KV and compute buffer sizes) and for failures.
final class MindLlamaLog: @unchecked Sendable {
    static let shared = MindLlamaLog()
    private let lock = NSLock()
    private var text = ""
    /// Bytes cut from the front so far: marks count from the start of the whole log, so a cut between a mark and
    /// `since` (a big model's load logs past the cap) loses only what was cut, not everything after the mark.
    private var dropped = 0
    /// The buffer-size lines (KV, compute) with where they start in the whole log, kept apart from the cut: gemma's
    /// load logs past the cap after its KV lines, so the cut dropped them and its budget read KV 0 (F-mind-27).
    private var sizes: [(at: Int, line: String)] = []
    private var installed = false

    func install() {
        lock.lock(); defer { lock.unlock() }
        guard !installed else { return }
        installed = true
        llama_log_set({ _, message, _ in
            guard let message else { return }
            MindLlamaLog.shared.append(String(cString: message))
        }, nil)
        // mtmd (her eyes, MindLook) logs apart from llama.cpp: into the same log, not stderr.
        mtmd_helper_log_set({ _, message, _ in
            guard let message else { return }
            MindLlamaLog.shared.append(String(cString: message))
        }, nil)
    }

    func append(_ line: String) {
        lock.lock(); defer { lock.unlock() }
        if line.contains("buffer size =") {
            sizes.append((dropped + text.utf8.count, line))
            if sizes.count > 1000 { sizes.removeFirst(sizes.count - 1000) }
        }
        text += line
        if text.utf8.count > MindLlamaLog.cap {
            let kept = String(decoding: Array(text.utf8).suffix(MindLlamaLog.cap / 2), as: UTF8.self)
            dropped += text.utf8.count - kept.utf8.count
            text = kept
        }
    }

    static let cap = 200_000

    /// Everything logged since `mark` (a value of `mark()`) that is still kept.
    func mark() -> Int { lock.lock(); defer { lock.unlock() }; return dropped + text.utf8.count }
    /// The buffer-size lines logged since `mark`, cut or not.
    func sizeLines(since mark: Int) -> String {
        lock.lock(); defer { lock.unlock() }
        return sizes.filter { $0.at >= mark }.map(\.line).joined()
    }

    func since(_ mark: Int) -> String {
        lock.lock(); defer { lock.unlock() }
        let bytes = Array(text.utf8)
        let start = max(0, mark - dropped)
        return start < bytes.count ? String(decoding: bytes[start...], as: UTF8.self) : ""
    }
}

/// The abort flag llama.cpp polls while it computes (set from any thread).
final class MindAbortFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    func clear() { lock.lock(); value = false; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}

/// A GGUF's tokenizer and chat template. Loaded alone (vocab only, no weights) for the token tests, or from the
/// engine's model.
public final class MindLlamaVocab: @unchecked Sendable {
    let vocab: OpaquePointer
    let template: String?
    /// The format `.auto` renders for this GGUF (MindChatTemplate.detect on its own template), resolved at load.
    public let detected: MindChatTemplate
    private let ownedModel: OpaquePointer?

    init(model: OpaquePointer, owned: Bool) {
        vocab = llama_model_get_vocab(model)!
        template = llama_model_chat_template(model, nil).map { String(cString: $0) }
        detected = MindChatTemplate.detect(ggufTemplate: template)
        ownedModel = owned ? model : nil
    }

    /// The tokenizer and template of the GGUF at `path`, without its weights.
    public convenience init(vocabOnlyFrom path: String) throws {
        MindLlamaEngine.backendInit()
        guard FileManager.default.fileExists(atPath: path) else { throw MindError.modelMissing(path) }
        var params = llama_model_default_params()
        params.vocab_only = true
        params.load_mode = LLAMA_LOAD_MODE_MMAP
        guard let model = llama_model_load_from_file(path, params) else { throw MindError.loadFailed(path) }
        self.init(model: model, owned: true)
    }

    deinit {
        if let ownedModel { llama_model_free(ownedModel) }
    }

    /// Her messages as the model reads them, her reply opened when `addAssistant`: by default the format the GGUF's
    /// own template names (`.auto`: Ollama's gemma3 template for gemma3, token parity with the eval; Gemma 4's;
    /// Qwen3.5's), or one given, or the GGUF's own as llama.cpp renders it (`.gguf`).
    public func render(_ messages: [MindMessage], addAssistant: Bool, template format: MindChatTemplate = .auto) throws -> String {
        let format = format == .auto ? detected : format
        if let text = format.render(messages, openReply: addAssistant) { return text }
        let roles = messages.map { strdup($0.role) }
        let contents = messages.map { strdup($0.content) }
        defer { (roles + contents).forEach { free($0) } }
        var chat = (0..<messages.count).map { llama_chat_message(role: UnsafePointer(roles[$0]), content: UnsafePointer(contents[$0])) }
        var capacity = Int32(max(1024, messages.reduce(0) { $0 + $1.content.utf8.count + $1.role.utf8.count } * 2 + 256))
        while true {
            var buffer = [CChar](repeating: 0, count: Int(capacity))
            let n = llama_chat_apply_template(template, &chat, chat.count, addAssistant, &buffer, capacity)
            if n < 0 { throw MindError.loadFailed("the GGUF's chat template is not one llama.cpp renders") }
            if n < capacity {
                return String(decoding: buffer.prefix(Int(n)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
            }
            capacity = n + 1
        }
    }

    /// Token ids for `text`, BOS added and special tokens (<start_of_turn>, ...) read as themselves: what Ollama's
    /// runner does with a rendered prompt.
    public func tokenize(_ text: String, addSpecial: Bool = true) -> [Int32] {
        let utf8 = Array(text.utf8CString.dropLast())
        var capacity = Int32(utf8.count + 8)
        while true {
            var out = [llama_token](repeating: 0, count: Int(capacity))
            let n = utf8.withUnsafeBufferPointer { llama_tokenize(vocab, $0.baseAddress, Int32(utf8.count), &out, capacity, addSpecial, true) }
            if n >= 0 { return Array(out.prefix(Int(n))) }
            capacity = -n
        }
    }

    /// The bytes of one token (a piece can be part of a UTF-8 character).
    func pieceBytes(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 64)
        var n = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        if n < 0 {
            buffer = [CChar](repeating: 0, count: Int(-n))
            n = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        }
        return buffer.prefix(Int(max(0, n))).map { UInt8(bitPattern: $0) }
    }

    func isEndOfGeneration(_ token: llama_token) -> Bool { llama_vocab_is_eog(vocab, token) }
}

/// Her mind on llama.cpp: one model, her context (and the learn call's own, with sideContextTokens). Calls come from
/// MindGovernor, one at a time.
public final class MindLlamaEngine: MindEngine, @unchecked Sendable {
    public let config: MindLlamaConfig
    let lock = NSLock()
    private let abortFlag = MindAbortFlag()
    /// Set by cancelLoad: llama.cpp's load progress callback ends the load in progress.
    private let loadAbort = MindAbortFlag()
    private(set) var model: OpaquePointer?
    private(set) var context: OpaquePointer?
    private var batch: OpaquePointer?
    /// The learn call's own context and batch (sideContextTokens > 0), on the same model; nil otherwise.
    private var sideContext: OpaquePointer?
    private var sideBatch: OpaquePointer?
    private(set) var vocab: MindLlamaVocab?
    private(set) var _loaded: MindCompute?
    /// Her eyes (MindLook.swift), under `lock`: mtmd's context for the model loaded now, freed before that model is
    /// (mtmd holds the model's pointer), with the projector file it reads and what it was made on.
    var eyes: OpaquePointer?
    var eyesCompute: MindCompute?
    var eyesPath: String?
    var eyesThreads = 4
    var eyesLoadSecondsValue: Double = 0
    var lastLookTimingValue = MindLookTiming()
    private var prefixMemo: (messages: [MindMessage], tokens: [Int32])?
    /// The tokens the context's KV holds now, at positions 0..<count (cross-turn reuse); empty when unknown.
    private var held: [Int32] = []
    /// What the last reply did with the prefix.
    public private(set) var lastPrefixUse: MindPrefixUse = .none
    /// The loaded model's buffers are on Metal (llama.cpp's load log said so); false on the CPU.
    public private(set) var onMetal: Bool? = false
    /// The last reply as it ran (MindEngine.lastTurn): nil before one and after one that threw.
    public private(set) var lastTurn: MindTurnRecord?
    /// The static budget of the loaded model: weights (llama_model_size), KV and compute (llama.cpp's own log).
    public private(set) var budget: MindBudget?
    /// The loaded model's static budget in bytes (weights mmapped, KV, compute buffers); nil when not loaded.
    public var residentBytes: Int64? { loaded == nil ? nil : budget?.totalBytes }
    /// Seconds the last reply's prefix restore took (reading the state file); 0 when it restored nothing.
    public private(set) var lastRestoreSeconds: Double = 0
    /// Seconds the last reply spent reading its prompt tokens into the cache after any restore (the new tokens when
    /// restored, all of them when cold): first token = render and tokenize + restore + this + the first sample.
    public private(set) var lastPrefillSeconds: Double = 0
    /// Cross-turn reuse's own cost in the last reply: finding the common prefix and dropping the KV past it (seq_rm).
    public private(set) var lastKeepSeconds: Double = 0
    /// The last reply ran in the second sequence or the side context (sideSequence: the learn call), leaving her
    /// context's KV as it was.
    public private(set) var lastSideSequence = false
    /// The prompt read as llama.cpp timed it (its perf counter t_p_eval), against lastPrefillSeconds' wall clock.
    public private(set) var lastLlamaPrefillMs: Double = 0
    /// Tokens the last reply kept from the reply before it (cross-turn reuse); 0 when it kept none.
    public private(set) var lastReusedTokens = 0
    /// The tokens the last reply sampled (her words as llama.cpp chose them, the end of turn left out).
    public private(set) var lastReplyTokens: [Int32] = []
    /// How many of the last request's oldest messages after her prefix were left out so the reply had room (B-7).
    public private(set) var lastDroppedMessages = 0
    /// Bytes of the prefix state file.
    public private(set) var prefixStateBytes: Int64 = 0
    /// Keep the logits the prompt ends with (parity checks: how close a restored prefix is to a cold read).
    public var keepPromptLogits = false
    public private(set) var promptLogits: [Float] = []
    public var keepPrefixState = false
    public private(set) var prefixState: [UInt8] = []

    public init(config: MindLlamaConfig) {
        self.config = config
    }

    deinit { freeAll() }

    private static let backendOnce: Void = {
        MindLlamaLog.shared.install()
        llama_backend_init()
    }()

    static func backendInit() { _ = backendOnce }

    public var loaded: MindCompute? { lock.lock(); defer { lock.unlock() }; return _loaded }

    /// The tokenizer and template of the loaded model.
    public var tokenizer: MindLlamaVocab? { lock.lock(); defer { lock.unlock() }; return vocab }
    /// The context's size in tokens (llama_n_ctx) and the bytes of the KV its sequence holds now (llama.cpp's size of
    /// that sequence's state: the cells in use, keys and values); nil when no model is loaded. For the bench's report.
    public var contextSize: (tokens: Int, heldBytes: Int64)? {
        lock.lock(); defer { lock.unlock() }
        guard let context else { return nil }
        return (Int(llama_n_ctx(context)), Int64(llama_state_seq_get_size(context, 0)))
    }

    public func load(compute: MindCompute, threads: Int) throws {
        lock.lock(); defer { lock.unlock() }
        freeAll()
        eyesThreads = threads
        Self.backendInit()
        guard FileManager.default.fileExists(atPath: config.modelPath) else { throw MindError.modelMissing(config.modelPath) }
        let mark = MindLlamaLog.shared.mark()
        loadAbort.clear()
        var mparams = llama_model_default_params()
        // Resign-active cancels a GPU load (MindGovernor): llama.cpp stops loading when this returns false.
        mparams.progress_callback = { _, data in
            guard let data else { return true }
            return !Unmanaged<MindAbortFlag>.fromOpaque(data).takeUnretainedValue().isSet
        }
        mparams.progress_callback_user_data = Unmanaged.passUnretained(loadAbort).toOpaque()
        mparams.load_mode = LLAMA_LOAD_MODE_MMAP  // the weights stay in the file's pages: iOS can drop and reread them
        // Repacking copies CPU weights into the app's own memory (faster on some CPUs, but dirty memory a
        // suspended app is evicted for): off unless asked.
        mparams.use_extra_bufts = config.cpuRepack
        var loadedModel: OpaquePointer?
        switch compute {
        case .gpu:
            mparams.n_gpu_layers = 999
            loadedModel = llama_model_load_from_file(config.modelPath, mparams)
        case .cpu:
            // An empty device list: the model and its context use the CPU backend only, never Metal.
            mparams.n_gpu_layers = 0
            var none: [ggml_backend_dev_t?] = [nil]
            loadedModel = none.withUnsafeMutableBufferPointer { devices in
                mparams.devices = devices.baseAddress
                return llama_model_load_from_file(config.modelPath, mparams)
            }
        }
        guard let loadedModel else { throw MindError.loadFailed(config.modelPath) }
        var cparams = llama_context_default_params()
        cparams.n_ctx = UInt32(config.contextTokens)
        cparams.n_batch = UInt32(config.batchTokens)
        cparams.n_ubatch = UInt32(config.batchTokens)
        let secondSequence = config.sideSequence && config.sideContextTokens <= 0
        cparams.n_seq_max = secondSequence ? 2 : 1
        cparams.kv_unified = secondSequence  // one KV of n_ctx cells for both sequences, not n_ctx / 2 each
        cparams.n_threads = Int32(threads)
        cparams.n_threads_batch = Int32(threads)
        cparams.offload_kqv = compute == .gpu
        cparams.op_offload = compute == .gpu
        cparams.swa_full = config.swaFull
        cparams.no_perf = false
        guard let ctx = llama_init_from_model(loadedModel, cparams) else {
            llama_model_free(loadedModel)
            throw MindError.loadFailed("llama.cpp could not make a context")
        }
        llama_set_abort_callback(ctx, { data in
            guard let data else { return false }
            return Unmanaged<MindAbortFlag>.fromOpaque(data).takeUnretainedValue().isSet
        }, Unmanaged.passUnretained(abortFlag).toOpaque())
        guard let newBatch = llama_batch_ext_init(ctx) else {
            llama_free(ctx)
            llama_model_free(loadedModel)
            throw MindError.loadFailed("llama.cpp could not make a batch")
        }
        var newSide: (ctx: OpaquePointer, batch: OpaquePointer)?
        if config.sideSequence && config.sideContextTokens > 0 {
            var sparams = cparams
            sparams.n_ctx = UInt32(config.sideContextTokens)
            // Her batch size, so the learn call's words are the ones it writes today in her context (a smaller batch
            // sums in another order: at 128 its JSON changed, while its compute buffer, reserved for a batch of
            // outputs of gemma's 262K vocabulary, fell from 564 to 141 MB on Linux; F-phone-mind-80402).
            sparams.n_batch = UInt32(min(config.batchTokens, config.sideContextTokens))
            sparams.n_ubatch = sparams.n_batch
            sparams.n_seq_max = 1
            sparams.kv_unified = false
            guard let sctx = llama_init_from_model(loadedModel, sparams) else {
                llama_batch_ext_free(newBatch)
                llama_free(ctx)
                llama_model_free(loadedModel)
                throw MindError.loadFailed("llama.cpp could not make the side context")
            }
            llama_set_abort_callback(sctx, { data in
                guard let data else { return false }
                return Unmanaged<MindAbortFlag>.fromOpaque(data).takeUnretainedValue().isSet
            }, Unmanaged.passUnretained(abortFlag).toOpaque())
            guard let sbatch = llama_batch_ext_init(sctx) else {
                llama_free(sctx)
                llama_batch_ext_free(newBatch)
                llama_free(ctx)
                llama_model_free(loadedModel)
                throw MindError.loadFailed("llama.cpp could not make a batch")
            }
            newSide = (sctx, sbatch)
        }
        let newVocab = MindLlamaVocab(model: loadedModel, owned: false)
        if config.chatTemplate == .gguf {
            // a template llama.cpp cannot render fails here, at load, not at her first reply
            do { _ = try newVocab.render([MindMessage(role: "user", content: "Hi")], addAssistant: true, template: .gguf) } catch {
                if let newSide { llama_batch_ext_free(newSide.batch); llama_free(newSide.ctx) }
                llama_batch_ext_free(newBatch)
                llama_free(ctx)
                llama_model_free(loadedModel)
                throw error
            }
        }
        model = loadedModel
        context = ctx
        batch = newBatch
        sideContext = newSide?.ctx
        sideBatch = newSide?.batch
        vocab = newVocab
        _loaded = compute
        let sizeLines = MindLlamaLog.shared.sizeLines(since: mark)
        let sizes = MindBudget.fromLlamaLog(sizeLines)
        onMetal = compute == .gpu ? MindBudget.metalReadFromLlamaLog(sizeLines) : false
        budget = MindBudget(weightsBytes: Int64(llama_model_size(loadedModel)), kvBytes: sizes.kv, computeBytes: sizes.compute)
    }

    public func unload() {
        lock.lock(); defer { lock.unlock() }
        freeAll()
    }

    private func freeAll() {
        freeEyesLocked()  // before the model: mtmd's context holds its pointer
        onMetal = false
        if let sideBatch { llama_batch_ext_free(sideBatch) }
        if let sideContext { llama_free(sideContext) }
        sideBatch = nil
        sideContext = nil
        if let batch { llama_batch_ext_free(batch) }
        if let context { llama_free(context) }
        vocab = nil
        if let model { llama_model_free(model) }
        batch = nil
        context = nil
        model = nil
        _loaded = nil
        prefixMemo = nil
        held = []
    }

    public func cancel() { abortFlag.set() }

    /// Ends a load in progress at llama.cpp's next progress callback (it then throws loadFailed). Takes no lock.
    public func cancelLoad() { loadAbort.set() }

    /// A cancel that came after the reply ended (the governor calls this once the reply has left): forgotten.
    public func clearCancel() { abortFlag.clear() }

    /// For the bench's cost split (MindBench reusecost): keep only the first `n` held tokens, dropping the KV past
    /// them, so the same next prompt can be read again from the same live cells. False when it holds fewer.
    public func rewind(to n: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let context, n <= held.count, llama_memory_seq_rm(llama_get_memory(context), 0, llama_pos(n), -1) else { return false }
        held = Array(held.prefix(n))
        return true
    }

    /// Forgets what the KV holds: the next reply clears it and restores her prefix, as with reuse off.
    public func forgetHeld() {
        lock.lock(); defer { lock.unlock() }
        held = []
    }

    /// Delete All (review P-2): nothing of her last prompt stays in this process. The KV (both sequences) is cleared
    /// and the tokens, prompt logits and prefix state held for it go; the model stays loaded (it holds only its
    /// weights). The state files are the app's to delete (PhoneMindFiles); MindGovernor.forget calls this once no
    /// reply is inside the engine.
    public func forget() {
        lock.lock(); defer { lock.unlock() }
        if let context { llama_memory_clear(llama_get_memory(context), true) }
        if let sideContext { llama_memory_clear(llama_get_memory(sideContext), true) }
        held = []
        lastReplyTokens = []
        promptLogits = []
        prefixState = []
        prefixStateBytes = 0
    }

    /// llama.cpp's own line of what this build of it uses on this CPU (NEON, DOTPROD, I8MM, ... = 1 or 0): the bench
    /// prints it, so a slice built without a feature shows itself (the simulator slice, run 47536376540).
    public static var systemInfo: String {
        backendInit()
        return String(cString: llama_print_system_info())
    }

    /// How many tokens the KV holds for cross-turn reuse (0 when the next reply starts clean).
    public var heldTokens: Int { lock.lock(); defer { lock.unlock() }; return held.count }

    private struct Aborted: Error {}

    public func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        // A picture: her eyes read it with the prompt (MindLook.swift), then her words are sampled as below.
        if let image = request.image { return try look(request, image: image, onToken: onToken) }
        lock.lock(); defer { lock.unlock() }
        defer { abortFlag.clear() }
        lastTurn = nil
        guard let herContext = context, let herBatch = batch, let vocab else { throw MindError.modelMissing(config.modelPath) }
        let started = Date()
        let (prompt, dropped) = try fitted(request, vocab: vocab)
        lastDroppedMessages = dropped
        let prefixTokens = try tokens(ofPrefix: request.prefix, vocab: vocab)
        let plan = MindPrefixCache.plan(prompt: prompt, prefix: prefixTokens)
        // The learn call (no prefix) in the side context when there is one and it fits with its whole reply, else in
        // her context's second sequence when what the first holds and this request both fit.
        let room = request.sampling.maxTokens + 1
        let ownContext = sideContext != nil && request.prefixCount == 0
            && prompt.count + room <= Int(config.sideContextTokens)
        let side = ownContext || (config.sideSequence && sideContext == nil && request.prefixCount == 0
            && held.count + prompt.count + room <= Int(config.contextTokens))
        let ctx = ownContext ? sideContext! : herContext
        let replyBatch = ownContext ? sideBatch! : herBatch
        let seq: llama_seq_id = side && !ownContext ? 1 : 0
        llama_perf_context_reset(ctx)
        if side { _ = llama_memory_seq_rm(llama_get_memory(ctx), seq, -1, -1) }
        defer { if side { _ = llama_memory_seq_rm(llama_get_memory(ctx), seq, -1, -1) } }  // its cells are free again
        let keepStart = Date()
        let tryKeep = !side && config.reuseAcrossTurns && plan.restore
        let kept = tryKeep ? keep(prompt: prompt, prefix: prefixTokens, ctx: ctx) : 0
        lastKeepSeconds = tryKeep ? Date().timeIntervalSince(keepStart) : 0  // 0: no keep tried (reuse off, the learn call)
        if kept == 0 && !side {
            llama_memory_clear(llama_get_memory(ctx), true)
        }
        if !side { held = [] }
        lastSideSequence = side
        var cached = 0
        lastPrefixUse = .none
        lastRestoreSeconds = 0
        lastPrefillSeconds = 0
        lastReusedTokens = kept
        lastReplyTokens = []
        do {
            if side {
                let prefillStart = Date()
                try decode(prompt, from: 0, logitsAtEnd: true, ctx: ctx, seq: seq, batch: replyBatch)
                llama_synchronize(ctx)
                lastPrefillSeconds = Date().timeIntervalSince(prefillStart)
            } else if kept > 0 {
                cached = kept
                lastPrefixUse = .reused
                let prefillStart = Date()
                try decode(Array(prompt[kept...]), from: Int32(kept), logitsAtEnd: true, ctx: ctx)
                llama_synchronize(ctx)
                lastPrefillSeconds = Date().timeIntervalSince(prefillStart)
            } else if plan.restore, let folder = config.stateFolder {
                let key = MindPrefixKey(modelSHA256: config.modelSHA256, prefixTokens: prefixTokens,
                                        engine: config.engineTag, layout: config.layout)
                let url = MindPrefixCache.url(for: key, in: folder)
                // A state-file read or save does not poll the abort flag: check it around each, so a cut reply
                // starts no more of them (resign-active's bound, review B-2).
                if abortFlag.isSet { throw Aborted() }
                if restore(url, expecting: prefixTokens, ctx: ctx) {
                    cached = prefixTokens.count
                    lastPrefixUse = .restored
                    if abortFlag.isSet { throw Aborted() }
                } else {
                    llama_memory_clear(llama_get_memory(ctx), true)
                    try decode(prefixTokens, from: 0, logitsAtEnd: false, ctx: ctx)
                    if abortFlag.isSet { throw Aborted() }
                    // Read back what was just saved, so this reply runs on the same cell layout as every later
                    // restored one: past the sliding window's ring (1,536 cells) the live layout differs, and
                    // the order cells are summed in moves her logits by about 1 (F-phone-mind restore gap).
                    // With it, a warm and a cold cache give the same reply for the same seed.
                    if save(url, tokens: prefixTokens, ctx: ctx, folder: folder, key: key) {
                        if abortFlag.isSet { throw Aborted() }
                        llama_memory_clear(llama_get_memory(ctx), true)
                        if !restore(url, expecting: prefixTokens, ctx: ctx) {
                            llama_memory_clear(llama_get_memory(ctx), true)
                            try decode(prefixTokens, from: 0, logitsAtEnd: false, ctx: ctx)
                        }
                    }
                    lastPrefixUse = .built
                }
                if keepPrefixState {
                    llama_synchronize(ctx)
                    var buf = [UInt8](repeating: 0, count: llama_state_seq_get_size(ctx, 0))
                    let n = llama_state_seq_get_data(ctx, &buf, buf.count, 0)
                    prefixState = Array(buf.prefix(n))
                }
                let prefillStart = Date()
                try decode(plan.newTokens, from: Int32(prefixTokens.count), logitsAtEnd: true, ctx: ctx)
                llama_synchronize(ctx)
                lastPrefillSeconds = Date().timeIntervalSince(prefillStart)
            } else {
                let prefillStart = Date()
                try decode(prompt, from: 0, logitsAtEnd: true, ctx: ctx)
                llama_synchronize(ctx)
                lastPrefillSeconds = Date().timeIntervalSince(prefillStart)
            }
        } catch is Aborted {
            llama_synchronize(ctx)
            let perf = llama_perf_context(ctx)
            let counts = MindCounts(promptTokens: prompt.count, cachedTokens: cached, readTokens: Int(perf.n_p_eval))
            lastTurn = record(request, counts, llamaPrefillMs: perf.t_p_eval_ms, side: side, stop: .stopped)
            return (counts, .stopped)
        }
        llama_synchronize(ctx)  // llama.cpp adds to its counters when it synchronizes
        if !side { held = prompt }  // the KV now holds the whole prompt, at positions 0..<prompt.count
        lastLlamaPrefillMs = llama_perf_context(ctx).t_p_eval_ms
        let read = Int(llama_perf_context(ctx).n_p_eval)
        if keepPromptLogits, let logits = llama_get_logits_ith(ctx, -1) {
            promptLogits = Array(UnsafeBufferPointer(start: logits, count: Int(llama_vocab_n_tokens(vocab.vocab))))
        }
        let sampler = try Self.sampler(request.sampling, vocab: vocab.vocab)
        defer { llama_sampler_free(sampler) }
        var position = Int32(prompt.count)
        var generated = 0
        var pending: [UInt8] = []
        var firstAt: Date?
        var stop = MindStop.length
        generation: while generated < request.sampling.maxTokens {
            if abortFlag.isSet { stop = .stopped; break }
            let token = llama_sampler_sample(sampler, ctx, -1)
            if vocab.isEndOfGeneration(token) { stop = .end; break }
            generated += 1
            lastReplyTokens.append(token)
            pending += vocab.pieceBytes(token)
            let (text, rest) = Self.completeUTF8(pending)
            pending = rest
            if firstAt == nil { firstAt = Date() }
            if !text.isEmpty, !onToken(text) { stop = .stopped; break }
            if generated >= request.sampling.maxTokens { stop = .length; break }
            do {
                try decode([token], from: position, logitsAtEnd: true, ctx: ctx, seq: seq, batch: replyBatch)
            } catch is Aborted {
                // The cut came while this token was being read. llama.cpp takes an aborted token out of the context
                // itself (b13004, llama-context.cpp: the last ubatch's positions are removed before it returns 2); it
                // is taken out here too, so this does not rest on that, and then the KV holds her prompt and the
                // words read before it, exactly `held`: her next turn reads only what is new. Only if it cannot be
                // taken out does the next reply start clean, as every cut reply did before (the lead, D-27835: the
                // app ends each reply of hers with a cut, so no turn reused the one before it).
                if !side, !llama_memory_seq_rm(llama_get_memory(ctx), seq, llama_pos(position), -1) { held = [] }
                llama_synchronize(ctx)  // the cut token was counted as queued: not left to be counted as read by the next reply
                stop = .stopped
                break generation
            }
            if !side { held.append(token) }
            position += 1
        }
        if !pending.isEmpty, stop != .stopped { _ = onToken(String(decoding: pending, as: UTF8.self)) }
        let firstMs = firstAt.map { $0.timeIntervalSince(started) * 1000 } ?? 0
        let decodeSeconds = firstAt.map { Date().timeIntervalSince($0) } ?? 0
        let rate = generated > 1 && decodeSeconds > 0 ? Double(generated - 1) / decodeSeconds : 0
        let counts = MindCounts(promptTokens: prompt.count, cachedTokens: cached, readTokens: read, generatedTokens: generated,
                                firstTokenMs: firstMs, decodeTokensPerSecond: rate)
        lastTurn = record(request, counts, llamaPrefillMs: lastLlamaPrefillMs, side: side, stop: stop)
        return (counts, stop)
    }

    // MARK: MindLook's turn (MindLook.swift)

    /// One reply whose prompt `prefill` reads (MindLook: text and an image, through mtmd). Her context is cleared first
    /// and forgotten after (an image's cells are no tokens a later turn could reuse), so the next text turn restores her
    /// prefix as after a restart. `prefill` gets her context and the abort flag's state, and returns how many prompt
    /// positions it read; it throws `MindLookAborted` when the flag cut it. Then her words are sampled as `reply`
    /// samples them.
    /// With `lock` held.
    func replyAfterPrefillLocked(_ request: MindRequest, prefill: (_ ctx: OpaquePointer) throws -> (tokens: Int, positions: Int32),
                                 onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        defer { abortFlag.clear() }
        lastTurn = nil
        guard let ctx = context, let vocab else { throw MindError.modelMissing(config.modelPath) }
        let started = Date()
        held = []
        llama_memory_clear(llama_get_memory(ctx), true)
        defer {
            held = []
            llama_memory_clear(llama_get_memory(ctx), true)
        }
        llama_perf_context_reset(ctx)
        lastPrefixUse = .none
        lastRestoreSeconds = 0
        lastKeepSeconds = 0
        lastReusedTokens = 0
        lastReplyTokens = []
        lastDroppedMessages = 0
        lastSideSequence = false
        let prefillStart = Date()
        let read: (tokens: Int, positions: Int32)
        do {
            if abortFlag.isSet { throw MindLookAborted() }
            read = try prefill(ctx)
        } catch is MindLookAborted {
            let counts = MindCounts(promptTokens: 0, cachedTokens: 0, readTokens: Int(llama_perf_context(ctx).n_p_eval))
            lastTurn = record(request, counts, llamaPrefillMs: llama_perf_context(ctx).t_p_eval_ms, side: false, stop: .stopped)
            return (counts, .stopped)
        }
        llama_synchronize(ctx)
        lastPrefillSeconds = Date().timeIntervalSince(prefillStart)
        lastLlamaPrefillMs = llama_perf_context(ctx).t_p_eval_ms
        guard Int(read.positions) + request.sampling.maxTokens + 1 <= Int(config.contextTokens) else {
            throw MindError.tooLong(tokens: Int(read.positions) + request.sampling.maxTokens + 1, context: Int(config.contextTokens))
        }
        let sampler = try Self.sampler(request.sampling, vocab: vocab.vocab)
        defer { llama_sampler_free(sampler) }
        var position = read.positions
        var generated = 0
        var pending: [UInt8] = []
        var firstAt: Date?
        var stop = MindStop.length
        while generated < request.sampling.maxTokens {
            if abortFlag.isSet { stop = .stopped; break }
            let token = llama_sampler_sample(sampler, ctx, -1)
            if vocab.isEndOfGeneration(token) { stop = .end; break }
            generated += 1
            lastReplyTokens.append(token)
            pending += vocab.pieceBytes(token)
            let (text, rest) = Self.completeUTF8(pending)
            pending = rest
            if firstAt == nil { firstAt = Date() }
            if !text.isEmpty, !onToken(text) { stop = .stopped; break }
            if generated >= request.sampling.maxTokens { stop = .length; break }
            do {
                try decode([token], from: position, logitsAtEnd: true, ctx: ctx)
            } catch is Aborted {
                stop = .stopped
                break
            }
            position += 1
        }
        if !pending.isEmpty, stop != .stopped { _ = onToken(String(decoding: pending, as: UTF8.self)) }
        let firstMs = firstAt.map { $0.timeIntervalSince(started) * 1000 } ?? 0
        let decodeSeconds = firstAt.map { Date().timeIntervalSince($0) } ?? 0
        let rate = generated > 1 && decodeSeconds > 0 ? Double(generated - 1) / decodeSeconds : 0
        let counts = MindCounts(promptTokens: read.tokens, cachedTokens: 0, readTokens: Int(llama_perf_context(ctx).n_p_eval),
                                generatedTokens: generated, firstTokenMs: firstMs, decodeTokensPerSecond: rate)
        lastTurn = record(request, counts, llamaPrefillMs: lastLlamaPrefillMs, side: false, stop: stop)
        return (counts, stop)
    }

    /// Whether a Stop or resign-active asked to cut the reply in progress (MindLook checks it around the projector's
    /// encode, which does not poll it).
    var abortRequested: Bool { abortFlag.isSet }

    /// The prompt's tokens, with room kept for the whole reply (review B-7): llama.cpp here has no context shift, so
    /// a prompt within `maxTokens` of the context would fail mid-sentence. While it does not fit, the oldest messages
    /// after her prefix go, a whole exchange (his message and hers) at a time; her prefix (persona, examples) and the
    /// newest message never go. Ollama's chatPrompt (the Mac's brain) also keeps the system messages and the newest
    /// one and drops the oldest of the rest, but checks the prompt alone against num_ctx and shifts the context
    /// while it writes; it would drop her examples before his turns. Throws tooLong when nothing is left to drop.
    private func fitted(_ request: MindRequest, vocab: MindLlamaVocab) throws -> (tokens: [Int32], dropped: Int) {
        let room = Int(config.contextTokens) - request.sampling.maxTokens - 1
        var messages = request.messages
        var dropped = 0
        while true {
            let prompt = vocab.tokenize(try vocab.render(messages, addAssistant: true, template: config.chatTemplate))
            if prompt.count <= room { return (prompt, dropped) }
            let first = request.prefixCount
            let last = messages.count - 1  // this turn: never dropped
            guard first < last else {
                throw MindError.tooLong(tokens: prompt.count + request.sampling.maxTokens + 1, context: Int(config.contextTokens))
            }
            let n = first + 1 < last && messages[first].role == "user" && messages[first + 1].role == "assistant" ? 2 : 1
            messages.removeSubrange(first..<(first + n))
            dropped += n
        }
    }

    /// The reply's MindTurnRecord, from its counts and what this engine timed and knows.
    private func record(_ request: MindRequest, _ counts: MindCounts, llamaPrefillMs: Double, side: Bool,
                        stop: MindStop) -> MindTurnRecord {
        MindTurnRecord(prefixCount: request.prefixCount, prefixUse: lastPrefixUse, promptTokens: counts.promptTokens,
                       cachedTokens: counts.cachedTokens, readTokens: counts.readTokens, generatedTokens: counts.generatedTokens,
                       keepMs: lastKeepSeconds * 1000, restoreMs: lastRestoreSeconds * 1000, prefillMs: lastPrefillSeconds * 1000,
                       llamaPrefillMs: llamaPrefillMs, firstTokenMs: counts.firstTokenMs,
                       decodeTokensPerSecond: counts.decodeTokensPerSecond, compute: _loaded ?? .cpu, metal: onMetal,
                       kvBytes: budget?.kvBytes ?? 0, sideSequence: side, stop: stop)
    }

    /// Cross-turn reuse: how many of `prompt`'s first tokens the KV already holds (the longest common prefix with the
    /// last reply's prompt and words), with everything after them dropped from the KV; 0 when it must start clean.
    /// The common part must cover her whole prefix (else a new prefix, model or layout: the prefix file is restored)
    /// and leave at least one token to read (for the logits). With sliding-window layers, the cells a token at the
    /// cut attends to must still be held: llama.cpp server's rule (server_prompt::get_reuse), pos_min below
    /// n - n_swa + 2.
    private func keep(prompt: [Int32], prefix: [Int32], ctx: OpaquePointer) -> Int {
        guard !held.isEmpty, !prefix.isEmpty, let model else { return 0 }
        let limit = min(held.count, prompt.count - 1)
        var n = 0
        while n < limit && held[n] == prompt[n] { n += 1 }
        guard n >= prefix.count else { return 0 }
        let memory = llama_get_memory(ctx)
        let swa = config.swaFull ? 0 : Int(llama_model_n_swa(model))
        let posMin = Int(llama_memory_seq_pos_min(memory, 0))
        let threshold = swa > 0 ? max(0, n - swa + 2) : n
        guard posMin >= 0, posMin < threshold else { return 0 }
        guard llama_memory_seq_rm(memory, 0, llama_pos(n), -1) else { return 0 }
        return n
    }

    /// The prefix's tokens: the prefix messages rendered as the start of the conversation (no reply opened).
    private func tokens(ofPrefix messages: [MindMessage], vocab: MindLlamaVocab) throws -> [Int32] {
        guard !messages.isEmpty else { return [] }
        if let memo = prefixMemo, memo.messages == messages { return memo.tokens }
        let tokens = vocab.tokenize(try vocab.render(messages, addAssistant: false, template: config.chatTemplate))
        prefixMemo = (messages, tokens)
        return tokens
    }

    /// Reads `tokens` into the KV cache at `from`, in batches; logits for the last one when asked.
    private func decode(_ tokens: [Int32], from start: Int32, logitsAtEnd: Bool, ctx: OpaquePointer, seq: llama_seq_id = 0,
                        batch given: OpaquePointer? = nil) throws {
        guard let batch = given ?? batch else { throw MindError.modelMissing(config.modelPath) }
        let step = Int(llama_n_batch(ctx))  // the side context's batch can be smaller than hers
        var index = 0
        while index < tokens.count {
            let end = min(tokens.count, index + step)
            llama_batch_ext_clear(batch)
            for i in index..<end {
                let slot = llama_batch_ext_add_token(batch, seq, tokens[i])
                guard slot >= 0 else { throw MindError.decodeFailed(slot) }
                var pos = llama_pos(start + Int32(i))
                _ = llama_batch_ext_set_pos(batch, slot, &pos)
                if logitsAtEnd && i == tokens.count - 1 { _ = llama_batch_ext_set_output_logits(batch, slot, true) }
            }
            let rc = llama_process(ctx, LLAMA_PROCESS_TYPE_DECODE, batch)
            if rc == 2 { throw Aborted() }
            if rc != 0 { throw MindError.decodeFailed(rc) }
            index = end
        }
    }

    private func restore(_ url: URL, expecting tokens: [Int32], ctx: OpaquePointer) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let t0 = Date()
        var saved = [llama_token](repeating: 0, count: tokens.count + 1)
        var count = 0
        let bytes = llama_state_seq_load_file(ctx, url.path, 0, &saved, saved.count, &count)
        lastRestoreSeconds = Date().timeIntervalSince(t0)
        guard bytes > 0, count == tokens.count, Array(saved.prefix(count)) == tokens else {
            try? FileManager.default.removeItem(at: url)  // unreadable or not this prefix: built again now
            return false
        }
        prefixStateBytes = Int64((try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0)
        return true
    }

    @discardableResult
    private func save(_ url: URL, tokens: [Int32], ctx: OpaquePointer, folder: URL, key: MindPrefixKey) -> Bool {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let partial = url.appendingPathExtension("part")
        let written = tokens.withUnsafeBufferPointer { llama_state_seq_save_file(ctx, partial.path, 0, $0.baseAddress, tokens.count) }
        guard written > 0 else { try? FileManager.default.removeItem(at: partial); return false }
        try? FileManager.default.removeItem(at: url)
        guard (try? FileManager.default.moveItem(at: partial, to: url)) != nil else { return false }
        prefixStateBytes = Int64(written)
        for old in MindPrefixCache.stale(in: folder, keeping: key) { try? FileManager.default.removeItem(at: old) }
        Self.onPrefixSaved?(url)
        return true
    }

    /// Called with each new prefix file (the iPhone sets its file protection: readable after first unlock), on her
    /// reply's thread: @Sendable, so a literal set from @MainActor code is never main-actor isolated (crash-hunt).
    nonisolated(unsafe) public static var onPrefixSaved: (@Sendable (URL) -> Void)?

    /// Her sampling as a llama.cpp sampler chain: repeat penalty, top-k, top-p, min-p, temperature, then a seeded
    /// draw; greedy at temperature 0.
    static func sampler(_ s: MindSampling, vocab: OpaquePointer) throws -> UnsafeMutablePointer<llama_sampler> {
        let nVocab = llama_vocab_n_tokens(vocab)
        let chain = llama_sampler_chain_init(llama_sampler_chain_default_params())!
        // The grammar first: every later step only sees tokens it allows (an ended grammar allows only end of turn).
        if let grammar = s.grammar {
            guard let constrained = llama_sampler_init_grammar(vocab, grammar, "root") else {
                llama_sampler_free(chain)
                throw MindError.badGrammar
            }
            llama_sampler_chain_add(chain, constrained)
        }
        if s.temperature <= 0 {
            llama_sampler_chain_add(chain, llama_sampler_init_greedy())
            return chain
        }
        if s.repeatPenalty != 1 {
            llama_sampler_chain_add(chain, llama_sampler_init_penalties(nVocab, Int32(clamping: s.repeatLastN), Float(s.repeatPenalty), 0, 0))
        }
        if s.topK > 0 { llama_sampler_chain_add(chain, llama_sampler_init_top_k(Int32(clamping: s.topK))) }
        if s.topP < 1 { llama_sampler_chain_add(chain, llama_sampler_init_top_p(Float(s.topP), 1)) }
        if s.minP > 0 { llama_sampler_chain_add(chain, llama_sampler_init_min_p(Float(s.minP), 1)) }
        llama_sampler_chain_add(chain, llama_sampler_init_temp(Float(s.temperature)))
        llama_sampler_chain_add(chain, llama_sampler_init_dist(s.seed))
        return chain
    }

    /// The longest prefix of `bytes` that is whole UTF-8 characters, and the bytes left over.
    static func completeUTF8(_ bytes: [UInt8]) -> (String, [UInt8]) {
        var end = bytes.count
        // Step back over a trailing character that is not complete yet (at most 3 bytes).
        var i = bytes.count - 1
        var continuation = 0
        while i >= 0 && continuation < 4 {
            let b = bytes[i]
            if b & 0xC0 == 0x80 { continuation += 1; i -= 1; continue }
            let need = b & 0x80 == 0 ? 1 : b & 0xE0 == 0xC0 ? 2 : b & 0xF0 == 0xE0 ? 3 : b & 0xF8 == 0xF0 ? 4 : 1
            if need > continuation + 1 { end = i }
            break
        }
        return (String(decoding: bytes[..<end], as: UTF8.self), Array(bytes[end...]))
    }
}
