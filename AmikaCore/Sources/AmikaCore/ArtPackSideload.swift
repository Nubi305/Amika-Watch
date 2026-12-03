import Foundation

// The art-pack proof (docs/ALIVE.md "Proof on a simulator", .github/workflows/art-proof.yml). WatchConnectivity
// between paired simulators is not reliable on CI, so the Watch simulator is handed its art the way the iPhone hands
// it over, minus the radio: from a folder that holds what the Bridge served (its index as index.json and each
// target's files under <target>/), this lists the transfers the iPhone would make for this Watch: the same target
// choice (ArtPackPlan), the same `art_pack_file` metadata (ArtPackWire), one per file. The Watch app's DEBUG,
// simulator-only launch switch feeds them to ArtPackReceiver.received, which checks every hash and commits like a
// real transfer. Plain Foundation, tested on Linux.
public enum ArtPackSideload {
    public static let indexFile = "index.json"

    public struct Delivery {
        /// What WCSessionFile.metadata would carry.
        public var metadata: [String: Any]
        /// Where the file is.
        public var file: URL
    }

    public enum Problem: Error, Equatable {
        /// The folder has no index.json that ArtPackIndex.decode accepts.
        case noIndex
        /// The index has no target this Watch can use.
        case noTarget
    }

    /// The transfers for a Watch whose targets are `watchTargets` (nearest to its screen first).
    public static func deliveries(folder: URL, watchTargets: [String]) throws -> [Delivery] {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(indexFile)),
              let index = try? ArtPackIndex.decode(data) else { throw Problem.noIndex }
        guard let target = ArtPackPlan.targets(in: index, watchTargets: watchTargets).watch,
              let files = index.targets[target]?.files else { throw Problem.noTarget }
        let source = folder.appendingPathComponent(target, isDirectory: true)
        return files.map { file in
            Delivery(metadata: ArtPackWire.file(version: index.version, target: target, file: file, files: files).dictionary(),
                     file: source.appendingPathComponent(file.name))
        }
    }
}

/// Launch switches of the art-pack proof. The apps read them only in DEBUG builds on a simulator.
public enum ArtProofArguments {
    /// iPhone: `-AmikaUITestBridgeKey <key>` is the Bridge key for this launch (the Keychain is not read).
    public static let bridgeKey = "-AmikaUITestBridgeKey"
    /// Watch: `-AmikaUITestArtPack <folder>` hands the Watch its art from that folder (ArtPackSideload).
    public static let watchPack = "-AmikaUITestArtPack"
    /// Watch: `-AmikaUITestArtPackDelete` removes the art as the iPhone's `art_pack_delete` does.
    public static let watchDelete = "-AmikaUITestArtPackDelete"
    /// iPhone, her first evening rehearsed: `-AmikaUITestPairingCode <link>` is what the camera would have read from
    /// the Mac's pairing code (a simulator has no camera); everything after the camera runs as on a phone.
    public static let pairingCode = "-AmikaUITestPairingCode"

    /// The word after `flag`; nil when the flag is absent, last, or followed by another switch.
    public static func value(after flag: String, in arguments: [String]) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        let value = arguments[i + 1]
        return value.isEmpty || value.hasPrefix("-") ? nil : value
    }
}
