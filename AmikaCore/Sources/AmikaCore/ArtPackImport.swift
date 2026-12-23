import Foundation

// "Import her art" on the iPhone (docs/ALIVE.md "Art from a file"): a pack zip picked in Files becomes the kept pack
// with no Mac. A pack zip is laid out as the art tools write it: layers/<target>/manifest.json and its PNGs, for the
// targets phone, phone-full and watch-40..49.
//
// Order, so that a bad zip changes nothing:
// 1. Every entry the zip lists is checked before anything is written: Finder's __MACOSX/ and .DS_Store entries are
//    skipped and one top-level folder around layers/ is taken off; then only layers/, layers/<target>/ and
//    layers/<target>/<plain name> (manifest.json or a lower-case PNG or .mov name), no "..", no absolute path, no link,
//    no hidden file, no encryption; at most 2,000 files and 150 MB unzipped (by the sizes it declares, and again as
//    each entry is inflated: never more than its declared size is made), no entry compressed past 16 MB and a little,
//    and a Watch target at most 24 MB in all.
// 2. Each target's manifest is read and checked by the runtime's own loader (AliveManifest.decode: schema, patches,
//    body rig, every clip's problem()), and every file it draws must be in the zip: a clip with a missing frame is
//    refused, not dropped.
// 3. Each file is inflated, checked against its CRC-32 and, for a PNG, its signature and its size in pixels (IHDR:
//    at most 4096 a side for phone and phone-full, 1024 for a Watch), hashed, and staged in the
//    store's staging folder (ArtPackStore.stage: name and SHA-256 again).
// 4. The store switches to exactly these targets at once (ArtPackStore.commit). Any problem before that discards
//    what was staged and leaves the kept pack as it was.
// Plain Foundation, tested on Linux with made-up packs.

public enum ArtPackImport {
    public static let maxUnzippedBytes = 150 * 1024 * 1024
    public static let maxFiles = 2_000
    public static let folder = "layers"
    /// What the kept pack's record says when it came from a file (ArtPackInstalled.source).
    public static let source = "import"

    /// The targets a pack zip may carry.
    public static var targets: [String] { ArtPackIndex.keptTargets }

    public enum Problem: Error, Equatable {
        /// Not a zip at all (or not one this reader takes).
        case notAZip
        /// Damaged, encrypted, zip64 or an unknown compression.
        case unreadable
        /// A link, a hidden file, a folder outside layers/<target>/ or a name that is not a plain PNG or JSON name.
        case unsafeEntry
        case tooBig
        case tooManyFiles
        /// No layers/<target>/manifest.json for any target.
        case noTargets
        case target(String, TargetProblem)
    }

    public enum TargetProblem: Error, Equatable {
        case manifest
        case missingFile
        case missingClipFrame
        case notPNG
        case damaged
        case tooManyFiles
        case fileTooBig
        /// A clip's video is not one she can play (ClipVideo: HEVC, at most 6 s and 8 MB, a frame per neck point).
        case video
        /// A PNG wider or taller than the target allows (`maxPixels`): it would take too much memory to draw.
        case imageTooBig
        /// A Watch target's files add up past `maxWatchTargetBytes`.
        case watchTooBig
    }

    /// The most pixels on a side a PNG may have (review-49 M2: a one-colour 20000x20000 PNG of a few MB decodes to
    /// about 1.6 GB): fixed caps, 4096 for phone and phone-full, 1024 for a Watch target. Not the canvas: a layer may
    /// overhang its canvas a little (a hair band 296x131 on a 294x294 canvas imports).
    public static let maxPhonePixels = 4096
    public static let maxWatchPixels = 1024
    /// A Watch target's files, all together (review-49 S1): what the iPhone sends the Watch over WatchConnectivity.
    public static let maxWatchTargetBytes = 24 * 1024 * 1024
    /// How much bigger than the largest file a compressed entry may be (a deflate stream of stored blocks adds 5 bytes
    /// per 64 KB); past it the entry is refused before any byte is copied (review-49 S4).
    public static let compressedMargin = 64 * 1024

    static func isWatchTarget(_ target: String) -> Bool { target.hasPrefix("watch-") }

