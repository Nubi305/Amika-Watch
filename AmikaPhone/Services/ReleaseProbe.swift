// crash-hunt (docs/briefs/crash-hunt.md): the Release probe's switches, on the iOS Simulator only. A device build (every
// TestFlight and App Store build) compiles none of it: `active` is false there and `mind` is nil, whatever is passed.
// - `-AmikaProbeRealTurn` (with -AmikaUITest): a typed turn goes through the real path (her own mind, Lite, the Mac's
//   path, her voice), not the UI tests' seeded stream, so ReleaseProbeUITests runs what the person's iPhone runs.
// - `-AmikaProbeMind <path> <sha256>`: a real GGUF on the runner placed where her downloaded mind goes, checked
//   against the SHA-256 given, and then ready as a finished download is.
// Written on Linux; compiled and run by Compile's release-probe job (macOS).
import AmikaCore
import CryptoKit
import Foundation

enum ReleaseProbe {
    #if targetEnvironment(simulator)
    static let active: Bool = ProcessInfo.processInfo.arguments.contains("-AmikaProbeRealTurn")

    /// The probe's mind file and its SHA-256, when the launch names them.
    static let mind: (path: String, sha256: String)? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-AmikaProbeMind"), i + 2 < args.count else { return nil }
        return (args[i + 1], args[i + 2].lowercased())
    }()
    #else
    static let active = false
    static let mind: (path: String, sha256: String)? = nil
    #endif

    /// The seeded UI-test shortcuts are skipped when the probe asks for the real path.
    static func seededTurn(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains("-AmikaUITest") && !active
    }

    /// Where the probe's mind goes, beside a real download's file.
    static let mindLocal = "mind/probe.gguf"

    /// Copies the probe's file where her mind goes and checks it. True when it is there with the SHA-256 given.
    static func placeMind(in directory: URL) -> PhoneModelEntry? {
        guard let mind else { return nil }
        let fm = FileManager.default
        let target = directory.appendingPathComponent(mindLocal)
        do {
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.copyItem(at: URL(fileURLWithPath: mind.path), to: target)
            let data = try Data(contentsOf: target, options: .mappedIfSafe)
            let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard sha == mind.sha256 else { return nil }
            return PhoneModelEntry(
                id: PhoneModelEntry.mindID, name: "Probe mind", role: "mind", version: "probe", licence: "MIT",
                licenceURL: "https://huggingface.co/ggml-org/models", delivery: .downloaded,
                files: [PhoneModelFile(local: mindLocal, url: "https://huggingface.co/ggml-org/models/probe.gguf",
                                       sha256: sha, size: data.count)])
        } catch {
            return nil
        }
    }
}
