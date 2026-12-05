import Foundation

/// Her mind's static memory budget on the phone (docs/PHONE_FIRST.md B10: at most 4.5 GB in all): the weights
/// (memory-mapped from the GGUF, so iOS can page them out; not charged to the app as dirty memory), the KV cache for
/// the context window, and llama.cpp's compute buffers. The KV size follows llama.cpp's own layout (llama-kv-cache):
/// full-attention layers keep `contextTokens` cells, sliding-window layers min(context, window + ubatch) rounded up
/// to 256. The compute buffer is what llama.cpp's log reports for the loaded model ("compute buffer size").
/// The peak footprint on the user's phone is not this: only the phone can measure it (phone-pocket's Lab).
public struct MindBudget: Codable, Sendable, Equatable {
    public struct Shape: Codable, Sendable, Equatable {
        public var layers: Int
        public var kvHeads: Int
        public var keyLength: Int
        public var valueLength: Int
        /// 0: no sliding window.
        public var slidingWindow: Int
        /// Every `slidingPattern`-th layer attends to everything; the others to the window (gemma3: 6). 0: all full.
        public var slidingPattern: Int

        public init(layers: Int, kvHeads: Int, keyLength: Int, valueLength: Int, slidingWindow: Int = 0, slidingPattern: Int = 0) {
            self.layers = layers
            self.kvHeads = kvHeads
            self.keyLength = keyLength
            self.valueLength = valueLength
            self.slidingWindow = slidingWindow
            self.slidingPattern = slidingPattern
        }

        /// gemma3 4B (the GGUF's gemma3.* keys): 34 blocks, 4 KV heads of 256, window 1024, every 6th layer global.
        public static let gemma3_4b = Shape(layers: 34, kvHeads: 4, keyLength: 256, valueLength: 256, slidingWindow: 1024, slidingPattern: 6)

        /// Layers that use the sliding window (llama.cpp: layer il is global when (il + 1) % pattern == 0).
        public var slidingLayers: Int {
            guard slidingWindow > 0, slidingPattern > 0 else { return 0 }
            return (0..<layers).filter { ($0 + 1) % slidingPattern != 0 }.count
        }
    }

    public var weightsBytes: Int64
    public var kvBytes: Int64
    public var computeBytes: Int64
    /// Everything else of hers held while a reply runs: the prefix state in memory, token buffers, the sampler.
    public var otherBytes: Int64

    public var totalBytes: Int64 { weightsBytes + kvBytes + computeBytes + otherBytes }

    /// The bar's ceiling for her mind and everything beside it (PHONE_FIRST section 5: at most 4.5 GB).
    public static let ceilingBytes: Int64 = 4_500 * 1_000_000

    public init(weightsBytes: Int64, kvBytes: Int64, computeBytes: Int64, otherBytes: Int64 = 0) {
        self.weightsBytes = weightsBytes
        self.kvBytes = kvBytes
        self.computeBytes = computeBytes
        self.otherBytes = otherBytes
    }

    /// The KV cache in bytes for `contextTokens` cells (f16: 2 bytes a value), llama.cpp's layout.
    public static func kvBytes(shape: Shape, contextTokens: Int, ubatch: Int = 512, bytesPerValue: Int = 2) -> Int64 {
        let perCell = Int64(shape.kvHeads * (shape.keyLength + shape.valueLength) * bytesPerValue)
        let sliding = shape.slidingLayers
        let full = shape.layers - sliding
        let windowCells = shape.slidingWindow > 0 ? min(contextTokens, pad256(shape.slidingWindow + ubatch)) : contextTokens
        return perCell * (Int64(full) * Int64(contextTokens) + Int64(sliding) * Int64(windowCells))
    }

    private static func pad256(_ n: Int) -> Int { (n + 255) / 256 * 256 }

    /// The MiB numbers llama.cpp logs while loading ("KV buffer size =   254.00 MiB", "compute buffer size = ...").
    /// Sums every line of each kind (one per backend).
    public static func fromLlamaLog(_ log: String) -> (kv: Int64, compute: Int64) {
        var kv: Double = 0, compute: Double = 0
        for line in log.split(whereSeparator: \.isNewline) {
            guard let eq = line.range(of: "buffer size ="), let mib = line[eq.upperBound...].split(separator: " ").first.flatMap({ Double($0) }) else { continue }
            if line.contains("KV buffer size") { kv += mib } else if line.contains("compute buffer size") { compute += mib }
        }
        return (Int64(kv * 1_048_576), Int64(compute * 1_048_576))
    }

    /// Whether llama.cpp put any of the model, its KV or its compute buffers on Metal while loading: a buffer line
    /// that names a Metal buffer ("MTL0_Mapped model buffer size", "MTL0 KV buffer size", older "Metal ..."). A
    /// CPU-only load names only CPU buffers ("CPU_Mapped", "CPU KV", "CPU_REPACK").
    public static func metalInLlamaLog(_ log: String) -> Bool {
        metalReadFromLlamaLog(log) == true
    }

    /// The same, or nil when the log has no buffer line at all (llama.cpp's wording changed, or nothing was logged):
    /// Metal unknown, not off.
    public static func metalReadFromLlamaLog(_ log: String) -> Bool? {
        var sawBuffer = false
        for line in log.split(whereSeparator: \.isNewline) {
            guard let size = line.range(of: " buffer size =") else { continue }
            sawBuffer = true
            if line[..<size.lowerBound].split(separator: " ").contains(where: { $0.hasPrefix("MTL") || $0.hasPrefix("Metal") }) {
                return true
            }
        }
        return sawBuffer ? false : nil
    }
}
