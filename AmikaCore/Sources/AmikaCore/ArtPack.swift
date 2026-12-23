import Foundation

// Amika's art from your PC (docs/ALIVE.md "Art from your PC"). The apps are built by CI and a CI build never contains
// the private art (D-009), so the iPhone downloads the pack the Bridge serves (GET /art/manifest, /art/file/...),
// keeps the phone target and the paired Watch's target, and sends the Watch its target with WatchConnectivity. Every
// file is checked against its SHA-256 before it is kept; a pack is switched to only whole. The players then load the
// downloaded pack first, then the bundled catalog, then the placeholder (HerLook.swift).
//
// Everything here is plain Foundation, tested on Linux: what to download, the hashes, staging and committing files,
// deleting. The app layer adds what only Apple's platforms have: file protection, backup exclusion, the transfer.

// MARK: - the Bridge's index

/// GET /art/manifest: `{schema, version, targets: {target: {method, files: [{name, sha256, bytes}]}}}`.
public struct ArtPackIndex: Codable, Sendable, Equatable {
    public static let schemaV1 = "amika-art-pack/1"
    public static let manifestFile = "manifest.json"
    public static let maxFileBytes = 16 * 1024 * 1024
    /// Files in one target, manifest included. 512 since art pack v9 (its phone-full target: 250 files and a walk of
    /// 64 frames); 256 before. Clip frames are decoded a few at a time (ClipFrameCache), never a whole target.
    public static let maxFiles = 512

    public struct File: Codable, Sendable, Equatable, Hashable {
        public var name: String
        public var sha256: String
        public var bytes: Int

        public init(name: String, sha256: String, bytes: Int) {
            self.name = name
            self.sha256 = sha256
            self.bytes = bytes
        }
    }

    public struct Target: Codable, Sendable, Equatable {
        public var method: String?
        public var files: [File]

        public init(method: String? = nil, files: [File]) {
            self.method = method
            self.files = files
        }
    }

    public var schema: String
    public var version: String
    public var targets: [String: Target]

    public init(version: String, targets: [String: Target]) {
        schema = Self.schemaV1
        self.version = version
        self.targets = targets
    }

    public enum Problem: Error, Equatable {
        case notJSON
        case unknownSchema
        case invalid(String)
    }

    /// The targets the apps know (art/MANIFEST.md).
    public static var knownTargets: [String] { [AliveManifest.phoneTarget] + AliveManifest.watchTargets.map(\.target) }
    /// The targets a kept pack may hold: the known ones and her full body (phone-full, which comes only from a pack
    /// imported on the iPhone, ArtPackImport; the Bridge's index and the Watch's wire stay with `knownTargets`).
    public static var keptTargets: [String] { knownTargets + [AliveManifest.phoneFullTarget] }

    /// A file name the apps accept: the manifest, or a plain lower-case PNG name, or a clip's .mov (step 7b, only in
    /// a pack imported on the iPhone: the Bridge's wire stays PNG). Nothing with a path in it.
    public static func isSafeName(_ name: String) -> Bool {
        if name == manifestFile { return true }
        guard name.hasSuffix(".png") || name.hasSuffix(".mov"), name.count <= 100, let first = name.unicodeScalars.first,
              CharacterSet.lowercaseLetters.union(.decimalDigits).contains(first) else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789_-")
        return name.dropLast(4).unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    static func isHex64(_ s: String) -> Bool {
        s.count == 64 && s.unicodeScalars.allSatisfy { CharacterSet(charactersIn: "0123456789abcdef").contains($0) }
    }

    /// Decodes and checks the index: unknown targets are dropped, a known target with any bad entry is dropped whole
    /// (it would not draw), and an index with nothing left is `invalid("targets")`.
    public static func decode(_ data: Data) throws -> ArtPackIndex {
        var index: ArtPackIndex
        do {
            index = try JSONDecoder().decode(ArtPackIndex.self, from: data)
        } catch {
            throw Problem.notJSON
        }
        guard index.schema == schemaV1 else { throw Problem.unknownSchema }
        guard isHex64(index.version) else { throw Problem.invalid("version") }
        index.targets = index.targets.filter { name, target in
            knownTargets.contains(name) && isValid(target)
        }
        guard !index.targets.isEmpty else { throw Problem.invalid("targets") }
        return index
    }

    static func isValid(_ target: Target) -> Bool {
        let names = target.files.map(\.name)
        return target.files.first?.name == manifestFile && target.files.count <= maxFiles && Set(names).count == names.count
            && target.files.allSatisfy { isSafeName($0.name) && isHex64($0.sha256) && $0.bytes > 0 && $0.bytes <= maxFileBytes }
    }
}

// MARK: - what to download

public enum ArtPackPlan {
    /// The targets to keep on the iPhone: the phone's own and the best one the Watch can use. `watchTargets` is the
    /// Watch's list, nearest to its screen first (AliveManifest.watchTargets(forScreenWidthPixels:)); empty when no
    /// Watch has said hello (then only the phone target).
    public static func targets(in index: ArtPackIndex, watchTargets: [String]) -> (phone: String?, watch: String?) {
        let phone = index.targets[AliveManifest.phoneTarget] != nil ? AliveManifest.phoneTarget : nil
        let watch = watchTargets.first { index.targets[$0] != nil }
        return (phone, watch)
    }