    /// The most pixels a PNG of `target` may have on a side.
    public static func maxPixels(target: String) -> Int { isWatchTarget(target) ? maxWatchPixels : maxPhonePixels }

    /// A PNG's width and height from its IHDR chunk (the first after the signature), or nil when it has none.
    public static func pngSize(_ data: Data) -> (width: Int, height: Int)? {
        let b = [UInt8](data.prefix(24))
        guard b.count == 24, b.starts(with: pngSignature), Array(b[12..<16]) == Array("IHDR".utf8) else { return nil }
        func u32(_ at: Int) -> Int { b[at..<(at + 4)].reduce(0) { $0 << 8 | Int($1) } }
        return (u32(16), u32(20))
    }

    /// Finder's Compress adds these; they are skipped, never written (review-49 S2).
    static func isFinderJunk(_ name: String) -> Bool {
        name.hasPrefix("__MACOSX/") || name == "__MACOSX/" || name == ".DS_Store" || name.hasSuffix("/.DS_Store")
    }

    /// The entries as layers/... names: Finder's junk dropped, and one top-level folder around layers/ (a zip of the
    /// pack's folder) taken off. Any other layout is left as it is for `plan` to judge.
    public static func unwrapped(_ entries: [ZipEntry]) -> [ZipEntry] {
        let kept = entries.filter { !isFinderJunk($0.name) }
        guard !kept.contains(where: { $0.name == folder + "/" || $0.name.hasPrefix(folder + "/") }),
              let first = kept.first?.name.split(separator: "/", omittingEmptySubsequences: false).first.map(String.init),
              !first.isEmpty, first != "..", first != ".", !first.hasPrefix("."), !first.contains("\\"), !first.contains(":")
        else { return kept }
        let prefix = first + "/"
        guard kept.allSatisfy({ $0.name.hasPrefix(prefix) }) else { return kept }
        return kept.compactMap { entry in
            var e = entry
            e.name = String(entry.name.dropFirst(prefix.count))
            return e.name.isEmpty ? nil : e
        }
    }

    /// One plain sentence for Settings: what went wrong and that nothing changed.
    public static func sentence(_ problem: Problem) -> String {
        let kept = "She keeps the art she had."
        switch problem {
        case .notAZip: return "That file isn't a zip Amika can read. \(kept)"
        case .unreadable: return "Part of that zip is damaged, locked or compressed in a way Amika can't read. \(kept)"
        case .unsafeEntry:
            return "That zip has a link, a hidden file or something outside layers/<target>/, so Amika didn't unpack it. \(kept)"
        case .tooBig: return "That zip is over 150 MB unzipped. \(kept)"
        case .tooManyFiles: return "That zip has over 2,000 files. \(kept)"
        case .noTargets: return "That zip has no layers/<target>/manifest.json for a phone or Watch target. \(kept)"
        case .target(let name, let why):
            let what: String = switch why {
            case .manifest: "has a manifest Amika can't use"
            case .missingFile: "is missing a file its manifest draws"
            case .missingClipFrame: "has a clip with a missing frame"
            case .notPNG: "has an image that isn't a PNG"
            case .damaged: "has a damaged file"
            case .tooManyFiles: "has over \(ArtPackIndex.maxFiles) files, more than this Amika takes: it needs a newer Amika"
            case .fileTooBig: "has a file over 16 MB"
            case .video: "has a clip video Amika can't play (HEVC, up to 6 seconds and 8 MB)"
            case .imageTooBig: "has an image too large to draw (over 4096 pixels on a side; 1024 for a Watch)"
            case .watchTooBig: "is over 24 MB, more than Amika sends to a Watch"
            }
            return "The \(name) art in that zip \(what). \(kept)"
        }
    }

