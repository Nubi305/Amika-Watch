import Foundation

/// Her fixed prefix (persona and examples, about 2,219 tokens with the shipped persona, F-character-06) read once
/// and kept on disk as llama.cpp's sequence state (`llama_state_seq_save_file`). Restoring it is a file read, so a
/// Talk reads only the tokens after it, even after the app was evicted.
///
/// The file's name is its key: the model's SHA-256, the prefix tokens' SHA-256, the engine's version and the KV
/// layout. A change to any of them names another file, so a stale state is never restored; the old ones are
/// removed when a new one is written. On the iPhone the folder is Application Support/Mind, readable after first
/// unlock (PhoneMind.swift sets the protection), so a locked phone can still restore it.
public struct MindPrefixKey: Sendable, Equatable {
    public var modelSHA256: String
    public var prefixTokensSHA256: String
    /// llama.cpp's build ("b13004"): its state format can change between builds.
    public var engine: String
    /// What else shapes the saved KV: the context size and the KV cache's type.
    public var layout: String

    public init(modelSHA256: String, prefixTokens: [Int32], engine: String, layout: String) {
        self.modelSHA256 = modelSHA256.lowercased()
        self.prefixTokensSHA256 = MindHash.tokensHex(prefixTokens)
        self.engine = engine
        self.layout = layout
    }

    public static let filePrefix = "prefix-"
    public static let fileSuffix = ".llstate"

    /// "prefix-<model 16>-<tokens 16>-<engine+layout 8>.llstate": short, safe on every file system.
    public var fileName: String {
        let tail = String(MindHash.sha256Hex(Array("\(engine)|\(layout)".utf8)).prefix(8))
        return Self.filePrefix + String(modelSHA256.prefix(16)) + "-" + String(prefixTokensSHA256.prefix(16)) + "-" + tail + Self.fileSuffix
    }
}

public enum MindPrefixCache {
    /// The saved prefix for `key`, if it is there.
    public static func url(for key: MindPrefixKey, in folder: URL) -> URL {
        folder.appendingPathComponent(key.fileName)
    }

    /// Saved prefixes in `folder` other than `keep`: written for another model, prefix or engine. Removed after a
    /// new one is saved, so the folder holds one.
    public static func stale(in folder: URL, keeping keep: MindPrefixKey, fileManager: FileManager = .default) -> [URL] {
        let names = (try? fileManager.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasPrefix(MindPrefixKey.filePrefix) && $0.hasSuffix(MindPrefixKey.fileSuffix) && $0 != keep.fileName }
            .sorted()
            .map { folder.appendingPathComponent($0) }
    }

    /// How a Talk's prompt uses the saved prefix: the prompt's tokens must start with the prefix's tokens exactly.
    /// Otherwise (her persona changed and the prefix was not rebuilt yet) the whole prompt is read.
    public static func plan(prompt: [Int32], prefix: [Int32]) -> MindPrefixPlan {
        guard !prefix.isEmpty, prompt.count > prefix.count, Array(prompt.prefix(prefix.count)) == prefix else {
            return MindPrefixPlan(restore: false, newTokens: prompt)
        }
        return MindPrefixPlan(restore: true, newTokens: Array(prompt.dropFirst(prefix.count)))
    }
}

/// Restore the prefix and read `newTokens`, or read every token of the prompt.
public struct MindPrefixPlan: Sendable, Equatable {
    public var restore: Bool
    public var newTokens: [Int32]
}