    /// The files of `wanted` targets that are not already kept with the same hash.
    public static func downloads(_ index: ArtPackIndex, wanted: [String], installed: ArtPackInstalled?) -> [(target: String, file: ArtPackIndex.File)] {
        wanted.flatMap { target -> [(target: String, file: ArtPackIndex.File)] in
            let have = installed?.targets[target]?.files ?? []
            return (index.targets[target]?.files ?? []).filter { !have.contains($0) }.map { (target, $0) }
        }
    }

    /// True when the kept pack is not this version, or lacks a wanted target.
    public static func needsUpdate(_ index: ArtPackIndex, wanted: [String], installed: ArtPackInstalled?) -> Bool {
        guard let installed, installed.version == index.version else { return true }
        return wanted.contains { installed.targets[$0] == nil }
    }
}

// MARK: - what is kept

/// pack.json, written last when a pack is committed: the version and the files of each kept target.
public struct ArtPackInstalled: Codable, Sendable, Equatable {
    public var version: String
    public var targets: [String: ArtPackIndex.Target]
    /// Where it came from: nil for the Bridge (or the Watch's transfer), ArtPackImport.source for a file.
    public var source: String?

    public init(version: String, targets: [String: ArtPackIndex.Target], source: String? = nil) {
        self.version = version
        self.targets = targets
        self.source = source
    }
}

/// The downloaded pack on disk: `<root>/current/<target>/<file>` plus `<root>/current/pack.json`. New files are staged
/// under `<root>/staging/<version>/<target>/` after their hash is checked; `commit` builds `<root>/next/` from the
/// staged files and the unchanged kept ones, then swaps it in. A crash in between leaves the old pack or none, never
/// half of one.
public struct ArtPackStore: Sendable {
    public let root: URL
    /// Called with root, then every folder and file the store creates, right after it is created and before anything
    /// is written into it. The apps set backup exclusion and file protection there (ArtPackFiles.protect); a staged
    /// file is private art too, so nothing waits for a commit.
    public let protect: @Sendable (URL) -> Void

    /// Called with what is kept now, right after a commit, a finished switch or a delete here (KeptPack.set).
    let changed: @Sendable (ArtPackInstalled?) -> Void

    public init(root: URL, protect: @escaping @Sendable (URL) -> Void = { _ in },
                changed: @escaping @Sendable (ArtPackInstalled?) -> Void = { _ in }) {
        self.root = root
        self.protect = protect
        self.changed = changed
    }

    public enum Problem: Error, Equatable {
        case badName
        case hashMismatch
        case incomplete
    }

    var current: URL { root.appendingPathComponent("current", isDirectory: true) }
    var next: URL { root.appendingPathComponent("next", isDirectory: true) }
    /// The kept pack while a new one takes its place (`commit`).
    var previous: URL { root.appendingPathComponent("previous", isDirectory: true) }
    func staging(_ version: String) -> URL {
        root.appendingPathComponent("staging", isDirectory: true).appendingPathComponent(version, isDirectory: true)
    }

    /// What is kept now; nil when nothing is (or pack.json does not decode).
    public func installed() -> ArtPackInstalled? {
        guard let data = try? Data(contentsOf: current.appendingPathComponent("pack.json")) else { return nil }
        return try? JSONDecoder().decode(ArtPackInstalled.self, from: data)
    }

    /// A kept file's URL, when the target and name are kept.
    public func fileURL(target: String, name: String) -> URL? {
        guard ArtPackIndex.isSafeName(name), ArtPackIndex.keptTargets.contains(target),
              installed()?.targets[target]?.files.contains(where: { $0.name == name }) == true else { return nil }
        return current.appendingPathComponent(target, isDirectory: true).appendingPathComponent(name)
    }