    /// Step 1: the files of each target, manifest first, from the zip's listing alone. Nothing is read or written.
    public static func plan(_ listed: [ZipEntry]) throws -> [String: [ZipEntry]] {
        let entries = unwrapped(listed)
        var byTarget: [String: [ZipEntry]] = [:]
        var names = Set<String>()
        var files = 0, bytes = 0
        for entry in entries {
            guard !entry.isSymlink, !entry.encrypted else { throw entry.encrypted ? Problem.unreadable : Problem.unsafeEntry }
            guard names.insert(entry.name).inserted else { throw Problem.unsafeEntry }
            let parts = entry.name.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            if entry.isFolder {
                // "layers/" or "layers/<target>/" only.
                let path = Array(parts.dropLast())
                guard parts.last == "", path.first == folder,
                      path.count == 1 || (path.count == 2 && targets.contains(path[1])) else { throw Problem.unsafeEntry }
                continue
            }
            guard parts.count == 3, parts[0] == folder, targets.contains(parts[1]),
                  ArtPackIndex.isSafeName(parts[2]) else { throw Problem.unsafeEntry }
            guard entry.method == 0 || entry.method == 8 else { throw Problem.unreadable }
            // No entry can hold more than the largest file, so a bigger compressed one is refused unread.
            guard entry.compressedSize >= 0, entry.compressedSize <= ArtPackIndex.maxFileBytes + compressedMargin else {
                throw Problem.target(parts[1], .fileTooBig)
            }
            files += 1
            guard files <= maxFiles else { throw Problem.tooManyFiles }
            // Compared before adding, so the total never overflows a 32-bit Int.
            guard entry.size <= maxUnzippedBytes - bytes else { throw Problem.tooBig }
            bytes += entry.size
            byTarget[parts[1], default: []].append(entry)
        }
        var out: [String: [ZipEntry]] = [:]
        for (target, list) in byTarget {
            let name = { (e: ZipEntry) in String(e.name.split(separator: "/").last ?? "") }
            // A folder of PNGs with no manifest is not a target; nothing would draw it.
            guard let manifest = list.first(where: { name($0) == ArtPackIndex.manifestFile }) else { continue }
            guard list.count <= ArtPackIndex.maxFiles else { throw Problem.target(target, .tooManyFiles) }
            guard list.allSatisfy({ $0.size <= ArtPackIndex.maxFileBytes }) else { throw Problem.target(target, .fileTooBig) }
            guard list.allSatisfy({ !name($0).hasSuffix(".mov") || $0.size <= ClipVideo.maxBytes }) else {
                throw Problem.target(target, .video)
            }
            if isWatchTarget(target) {
                // Compared before adding, so the sum never overflows the Watch's 32-bit Int (512 files of 16 MB would).
                var total = 0
                for entry in list {
                    guard entry.size <= maxWatchTargetBytes - total else { throw Problem.target(target, .watchTooBig) }
                    total += entry.size
                }
            }
            out[target] = [manifest] + list.filter { name($0) != ArtPackIndex.manifestFile }
                .sorted { $0.name < $1.name }
        }
        guard !out.isEmpty else { throw Problem.noTargets }
        return out
    }

    /// Every file a manifest draws (its base, patches, sequences, groups, body parts and clip frames).
    public static func drawnFiles(_ m: AliveManifest) -> (files: Set<String>, clipFrames: Set<String>) {
        var files: Set<String> = [m.base]
        for layer in m.layers.values { files.formUnion(layer.states.values.compactMap(\.file)) }
        for sequence in (m.sequences ?? [:]).values { files.formUnion(sequence.frames.compactMap(\.file)) }
        files.formUnion((m.groups ?? []).map(\.file))
        files.formUnion((m.body?.parts ?? []).map(\.file))
        let frames = Set((m.clips ?? []).flatMap { $0.frames.flatMap { [$0.file] + ($0.front.map { [$0] } ?? []) } })
        return (files, frames)
    }

    static func manifestProblem(_ data: Data, target: String, has: Set<String>) -> TargetProblem? {
        guard let m = try? AliveManifest.decode(data), m.target == nil || m.target == target else { return .manifest }
        let drawn = drawnFiles(m)
        if !drawn.files.isSubset(of: has) { return .missingFile }
        if !drawn.clipFrames.isSubset(of: has) { return .missingClipFrame }
        return nil
    }

    static let pngSignature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

