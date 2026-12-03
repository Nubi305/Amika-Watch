import Foundation
import Testing
@testable import AmikaCore

// The art-pack proof's Watch hand-over (ArtPackSideload): what the Bridge served, turned into the transfers the iPhone
// would make, then staged and committed the way ArtPackReceiver.received does. Every "image" is a few made-up bytes.

@Suite("Art pack sideload")
struct ArtPackSideloadTests {
    /// A folder as the workflow fills it: index.json and <target>/<file> for each target.
    func folder(targets: [String], damage: String? = nil) throws -> (URL, ArtPackIndex) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("sideload-\(UUID().uuidString)", isDirectory: true)
        var listed: [String: ArtPackIndex.Target] = [:]
        for name in targets {
            let manifest = ArtPackTests.manifestJSON.replacingOccurrences(of: "watch-41", with: name)
            let (target, files) = ArtPackTests.target(name, manifest: manifest)
            listed[name] = target
            let dir = root.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for (file, data) in files {
                try (file == damage ? Data("damaged".utf8) : data).write(to: dir.appendingPathComponent(file))
            }
        }
        let index = ArtPackIndex(version: ArtPackTests.version("proof"), targets: listed)
        try JSONEncoder().encode(index).write(to: root.appendingPathComponent(ArtPackSideload.indexFile))
        return (root, index)
    }

    /// ArtPackReceiver.received, step for step (the app file cannot be compiled on Linux).
    func receive(_ delivery: ArtPackSideload.Delivery, into store: ArtPackStore) -> Bool {
        guard case .file(let version, let target, let file, let files)? = ArtPackWire(dictionary: delivery.metadata) else { return false }
        do {
            try store.stage(version: version, target: target, file: file, from: delivery.file)
        } catch {
            return false
        }
        let wanted = [target: ArtPackIndex.Target(files: files)]
        guard store.isComplete(version: version, targets: wanted) else { return false }
        return (try? store.commit(version: version, targets: wanted)) != nil
    }

    @Test func theWatchGetsTheTargetNearestItsScreenFileByFile() throws {
        let (root, index) = try folder(targets: ["phone", "watch-41", "watch-45"])
        let deliveries = try ArtPackSideload.deliveries(folder: root, watchTargets: ["watch-45", "watch-44", "watch-41"])
        #expect(deliveries.count == index.targets["watch-45"]?.files.count)
        #expect(deliveries.first?.file.lastPathComponent == "manifest.json")
        for delivery in deliveries {
            guard case .file(let version, let target, let file, let files)? = ArtPackWire(dictionary: delivery.metadata) else {
                Issue.record("metadata the Watch would not decode")
                continue
            }
            #expect(version == index.version)
            #expect(target == "watch-45")
            #expect(files == index.targets["watch-45"]?.files)
            #expect(delivery.file.path.hasSuffix("watch-45/\(file.name)"))
        }
    }

    @Test func theWatchKeepsThePackOnlyOnceEveryFileArrived() throws {
        let (root, index) = try folder(targets: ["phone", "watch-41"])
        let store = ArtPackStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("watch-\(UUID().uuidString)"))
        let deliveries = try ArtPackSideload.deliveries(folder: root, watchTargets: ["watch-40", "watch-41"])
        let switched = deliveries.map { receive($0, into: store) }
        #expect(switched.dropLast().allSatisfy { !$0 })
        #expect(switched.last == true)
        #expect(store.installed()?.version == index.version)
        #expect(store.manifest(target: "watch-41")?.base == "base.png")
        #expect(store.installed()?.targets.keys.sorted() == ["watch-41"])  // the Watch keeps its own size only
        store.deleteAll()
        #expect(store.installed() == nil)
        #expect(!store.hasFiles)
    }

    @Test func aFileThatDoesNotMatchItsHashKeepsThePackOut() throws {
        let (root, _) = try folder(targets: ["watch-41"], damage: "base.png")
        let store = ArtPackStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("watch-\(UUID().uuidString)"))
        let deliveries = try ArtPackSideload.deliveries(folder: root, watchTargets: ["watch-41"])
        #expect(deliveries.map { receive($0, into: store) }.allSatisfy { !$0 })
        #expect(store.installed() == nil)
    }

    @Test func noIndexOrNoTargetForThisWatchIsSaid() throws {
        let empty = FileManager.default.temporaryDirectory.appendingPathComponent("sideload-\(UUID().uuidString)", isDirectory: true)
        #expect(throws: ArtPackSideload.Problem.noIndex) { try ArtPackSideload.deliveries(folder: empty, watchTargets: ["watch-41"]) }
        let (root, _) = try folder(targets: ["phone"])
        #expect(throws: ArtPackSideload.Problem.noTarget) { try ArtPackSideload.deliveries(folder: root, watchTargets: ["watch-41"]) }
    }

    @Test func launchSwitchValues() {
        let arguments = ["Amika", "-AmikaUITestBridgeKey", "made-up-key", "-AmikaUITestArtPack", "-AmikaUITest", "-AmikaUITestArtPackDelete"]
        #expect(ArtProofArguments.value(after: ArtProofArguments.bridgeKey, in: arguments) == "made-up-key")
        #expect(ArtProofArguments.value(after: ArtProofArguments.watchPack, in: arguments) == nil)  // followed by a switch
        #expect(ArtProofArguments.value(after: ArtProofArguments.watchDelete, in: arguments) == nil)  // last
        #expect(ArtProofArguments.value(after: "-Missing", in: arguments) == nil)
    }

    /// The pairing link the camera stand-in hands over reaches PairingLink whole, and is a link PairingLink accepts.
    @Test func thePairingCodeSwitchCarriesTheWholeLink() throws {
        let link = "amika://pair?v=1&n=Mac&u=http://192.168.1.5:8000,http://mac.local:8000&t=made-up-token-123"
        let arguments = ["Amika", ArtProofArguments.pairingCode, link]
        let value = try #require(ArtProofArguments.value(after: ArtProofArguments.pairingCode, in: arguments))
        #expect(value == link)
        #expect(throws: Never.self) { try PairingLink.parse(value) }
    }
}