    /// The folder of a kept target (for the players).
    public func folder(target: String) -> URL? {
        guard installed()?.targets[target] != nil else { return nil }
        return current.appendingPathComponent(target, isDirectory: true)
    }

    /// The kept target's manifest, validated (AliveManifest.decode), with its target filled in.
    public func manifest(target: String) -> AliveManifest? {
        guard let url = fileURL(target: target, name: ArtPackIndex.manifestFile), let data = try? Data(contentsOf: url),
              var manifest = try? AliveManifest.decode(data) else { return nil }
        if manifest.target == nil { manifest.target = target }
        // A clip with a frame the pack does not keep is left out (her figure would vanish there).
        let kept = Set(installed()?.targets[target]?.files.map(\.name) ?? [])
        return manifest.keepingClips { kept.contains($0) }
    }

    /// A pack was committed here, whether or not it can still be read (a damaged pack is not "not imported").
    public var keepsPack: Bool {
        !((try? FileManager.default.contentsOfDirectory(atPath: current.path)) ?? []).isEmpty
    }

    /// The kept file is there at the size it was checked at: a file cut short is not drawn. (Bytes changed at the same
    /// size are not seen: hashing on every look would cost too much.)
    public func isWhole(target: String, name: String) -> Bool {
        guard let listed = installed()?.targets[target]?.files.first(where: { $0.name == name }),
              let url = fileURL(target: target, name: name) else { return false }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber
        return size?.intValue == listed.bytes
    }

    /// Makes `folder` and every folder missing on the way to it, outermost first, and hands each one made to the
    /// protect hook. That includes folders above root: on a fresh install nothing has made the container's
    /// "Library/Application Support" yet (re-review r2 B1). The hook decides what a folder needs: `holdsArt` tells it
    /// which ones are ours.
    private func makeFolder(_ folder: URL) throws {
        let fm = FileManager.default
        var missing: [URL] = []
        var url = folder.standardizedFileURL
        while !fm.fileExists(atPath: url.path), url.path != "/", !url.path.isEmpty {
            missing.append(url)
            url = url.deletingLastPathComponent().standardizedFileURL
        }
        for dir in missing.reversed() {
            // "With intermediates" only so that a folder another thread made meanwhile is not an error.
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            protect(dir)
        }
    }

    /// True for root and everything under it: the items that hold her art (the apps exclude exactly these from
    /// backup; a parent folder the store had to make holds other things too and stays in backups).
    public func holdsArt(_ url: URL) -> Bool {
        let base = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        return path == base || path.hasPrefix(base.hasSuffix("/") ? base : base + "/")
    }

    /// Root exists and is protected (again after Delete All). Called before every write.
    public func prepare() throws {
        try makeFolder(root)
        protect(root)
    }

    /// Anything on disk: a kept pack or staged files of an unfinished download (Settings offers to remove it).
    public var hasFiles: Bool {
        let fm = FileManager.default
        for sub in ["current", "next", "previous", "staging"] {
            let url = root.appendingPathComponent(sub, isDirectory: true)
            if let items = try? fm.contentsOfDirectory(atPath: url.path), !items.isEmpty { return true }
        }
        return false
    }

    /// A download that failed or was abandoned (the PC's pack is gone): its staged files go; a kept pack stays.
    public func discardStaging() {
        finishSwitch()  // `next` may be the only whole pack, when a switch was stopped
        try? FileManager.default.removeItem(at: root.appendingPathComponent("staging", isDirectory: true))
        try? FileManager.default.removeItem(at: next)
    }

    /// Staged downloads nobody finished within `age` seconds go (the Watch: a transfer cancelled half way). A
    /// download under way keeps touching its folder, so it stays.
    public func discardStaging(olderThan age: TimeInterval, now: Date = Date()) {
        let fm = FileManager.default
        let staging = root.appendingPathComponent("staging", isDirectory: true)
        for name in (try? fm.contentsOfDirectory(atPath: staging.path)) ?? [] {
            let folder = staging.appendingPathComponent(name, isDirectory: true)
            var newest = (try? fm.attributesOfItem(atPath: folder.path))?[.modificationDate] as? Date ?? .distantPast
            if let items = fm.enumerator(atPath: folder.path) {
                for case let item as String in items {
                    let at = (try? fm.attributesOfItem(atPath: folder.appendingPathComponent(item).path))?[.modificationDate] as? Date
                    if let at, at > newest { newest = at }
                }
            }
            if now.timeIntervalSince(newest) > age { try? fm.removeItem(at: folder) }
        }
    }

