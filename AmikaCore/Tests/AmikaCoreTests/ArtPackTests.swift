import Foundation
import Testing
@testable import AmikaCore

// Amika's art from the PC (docs/ALIVE.md "Art from your PC"): the index, what to download, the hashes, staging and
// committing, Delete All and the Watch messages. Every "image" here is a few made-up bytes.

@Suite("Art pack")
struct ArtPackTests {
    static func file(_ name: String, _ text: String) -> (ArtPackIndex.File, Data) {
        let data = Data(text.utf8)
        return (ArtPackIndex.File(name: name, sha256: AmikaSHA256.hex(data), bytes: data.count), data)
    }

    static let manifestJSON = #"""
    {"schema": "amika-alive/1", "target": "watch-41", "canvas": {"width": 64, "height": 64}, "base": "base.png",
     "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                 "closed": {"file": "eyes_closed.png", "x": 10, "y": 10, "width": 20, "height": 8}}},
                "mouth": {"default": "closed", "states": {"closed": {"file": null},
                 "a": {"file": "mouth_a.png", "x": 15, "y": 30, "width": 10, "height": 6}}}}}
    """#

    /// A target's files and their bytes: manifest first, as the Bridge lists them.
    static func target(_ tag: String, manifest: String = manifestJSON) -> (ArtPackIndex.Target, [String: Data]) {
        let parts = [file("manifest.json", manifest), file("base.png", "base \(tag)"), file("eyes_closed.png", "eyes \(tag)"),
                     file("mouth_a.png", "mouth \(tag)")]
        return (ArtPackIndex.Target(method: "layers", files: parts.map(\.0)),
                Dictionary(uniqueKeysWithValues: parts.map { ($0.0.name, $0.1) }))
    }

    static func version(_ tag: String) -> String { AmikaSHA256.hex(Data(tag.utf8)) }

    func tempRoot() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("artpack-\(UUID().uuidString)", isDirectory: true)
    }

    @Test func sha256MatchesTheStandardsVectors() {
        #expect(AmikaSHA256.hex(Data()) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(AmikaSHA256.hex(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        #expect(AmikaSHA256.hex(Data("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8))
                == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        // Lengths around the padding boundary, and a million a's.
        #expect(AmikaSHA256.hex(Data(repeating: 0x61, count: 1_000_000))
                == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
        #expect(AmikaSHA256.hex(Data(repeating: 0, count: 55)) != AmikaSHA256.hex(Data(repeating: 0, count: 56)))
    }

    /// The Bridge's index as bridge/art_pack.py writes it decodes; anything unusable is dropped or refused.
    @Test func indexDecodesAndDropsWhatItCannotUse() throws {
        let sha = String(repeating: "a", count: 64)
        let good = #"{"name": "manifest.json", "sha256": "\#(sha)", "bytes": 10}, {"name": "base.png", "sha256": "\#(sha)", "bytes": 20}"#
        let json = #"""
        {"schema": "amika-art-pack/1", "version": "\#(sha)", "targets": {
          "phone": {"method": "layers", "files": [\#(good)]},
          "watch-45": {"method": null, "files": [\#(good)]},
          "watch-41": {"method": "layers", "files": [{"name": "base.png", "sha256": "\#(sha)", "bytes": 20}]},
          "watch-44": {"method": "layers", "files": [\#(good), {"name": "../x.png", "sha256": "\#(sha)", "bytes": 1}]},
          "watch-46": {"method": "layers", "files": [\#(good), {"name": "big.png", "sha256": "\#(sha)", "bytes": 99999999}]},
          "watch-49": {"method": "layers", "files": [\#(good), {"name": "base.png", "sha256": "\#(sha)", "bytes": 20}]},
          "tablet": {"method": "layers", "files": [\#(good)]}}}
        """#
        let index = try ArtPackIndex.decode(Data(json.utf8))
        #expect(index.targets.keys.sorted() == ["phone", "watch-45"])
        #expect(index.targets["watch-45"]?.method == nil && index.targets["phone"]?.files.count == 2)
        #expect(throws: ArtPackIndex.Problem.notJSON) { try ArtPackIndex.decode(Data("nope".utf8)) }
        #expect(throws: ArtPackIndex.Problem.unknownSchema) {
            try ArtPackIndex.decode(Data(json.replacingOccurrences(of: "amika-art-pack/1", with: "amika-art-pack/2").utf8))
        }
        #expect(throws: ArtPackIndex.Problem.invalid("version")) {
            try ArtPackIndex.decode(Data(#"{"schema": "amika-art-pack/1", "version": "x", "targets": {}}"#.utf8))
        }
        #expect(throws: ArtPackIndex.Problem.invalid("targets")) {
            try ArtPackIndex.decode(Data(#"{"schema": "amika-art-pack/1", "version": "\#(sha)", "targets": {}}"#.utf8))
        }
        for bad in ["", "/base.png", "../base.png", "base.PNG", "Base.png", "base.png.json", "a b.png", ".png", "manifest.JSON",
                    "eyes/closed.png", "eyes\\closed.png", "_x.png", "clip.MOV", "clip.mp4"] {
            #expect(!ArtPackIndex.isSafeName(bad), "\(bad)")
        }
        for ok in ["manifest.json", "base.png", "eyes_happy_closed.png", "seq_sway_01.png", "mouth-a.png", "clip_wave.mov"] {
            #expect(ArtPackIndex.isSafeName(ok), "\(ok)")
        }
    }

    @Test func thePhoneKeepsItsTargetAndTheWatchsNearest() {
        let (t, _) = Self.target("x")
        let index = ArtPackIndex(version: Self.version("1"), targets: ["phone": t, "watch-41": t, "watch-45": t])
        // A 45 mm Watch (396 px): its own target. A 46 mm Watch (416 px) with no watch-46 set: the nearest one there is.
        #expect(ArtPackPlan.targets(in: index, watchTargets: AliveManifest.watchTargets(forScreenWidthPixels: 396)) == ("phone", "watch-45"))
        #expect(ArtPackPlan.targets(in: index, watchTargets: AliveManifest.watchTargets(forScreenWidthPixels: 416)) == ("phone", "watch-45"))
        #expect(ArtPackPlan.targets(in: index, watchTargets: []) == ("phone", nil))
        let watchOnly = ArtPackIndex(version: Self.version("1"), targets: ["watch-41": t])
        #expect(ArtPackPlan.targets(in: watchOnly, watchTargets: ["watch-40", "watch-41"]) == (nil, "watch-41"))
    }

    @Test func onlyChangedFilesAreDownloadedAgain() {
        let (a, _) = Self.target("1")
        var b = a
        b.files[2] = Self.file("eyes_closed.png", "eyes 2").0
        let installed = ArtPackInstalled(version: Self.version("1"), targets: ["phone": a])
        let index = ArtPackIndex(version: Self.version("2"), targets: ["phone": b, "watch-41": a])
        #expect(ArtPackPlan.needsUpdate(index, wanted: ["phone"], installed: installed))
        #expect(ArtPackPlan.needsUpdate(index, wanted: ["phone"], installed: nil))
        let downloads = ArtPackPlan.downloads(index, wanted: ["phone", "watch-41"], installed: installed)
        #expect(downloads.filter { $0.target == "phone" }.map(\.file.name) == ["eyes_closed.png"])
        #expect(downloads.filter { $0.target == "watch-41" }.count == 4)
        let same = ArtPackIndex(version: Self.version("1"), targets: ["phone": a])
        #expect(!ArtPackPlan.needsUpdate(same, wanted: ["phone"], installed: installed))
        #expect(ArtPackPlan.needsUpdate(same, wanted: ["phone", "watch-41"], installed: installed), "a wanted target is missing")
    }

    @Test func filesAreKeptOnlyWithTheRightHashAndAPackOnlyWhole() throws {
        let store = ArtPackStore(root: tempRoot())
        defer { store.deleteAll() }
        let (target, bytes) = Self.target("1")
        let v1 = Self.version("1")
        #expect(store.installed() == nil && store.manifest(target: "watch-41") == nil)
        // A wrong hash, a wrong size, a bad name and an unknown target are refused.
        let base = target.files[1]
        #expect(throws: ArtPackStore.Problem.hashMismatch) { try store.stage(version: v1, target: "watch-41", file: base, data: Data("evil".utf8)) }
        var lying = base
        lying.bytes += 1
        #expect(throws: ArtPackStore.Problem.hashMismatch) { try store.stage(version: v1, target: "watch-41", file: lying, data: bytes["base.png"]!) }
        var escaping = base
        escaping.name = "../base.png"
        #expect(throws: ArtPackStore.Problem.badName) { try store.stage(version: v1, target: "watch-41", file: escaping, data: bytes["base.png"]!) }
        #expect(throws: ArtPackStore.Problem.badName) { try store.stage(version: v1, target: "../x", file: base, data: bytes["base.png"]!) }
        // Half a pack does not commit and changes nothing.
        try store.stage(version: v1, target: "watch-41", file: base, data: bytes["base.png"]!)
        #expect(!store.isComplete(version: v1, targets: ["watch-41": target]))
        #expect(throws: ArtPackStore.Problem.incomplete) { try store.commit(version: v1, targets: ["watch-41": target]) }
        #expect(store.installed() == nil)
        // The whole pack commits; its manifest decodes and its files are there byte for byte.
        for f in target.files { try store.stage(version: v1, target: "watch-41", file: f, data: bytes[f.name]!) }
        #expect(store.isComplete(version: v1, targets: ["watch-41": target]))
        try store.commit(version: v1, targets: ["watch-41": target])
        #expect(store.installed() == ArtPackInstalled(version: v1, targets: ["watch-41": target]))
        let manifest = try #require(store.manifest(target: "watch-41"))
        #expect(manifest.target == "watch-41" && manifest.base == "base.png")
        #expect(try Data(contentsOf: store.fileURL(target: "watch-41", name: "mouth_a.png")!) == bytes["mouth_a.png"])
        #expect(store.fileURL(target: "watch-41", name: "other.png") == nil && store.fileURL(target: "phone", name: "base.png") == nil)
        #expect(store.folder(target: "watch-41") != nil && store.folder(target: "phone") == nil)
    }

    /// one-look: a pack that is kept and damaged is told from none, and a picture cut short is not whole.
    @Test func aDamagedPackIsStillKeptAndACutPictureIsNotWhole() throws {
        let store = ArtPackStore(root: tempRoot())
        defer { store.deleteAll() }
        #expect(!store.keepsPack && !store.isWhole(target: "watch-41", name: "base.png"))
        let (target, bytes) = Self.target("1")
        for f in target.files { try store.stage(version: Self.version("1"), target: "watch-41", file: f, data: bytes[f.name]!) }
        #expect(!store.keepsPack)  // staged is not kept
        try store.commit(version: Self.version("1"), targets: ["watch-41": target])
        #expect(store.keepsPack && store.isWhole(target: "watch-41", name: "base.png"))
        #expect(!store.isWhole(target: "watch-41", name: "other.png") && !store.isWhole(target: "phone", name: "base.png"))
        let base = try #require(store.fileURL(target: "watch-41", name: "base.png"))
        try Data(bytes["base.png"]!.dropLast()).write(to: base)
        #expect(!store.isWhole(target: "watch-41", name: "base.png") && store.keepsPack)
        try FileManager.default.removeItem(at: base)
        #expect(!store.isWhole(target: "watch-41", name: "base.png") && store.keepsPack)
        store.deleteAll()
        #expect(!store.keepsPack)
    }

    @Test func aNewVersionReusesUnchangedFilesAndReplacesTheOldPack() throws {
        let store = ArtPackStore(root: tempRoot())
        defer { store.deleteAll() }
        let (t1, b1) = Self.target("1")
        for f in t1.files { try store.stage(version: Self.version("1"), target: "phone", file: f, data: b1[f.name]!) }
        try store.commit(version: Self.version("1"), targets: ["phone": t1])
        // Version 2 changes one file and drops nothing; only that file is staged.
        var t2 = t1
        let (newEyes, eyesData) = Self.file("eyes_closed.png", "eyes 2")
        t2.files[2] = newEyes
        let v2 = Self.version("2")
        #expect(!store.isComplete(version: v2, targets: ["phone": t2]))
        try store.stage(version: v2, target: "phone", file: newEyes, data: eyesData)
        #expect(store.isComplete(version: v2, targets: ["phone": t2]))
        try store.commit(version: v2, targets: ["phone": t2])
        #expect(store.installed()?.version == v2)
        #expect(try Data(contentsOf: store.fileURL(target: "phone", name: "eyes_closed.png")!) == eyesData)
        #expect(try Data(contentsOf: store.fileURL(target: "phone", name: "base.png")!) == b1["base.png"])
        // Staging is cleaned up; nothing but the current pack is left.
        let left = try FileManager.default.contentsOfDirectory(atPath: store.root.path).sorted()
        #expect(left == ["current"])
    }

    @Test func aManifestTheRuntimeCannotDrawIsNotLoaded() throws {
        let store = ArtPackStore(root: tempRoot())
        defer { store.deleteAll() }
        let (t, b) = Self.target("1", manifest: #"{"schema": "amika-alive/1", "canvas": {"width": 64, "height": 64}, "base": "base.png", "layers": {}}"#)
        for f in t.files { try store.stage(version: Self.version("1"), target: "watch-41", file: f, data: b[f.name]!) }
        try store.commit(version: Self.version("1"), targets: ["watch-41": t])
        #expect(store.installed() != nil)
        #expect(store.manifest(target: "watch-41") == nil, "no eyes.closed / mouth.a: the placeholder shows")
    }

    /// Records every path the store hands to its `protect` hook (the apps set backup exclusion and file protection
    /// there), in order, and checks on disk that nothing exists unprotected.
    final class Protected: @unchecked Sendable {
        private let lock = NSLock()
        private var urls: [String] = []
        var paths: [String] { lock.withLock { urls } }
        func add(_ url: URL) { lock.withLock { urls.append(url.standardizedFileURL.path) } }

        /// Every file and folder under root (root included) that was never handed to `protect`.
        func unprotected(under root: URL) -> [String] {
            let seen = Set(paths)
            var all = [root.standardizedFileURL.path]
            if let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) {
                for case let url as URL in e { all.append(url.standardizedFileURL.path) }
            }
            return all.filter { FileManager.default.fileExists(atPath: $0) && !seen.contains($0) }
        }
    }

    /// Review v15-artpack B1: staged files (before any commit) and a root made again after Delete All are protected
    /// too, root first, before any file is written.
    @Test func everythingOnDiskIsProtectedFromTheFirstWrite() throws {
        let seen = Protected()
        let store = ArtPackStore(root: tempRoot(), protect: { seen.add($0) })
        defer { store.deleteAll() }
        let (t, b) = Self.target("1")
        try store.stage(version: Self.version("1"), target: "phone", file: t.files[0], data: b["manifest.json"]!)
        #expect(seen.paths.first == store.root.standardizedFileURL.path)
        #expect(seen.unprotected(under: store.root).isEmpty, "\(seen.unprotected(under: store.root))")
        for f in t.files.dropFirst() { try store.stage(version: Self.version("1"), target: "phone", file: f, data: b[f.name]!) }
        try store.commit(version: Self.version("1"), targets: ["phone": t])
        #expect(seen.unprotected(under: store.root).isEmpty, "\(seen.unprotected(under: store.root))")

        // Delete All, then the next download: the new root is protected again.
        store.deleteAll()
        let again = Protected()
        let next = ArtPackStore(root: store.root, protect: { again.add($0) })
        try next.stage(version: Self.version("2"), target: "phone", file: t.files[1], data: b["base.png"]!)
        #expect(again.paths.first == store.root.standardizedFileURL.path)
        #expect(again.unprotected(under: store.root).isEmpty)
    }

    /// Re-review r2 B1: on a fresh install nothing has made "Library/Application Support" yet. The store makes every
    /// folder on the way to its root itself, hands each one it made to the hook, and marks only its own tree as art.
    @Test func aFreshInstallWithNoParentFoldersStillInstalls() throws {
        let container = tempRoot()  // does not exist: an empty device
        defer { try? FileManager.default.removeItem(at: container) }
        let root = container.appendingPathComponent("Library/Application Support/ArtPack", isDirectory: true)
        let seen = Protected()
        let store = ArtPackStore(root: root, protect: { seen.add($0) })
        let (t, b) = Self.target("1")
        let v = Self.version("v1")
        #expect(!FileManager.default.fileExists(atPath: container.path))
        for f in t.files { try store.stage(version: v, target: "watch-41", file: f, data: b[f.name]!) }
        #expect(seen.unprotected(under: container) == [])  // the folders above root were handed over too
        #expect(seen.paths.first == container.standardizedFileURL.path)  // outermost first, before any file
        try store.commit(version: v, targets: ["watch-41": t])
        #expect(store.installed()?.version == v)
        #expect(seen.unprotected(under: container) == [])
        // Only root and what is under it holds art: the app excludes those from backup, not all of Application Support.
        #expect(store.holdsArt(root) && store.holdsArt(root.appendingPathComponent("current/watch-41/base.png")))
        #expect(!store.holdsArt(root.deletingLastPathComponent()) && !store.holdsArt(container))
        #expect(!store.holdsArt(root.deletingLastPathComponent().appendingPathComponent("ArtPackOther")))
        // After Delete All with the parents still there, the next download makes root again, protected.
        store.deleteAll()
        try store.stage(version: v, target: "watch-41", file: t.files[0], data: b["manifest.json"]!)
        #expect(seen.unprotected(under: container) == [])
    }

    /// A download the Watch never got whole (the iPhone cancelled it at a delete, or the pack changed): its staged
    /// files do not stay for ever.
    @Test func staleStagedFilesAreDiscardedAndFreshOnesKept() throws {
        let store = ArtPackStore(root: tempRoot())
        defer { store.deleteAll() }
        let (t, b) = Self.target("1")
        let old = Self.version("old"), fresh = Self.version("fresh")
        try store.stage(version: old, target: "watch-41", file: t.files[1], data: b["base.png"]!)
        try store.stage(version: fresh, target: "watch-41", file: t.files[1], data: b["base.png"]!)
        let now = Date()
        // Two hours ago: the file, its target folder and the version folder (the newest of them is what counts).
        for path in ["watch-41/base.png", "watch-41", ""] {
            try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-7200)],
                                                  ofItemAtPath: store.staging(old).appendingPathComponent(path).path)
        }
        store.discardStaging(olderThan: 3600, now: now)
        #expect(!FileManager.default.fileExists(atPath: store.staging(old).path))
        #expect(FileManager.default.fileExists(atPath: store.staging(fresh).path))
        #expect(store.hasFiles)
    }

    /// Re-review r2: art_pack_delete was sent once, only if the session happened to be activated. Now the delete is
    /// owed until the Watch says it keeps nothing.
    @Test func aDeleteIsOwedUntilTheWatchSaysItKeepsNothing() {
        var relay = ArtPackDeleteRelay()
        #expect(!relay.owed && !relay.shouldSend(activated: true))
        relay.deleted()
        #expect(relay.owed)
        #expect(!relay.shouldSend(activated: false))  // not activated: nothing can be queued yet
        #expect(relay.shouldSend(activated: true))    // on activation it goes
        // The Watch still reports a version: the delete has not reached it. Send it again; send it no art meanwhile.
        #expect(relay.hello(watchVersion: Self.version("v1")) == .sendDeleteAgain)
        #expect(relay.owed && !relay.maySendArt)
        // It keeps nothing: done. Art may be sent again.
        #expect(relay.hello(watchVersion: nil) == .settled)
        #expect(!relay.owed && relay.maySendArt)
        #expect(relay.hello(watchVersion: Self.version("v1")) == .settled)  // nothing owed: an ordinary hello
        // Survives the app being closed in between.
        relay.deleted()
        let again = try? JSONDecoder().decode(ArtPackDeleteRelay.self, from: JSONEncoder().encode(relay))
        #expect(again?.owed == true)
    }

    /// Lead decision (r2): a pack taken off the PC must not stay on the devices for ever. One 404 can be the art tools
    /// rewriting the folder; two health checks in a row saying "no pack" remove it.
    @Test func noPackOnThePCTwiceInARowRemovesTheDownloadedArt() {
        var absence = ArtPackAbsence()
        #expect(absence.answered(hasPack: false) == .keep)
        #expect(absence.answered(hasPack: true) == .keep)   // it was back: the count starts over
        #expect(absence.answered(hasPack: false) == .keep)
        #expect(absence.answered(hasPack: false) == .remove)
        #expect(absence.answered(hasPack: false) == .remove)  // still none: stays removed (removing nothing is harmless)
        #expect(absence.answered(hasPack: true) == .keep)
        #expect(absence.misses == 0)
        absence.failed()  // the Bridge did not answer: says nothing either way
        #expect(absence.misses == 0)
        #expect(ArtPackAbsence.removeAfter == 2)
    }

    /// A download that fails (or a PC whose pack is gone, 404) leaves no staged files behind, and anything on disk
    /// counts as "something to remove" for Settings.
    @Test func aFailedDownloadLeavesNothingStaged() throws {
        let store = ArtPackStore(root: tempRoot())
        defer { store.deleteAll() }
        #expect(!store.hasFiles)
        let (t, b) = Self.target("1")
        try store.stage(version: Self.version("1"), target: "phone", file: t.files[0], data: b["manifest.json"]!)
        #expect(store.installed() == nil)
        #expect(store.hasFiles)  // nothing kept yet, but files on disk: Settings offers to remove them
        store.discardStaging()
        #expect(!store.hasFiles)
        #expect(!FileManager.default.fileExists(atPath: store.root.appendingPathComponent("staging").path))

        // A kept pack survives discardStaging; only the partial next version goes.
        for f in t.files { try store.stage(version: Self.version("1"), target: "phone", file: f, data: b[f.name]!) }
        try store.commit(version: Self.version("1"), targets: ["phone": t])
        let (t2, b2) = Self.target("2")
        try store.stage(version: Self.version("2"), target: "phone", file: t2.files[1], data: b2["base.png"]!)
        store.discardStaging()
        #expect(store.installed()?.version == Self.version("1"))
        #expect(store.manifest(target: "phone") != nil)
        #expect(store.hasFiles)
    }

    @Test func deleteAllRemovesEverything() throws {
        let store = ArtPackStore(root: tempRoot())
        let (t, b) = Self.target("1")
        for f in t.files { try store.stage(version: Self.version("1"), target: "phone", file: f, data: b[f.name]!) }
        try store.commit(version: Self.version("1"), targets: ["phone": t])
        try store.stage(version: Self.version("2"), target: "phone", file: t.files[1], data: b["base.png"]!)
        store.deleteAll()
        #expect(!FileManager.default.fileExists(atPath: store.root.path))
        #expect(store.installed() == nil && store.manifest(target: "phone") == nil)
        store.deleteAll()  // twice is fine
    }

    @Test func watchMessagesRoundTripAndRefuseOddValues() throws {
        let (t, _) = Self.target("1")
        let v = Self.version("1")
        for wire in [ArtPackWire.hello(targets: ["watch-45", "watch-44"], version: v), .hello(targets: [], version: nil), .delete,
                     .file(version: v, target: "watch-45", file: t.files[2], files: t.files)] {
            #expect(ArtPackWire(dictionary: wire.dictionary()) == wire)
        }
        // Values are plist types only (WatchConnectivity carries nothing else).
        let d = ArtPackWire.file(version: v, target: "watch-45", file: t.files[0], files: t.files).dictionary()
        #expect(d.values.allSatisfy { $0 is String })
        #expect(ArtPackWire(dictionary: ["type": "art_pack_hello", "targets": ["watch-45", "../etc"], "version": "x"])
                == .hello(targets: ["watch-45"], version: nil))
        var bad = d
        bad["name"] = "nope.png"  // not in its own list
        #expect(ArtPackWire(dictionary: bad) == nil)
        bad = d
        bad["target"] = "tablet"
        #expect(ArtPackWire(dictionary: bad) == nil)
        bad = d
        bad["files"] = "[]"
        #expect(ArtPackWire(dictionary: bad) == nil)
        #expect(ArtPackWire(dictionary: ["type": "talk_request"]) == nil)
        // Not mistaken for a WatchConnectivity message.
        #expect(WCMessage(dictionary: ArtPackWire.delete.dictionary()).map { if case .unknown = $0 { true } else { false } } ?? true)
    }

    @Test func clientFetchesTheIndexAndFilesWithTheKey() async throws {
        let (t, b) = Self.target("1")
        let index = ArtPackIndex(version: Self.version("1"), targets: ["phone": t])
        let transport = FakeTransport([HTTPResponse(status: 200, body: try JSONEncoder().encode(index)),
                                       HTTPResponse(status: 200, body: b["base.png"]!),
                                       HTTPResponse(status: 404, body: Data(#"{"error": "no_art_pack"}"#.utf8)),
                                       HTTPResponse(status: 200, body: Data("not json".utf8))])
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "KEY", transport: transport)
        #expect(try await client.artIndex() == index)
        #expect(try await client.artFile(target: "phone", name: "base.png") == b["base.png"])
        #expect(try await client.artIndex() == nil, "no pack on the Mac")
        await #expect(throws: BridgeError.invalidResponse) { try await client.artIndex() }
        await #expect(throws: BridgeError.invalidResponse) { try await client.artFile(target: "phone", name: "../.env") }
        #expect(transport.sent.map(\.url.path) == ["/art/manifest", "/art/file/phone/base.png", "/art/manifest", "/art/manifest"])
        #expect(transport.sent.allSatisfy { $0.headers["X-API-Key"] == "KEY" && $0.method == "GET" })
    }
}