// The made-up pack of the proof (art/proofpack.py), read by the runtime's own manifest code. The pack is generated,
// not committed, so this runs only when AMIKA_PROOF_PACK names a folder made by `python3 art/proofpack.py <folder>`:
//     AMIKA_PROOF_PACK=/tmp/pack swift test --filter "Proof pack"
@Suite("Proof pack")
struct ProofPackTests {
    static var pack: URL? {
        ProcessInfo.processInfo.environment["AMIKA_PROOF_PACK"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    @Test(.enabled(if: ProofPackTests.pack != nil))
    func everyTargetDecodesAndPicksItsBlinkAndTalkPatches() throws {
        let layers = try #require(Self.pack).appendingPathComponent("layers", isDirectory: true)
        for target in ArtPackIndex.knownTargets {
            let folder = layers.appendingPathComponent(target, isDirectory: true)
            let manifest = try AliveManifest.decode(Data(contentsOf: folder.appendingPathComponent("manifest.json")))
            #expect(manifest.target == target)
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(manifest.base).path))
            #expect(manifest.eyes(.open) == nil)  // the base shows the open eyes
            #expect(manifest.eyes(.closed)?.file == "eyes_closed.png")
            #expect(manifest.eyes(.half)?.file == "eyes_half.png")
            #expect(manifest.mouth(.closed) == nil)
            #expect(manifest.mouth(.a)?.file == "mouth_a.png")
            #expect(manifest.mouth(.smile)?.file == "mouth_smile.png")
            // The idle still and the blink-test frame draw only files the pack has.
            for file in manifest.patches(for: AliveDirector.still(.idle)).compactMap(\.file) {
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path))
            }
        }
    }
}