    /// Keeps one downloaded or received file for `version` after checking its name and SHA-256.
    public func stage(version: String, target: String, file: ArtPackIndex.File, data: Data) throws {
        guard ArtPackIndex.isSafeName(file.name), ArtPackIndex.keptTargets.contains(target),
              ArtPackIndex.isHex64(version) else { throw Problem.badName }
        guard data.count == file.bytes, AmikaSHA256.hex(data) == file.sha256 else { throw Problem.hashMismatch }
        let folder = staging(version).appendingPathComponent(target, isDirectory: true)
        try prepare()
        try makeFolder(folder)
        let url = folder.appendingPathComponent(file.name)
        try data.write(to: url, options: .atomic)
        protect(url)
    }

    /// Stages a file already on disk (WatchConnectivity hands one over): read, checked and copied like `stage`.
    public func stage(version: String, target: String, file: ArtPackIndex.File, from url: URL) throws {
        try stage(version: version, target: target, file: file, data: try Data(contentsOf: url))
    }

    /// The file for `target`/`file` if it is staged for `version` or already kept with the same hash.
    func available(version: String, target: String, file: ArtPackIndex.File, installed: ArtPackInstalled?) -> URL? {
        let staged = staging(version).appendingPathComponent(target, isDirectory: true).appendingPathComponent(file.name)
        if FileManager.default.fileExists(atPath: staged.path) { return staged }
        if installed?.targets[target]?.files.contains(file) == true {
            let kept = current.appendingPathComponent(target, isDirectory: true).appendingPathComponent(file.name)
            if FileManager.default.fileExists(atPath: kept.path) { return kept }
        }
        return nil
    }

    /// True when every file of `targets` is staged for `version` or kept unchanged.
    public func isComplete(version: String, targets: [String: ArtPackIndex.Target]) -> Bool {
        let kept = installed()
        return targets.allSatisfy { name, target in
            target.files.allSatisfy { available(version: version, target: name, file: $0, installed: kept) != nil }
        }
    }

    /// Switches to `version` with exactly `targets`. Throws `incomplete` (and changes nothing) if a file is missing.
    public func commit(version: String, targets: [String: ArtPackIndex.Target], source: String? = nil) throws {
        let fm = FileManager.default
        finishSwitch()
        let kept = installed()
        try? fm.removeItem(at: next)
        try prepare()
        try makeFolder(next)
        for (name, target) in targets {
            let folder = next.appendingPathComponent(name, isDirectory: true)
            try makeFolder(folder)
            for file in target.files {
                guard let source = available(version: version, target: name, file: file, installed: kept) else {
                    try? fm.removeItem(at: next)
                    throw Problem.incomplete
                }
                let copy = folder.appendingPathComponent(file.name)
                try fm.copyItem(at: source, to: copy)
                protect(copy)
            }
        }
        let pack = ArtPackInstalled(version: version, targets: targets, source: source)
        let record = try JSONEncoder().encode(pack)
        try record.write(to: next.appendingPathComponent("pack.json"), options: .atomic)
        protect(next.appendingPathComponent("pack.json"))
        // Two renames, and the old pack is deleted only after them: stopped anywhere, one whole pack is on disk and
        // `finishSwitch` puts it in its place.
        if fm.fileExists(atPath: current.path) { try fm.moveItem(at: current, to: previous) }
        do {
            try fm.moveItem(at: next, to: current)
        } catch {
            try? fm.moveItem(at: previous, to: current)
            throw error
        }
        changed(pack)
        protectKept()
        try? fm.removeItem(at: previous)
        try? fm.removeItem(at: root.appendingPathComponent("staging", isDirectory: true))
    }

    /// Finishes a switch that was stopped between its renames: the new pack if it is all there, else the old one. For the
    /// one process that writes this folder, at launch and before every write; no switch may be under way.
    public func finishSwitch() {
        let fm = FileManager.default
        if fm.fileExists(atPath: current.appendingPathComponent("pack.json").path) {
            if fm.fileExists(atPath: previous.path) { try? fm.removeItem(at: previous) }
            return
        }
        guard let whole = [next, previous].first(where: Self.isWholePack) else { return }
        try? fm.removeItem(at: current)
        guard (try? fm.moveItem(at: whole, to: current)) != nil else { return }
        changed(installed())
        protectKept()
        try? fm.removeItem(at: previous)
    }