    /// Imports the zip at `url` into `store`, replacing the kept pack whole; returns what is kept now. On any problem
    /// it throws a `Problem` and the kept pack is as it was. Reads the zip memory-mapped where that is safe; call it off the main thread.
    public static func run(zip url: URL, into store: ArtPackStore) throws -> ArtPackInstalled {
        let data: Data
        do {
            // Mapped only where that is safe (a local volume): a file Files evicts while it is mapped would crash the
            // read (SIGBUS), so elsewhere it is read into memory (review-49 S3).
            data = try Data(contentsOf: url, options: .mappedIfSafe)
        } catch {
            throw Problem.notAZip
        }
        return try run(zip: data, into: store)
    }

    public static func run(zip data: Data, into store: ArtPackStore) throws -> ArtPackInstalled {
        guard data.count <= maxUnzippedBytes + 16 * 1024 * 1024 else { throw Problem.tooBig }
        let entries: [ZipEntry]
        do {
            entries = try ZipArchive.entries(data)
        } catch ZipArchive.Problem.notAZip {
            throw Problem.notAZip
        } catch {
            throw Problem.unreadable
        }
        let plan = try plan(entries)
        func read(_ entry: ZipEntry, _ target: String) throws -> Data {
            do {
                return try ZipArchive.contents(of: entry, in: data)
            } catch ZipArchive.Problem.unsupported {
                throw Problem.unreadable
            } catch {
                throw Problem.target(target, .damaged)
            }
        }
        // Step 2: every manifest before any file is staged.
        var videoClips: [String: [String: AliveManifest.BodyClip]] = [:]   // target: video file: its clip
        var skipped: [String: Set<String>] = [:]   // target: files only a clip this build does not know plays: not kept
        for (target, list) in plan.sorted(by: { $0.key < $1.key }) {
            let has = Set(list.map { String($0.name.split(separator: "/").last ?? "") })
            let data = try read(list[0], target)
            if let why = manifestProblem(data, target: target, has: has) {
                throw Problem.target(target, why)
            }
            guard let m = try? AliveManifest.decode(data) else { continue }
            for clip in m.clips ?? [] { if let v = clip.video { videoClips[target, default: [:]][v] = clip } }
            let drawn = drawnFiles(m)
            skipped[target] = Set(m.skippedClips.flatMap { $0.frames.flatMap { [$0.file, $0.front].compactMap { $0 } } })
                .subtracting(drawn.files).subtracting(drawn.clipFrames).subtracting([ArtPackIndex.manifestFile])
        }
        // Step 3: each file read, checked and staged at once (one file in memory at a time), under a version made
        // from the zip's listing (each file's name, size and CRC-32).
        let listing = plan.sorted { $0.key < $1.key }.flatMap { target, list in
            list.map { "\(target) \($0.name) \($0.size) \($0.crc32)" }
        }
        let version = AmikaSHA256.hex(Data(listing.joined(separator: "\n").utf8))
        var targets: [String: ArtPackIndex.Target] = [:]
        do {
            for (target, list) in plan.sorted(by: { $0.key < $1.key }) {
                var files: [ArtPackIndex.File] = []
                for entry in list {
                    let name = String(entry.name.split(separator: "/").last ?? "")
                    if skipped[target]?.contains(name) == true { continue }
                    let bytes = try read(entry, target)
                    if name.hasSuffix(".png") {
                        guard let size = pngSize(bytes) else { throw Problem.target(target, .notPNG) }
                        let limit = maxPixels(target: target)
                        guard size.width <= limit, size.height <= limit else {
                            throw Problem.target(target, .imageTooBig)
                        }
                    }
                    // A video no clip plays is refused too: nothing would draw it.
                    if name.hasSuffix(".mov") {
                        guard let clip = videoClips[target]?[name], ClipVideo.problem(bytes, clip: clip) == nil else {
                            throw Problem.target(target, .video)
                        }
                    }
                    let file = ArtPackIndex.File(name: name, sha256: AmikaSHA256.hex(bytes), bytes: bytes.count)
                    try store.stage(version: version, target: target, file: file, data: bytes)
                    files.append(file)
                }
                targets[target] = ArtPackIndex.Target(method: "layers", files: files)
            }
            // Step 4: the switch.
            try store.commit(version: version, targets: targets, source: source)
        } catch {
            store.discardStaging()
            throw error
        }
        guard let kept = store.installed() else { throw Problem.unreadable }
        return kept
    }
}