    /// `folder` holds a pack.json (written last) and every file it lists, at its size.
    private static func isWholePack(_ folder: URL) -> Bool {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("pack.json")),
              let pack = try? JSONDecoder().decode(ArtPackInstalled.self, from: data) else { return false }
        return pack.targets.allSatisfy { target, listed in
            listed.files.allSatisfy { file in
                let path = folder.appendingPathComponent(target, isDirectory: true).appendingPathComponent(file.name).path
                let size = (try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? NSNumber
                return size?.intValue == file.bytes
            }
        }
    }

    /// A move keeps each item's flags; protecting the kept tree again by its new paths costs little and is sure.
    private func protectKept() {
        protect(current)
        if let items = FileManager.default.enumerator(at: current, includingPropertiesForKeys: nil) {
            for case let url as URL in items { protect(url) }
        }
    }

    /// Delete All: the whole downloaded pack, staged files included.
    public func deleteAll() {
        try? FileManager.default.removeItem(at: root)
        changed(nil)
    }
}

// MARK: - deleting on the Watch, and a pack that left the PC

/// Delete All while something is still writing the pack (a download, an import, the move to the App Group): what it writes
/// after the delete goes when it ends. Killed before that, nothing would remember the delete and her art would be back
/// at the next launch. So the delete is written down first and crossed off only when the folders are empty and nothing
/// writes them; a launch that finds one still owed deletes again before anything reads the pack.
public struct ArtPackErase {
    static let key = "amika.artPack.deleteOwed"
    private let defaults: UserDefaults

    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var owed: Bool { defaults.bool(forKey: Self.key) }

    public func run(_ stores: [ArtPackStore], stillWriting: Bool) {
        defaults.set(true, forKey: Self.key)
        for store in stores { store.deleteAll() }
        if !stillWriting, !stores.contains(where: \.hasFiles) { defaults.removeObject(forKey: Self.key) }
    }

    /// At launch, before anything reads or writes the pack: a delete that was stopped, else a switch that was.
    public func finishStopped(_ stores: [ArtPackStore]) {
        if owed { run(stores, stillWriting: false) } else { stores.forEach { $0.finishSwitch() } }
    }
}

/// The iPhone owes the Watch an `art_pack_delete` from the moment the art is removed until the Watch says it keeps
/// none. WatchConnectivity may not be activated at that moment, and a queued message can be cancelled (Delete All
/// cancels everything on its way), so the iPhone keeps this (Codable: it survives the app closing) and sends the
/// delete again on activation and whenever the Watch still reports a version. While it is owed the Watch is sent no
/// art: a late delete would only remove it again.
public struct ArtPackDeleteRelay: Codable, Sendable, Equatable {
    public private(set) var owed = false

    public init() {}

    public enum Hello: Sendable, Equatable {
        /// Nothing owed (any more): carry on as usual.
        case settled
        /// The Watch still keeps art that was deleted here: send `art_pack_delete` again.
        case sendDeleteAgain
    }

    /// The art was removed on the iPhone.
    public mutating func deleted() { owed = true }

    /// Whether to send the delete now (after `deleted()`, and each time the session activates).
    public func shouldSend(activated: Bool) -> Bool { owed && activated }

    /// The Watch said hello with the version it keeps.
    public mutating func hello(watchVersion: String?) -> Hello {
        guard owed else { return .settled }
        if watchVersion == nil {
            owed = false
            return .settled
        }
        return .sendDeleteAgain
    }

    public var maySendArt: Bool { !owed }
}

/// What a "no pack on the PC" answer (404 `no_art_pack`) means for the art already downloaded. One such answer can be
/// the art tools rewriting the folder (no target is whole for a moment); `removeAfter` in a row, from health checks
/// minutes apart, mean the user took the art off the PC, and it goes from the iPhone and the Watch too. A Bridge that
/// does not answer says nothing either way. Codable: the count survives the app closing.
public struct ArtPackAbsence: Codable, Sendable, Equatable {
    public static let removeAfter = 2
    public private(set) var misses = 0

    public init() {}

    public enum Verdict: Sendable, Equatable { case keep, remove }

    public mutating func answered(hasPack: Bool) -> Verdict {
        if hasPack {
            misses = 0
            return .keep
        }
        misses = min(misses + 1, Self.removeAfter)
        return misses >= Self.removeAfter ? .remove : .keep
    }

    /// The Bridge could not be asked (off, away from home): nothing changes.
    public mutating func failed() {}
}

// MARK: - iPhone <-> Watch

/// The art pack's WatchConnectivity messages, decoded before WCMessage (like LabWire):
/// - `art_pack_hello` (Watch -> iPhone): the Watch's targets, nearest to its screen first, and the version it keeps.
/// - `art_pack_file` (iPhone -> Watch, transferFile metadata): one file, its target's whole file list and the version,
///   so the Watch can tell when the target is complete without any other message.
/// - `art_pack_delete` (iPhone -> Watch): Delete All.
public enum ArtPackWire: Sendable, Equatable {
    case hello(targets: [String], version: String?)
    case file(version: String, target: String, file: ArtPackIndex.File, files: [ArtPackIndex.File])
    case delete

    /// The files of a target that go to the Watch: all but clip videos (.mov), which the Watch drops (it keeps PNG
    /// clips only, AliveManifest.withoutVideoClips). Review-49 S1: sending them only filled the transfer queue.
    public static func watchFiles(_ files: [ArtPackIndex.File]) -> [ArtPackIndex.File] {
        files.filter { !$0.name.lowercased().hasSuffix(".mov") }
    }

    public init?(dictionary d: [String: Any]) {
        switch d["type"] as? String {
        case "art_pack_hello":
            guard let targets = d["targets"] as? [String] else { return nil }
            let version = d["version"] as? String
            self = .hello(targets: Array(targets.filter { ArtPackIndex.knownTargets.contains($0) }.prefix(16)),
                          version: version.flatMap { ArtPackIndex.isHex64($0) ? $0 : nil })
        case "art_pack_file":
            guard let version = d["version"] as? String, ArtPackIndex.isHex64(version),
                  let target = d["target"] as? String, ArtPackIndex.knownTargets.contains(target),
                  let name = d["name"] as? String, let listJSON = d["files"] as? String,
                  let files = try? JSONDecoder().decode([ArtPackIndex.File].self, from: Data(listJSON.utf8)),
                  ArtPackIndex.isValid(ArtPackIndex.Target(files: files)),
                  let file = files.first(where: { $0.name == name }) else { return nil }
            self = .file(version: version, target: target, file: file, files: files)
        case "art_pack_delete":
            self = .delete
        default:
            return nil
        }
    }

    public func dictionary() -> [String: Any] {
        switch self {
        case .hello(let targets, let version):
            var d: [String: Any] = ["type": "art_pack_hello", "targets": targets]
            if let version { d["version"] = version }
            return d
        case .file(let version, let target, let file, let files):
            let list = (try? JSONEncoder().encode(files)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
            return ["type": "art_pack_file", "version": version, "target": target, "name": file.name, "files": list]
        case .delete:
            return ["type": "art_pack_delete"]
        }
    }
}

// MARK: - SHA-256

/// FIPS 180-4 SHA-256 in plain Swift (Linux has no CryptoKit; one implementation for both, tested against the
/// standard's vectors).
public enum AmikaSHA256 {
    static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]

    public static func digest(_ data: Data) -> [UInt8] {
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var message = [UInt8](data)
        let bitLength = UInt64(message.count) * 8
        message.append(0x80)
        while message.count % 64 != 56 { message.append(0) }
        for shift in stride(from: 56, through: 0, by: -8) { message.append(UInt8(truncatingIfNeeded: bitLength >> UInt64(shift))) }
        var w = [UInt32](repeating: 0, count: 64)
        for block in stride(from: 0, to: message.count, by: 64) {
            for t in 0..<16 {
                let i = block + t * 4
                w[t] = UInt32(message[i]) << 24 | UInt32(message[i + 1]) << 16 | UInt32(message[i + 2]) << 8 | UInt32(message[i + 3])
            }
            for t in 16..<64 {
                let s0 = rotr(w[t - 15], 7) ^ rotr(w[t - 15], 18) ^ (w[t - 15] >> 3)
                let s1 = rotr(w[t - 2], 17) ^ rotr(w[t - 2], 19) ^ (w[t - 2] >> 10)
                w[t] = w[t - 16] &+ s0 &+ w[t - 7] &+ s1
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
            for t in 0..<64 {
                let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ (~e & g)
                let t1 = hh &+ s1 &+ ch &+ k[t] &+ w[t]
                let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let t2 = s0 &+ maj
                hh = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
            }
            h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= hh
        }
        return h.flatMap { v in [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: v >> UInt32($0)) } }
    }

    public static func hex(_ data: Data) -> String {
        digest(data).map { String(format: "%02x", $0) }.joined()
    }

    @inline(__always) static func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
}
