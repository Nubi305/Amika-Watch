import Foundation
import Testing
@testable import AmikaCore

/// A zip written here, for the tests: stored entries (or a payload given as is), with Unix modes when asked.
struct TestZip {
    struct Entry {
        var name: String
        var data: Data
        var unixMode: UInt32? = nil
        /// A deflated payload to write instead of storing `data` (method 8).
        var deflated: Data? = nil
        var encrypted = false
    }

    var entries: [Entry] = []

    mutating func add(_ name: String, _ data: Data, unixMode: UInt32? = nil) {
        entries.append(Entry(name: name, data: data, unixMode: unixMode))
    }

    func data() -> Data {
        var out = Data(), cd = Data()
        func le16(_ v: Int, _ d: inout Data) { d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF)) }
        func le32(_ v: UInt32, _ d: inout Data) { for i in 0..<4 { d.append(UInt8((v >> (8 * UInt32(i))) & 0xFF)) } }
        for e in entries {
            let name = Data(e.name.utf8)
            let payload = e.deflated ?? e.data
            let crc = CRC32.of([UInt8](e.data))
            let offset = UInt32(out.count)
            le32(0x0403_4b50, &out); le16(20, &out); le16(e.encrypted ? 1 : 0, &out); le16(e.deflated == nil ? 0 : 8, &out)
            le16(0, &out); le16(0, &out); le32(crc, &out); le32(UInt32(payload.count), &out); le32(UInt32(e.data.count), &out)
            le16(name.count, &out); le16(0, &out); out.append(name); out.append(payload)
            le32(0x0201_4b50, &cd); le16(e.unixMode == nil ? 20 : (3 << 8) | 20, &cd); le16(20, &cd)
            le16(e.encrypted ? 1 : 0, &cd); le16(e.deflated == nil ? 0 : 8, &cd); le16(0, &cd); le16(0, &cd); le32(crc, &cd)
            le32(UInt32(payload.count), &cd); le32(UInt32(e.data.count), &cd); le16(name.count, &cd); le16(0, &cd); le16(0, &cd)
            le16(0, &cd); le16(0, &cd); le32((e.unixMode ?? 0) << 16, &cd); le32(offset, &cd); cd.append(name)
        }
        let cdOffset = out.count
        out.append(cd)
        le32(0x0605_4b50, &out); le16(0, &out); le16(0, &out); le16(entries.count, &out); le16(entries.count, &out)
        le32(UInt32(cd.count), &out); le32(UInt32(cdOffset), &out); le16(0, &out)
        return out
    }
}

@Suite("Import her art: zip reading")
struct ZipReadingTests {
    @Test func crc32MatchesTheCheckValue() {
        #expect(CRC32.of(Array("123456789".utf8)) == 0xCBF4_3926)
        #expect(CRC32.of([]) == 0)
    }

    /// Raw DEFLATE streams from Python's zlib: a fixed-Huffman block and a dynamic one.
    @Test func inflateReadsFixedAndDynamicBlocks() throws {
        let fixed = try #require(Data(base64Encoded: "S0xKToQhhYzUnJx8CAkA"))
        #expect(try Inflate.raw([UInt8](fixed), limit: 100) == Array("abcabcabcabc hello hello".utf8))
        let dynamic = try #require(Data(base64Encoded: Self.dynamicStream))
        #expect(dynamic[dynamic.startIndex] & 7 == 5)  // final block, dynamic Huffman
        let out = try Inflate.raw([UInt8](dynamic), limit: 2129)
        #expect(out.count == 2129 && CRC32.of(out) == 694_840_496)
        // Never more than the limit is made, whatever the stream says (a zip bomb stops at its declared size).
        #expect(throws: Inflate.Problem.tooLong) { try Inflate.raw([UInt8](dynamic), limit: 2128) }
        #expect(throws: Inflate.Problem.damaged) { try Inflate.raw(Array([UInt8](dynamic).prefix(40)), limit: 2129) }
        #expect(throws: Inflate.Problem.damaged) { try Inflate.raw([0xFF], limit: 10) }
    }

    @Test func storedAndDeflatedEntriesReadBackAndBadBytesAreCaught() throws {
        var zip = TestZip()
        zip.add("layers/phone/a.txt", Data("plain".utf8))
        zip.entries.append(.init(name: "layers/phone/b.txt", data: Data("abcabcabcabc hello hello".utf8),
                                 deflated: Data(base64Encoded: "S0xKToQhhYzUnJx8CAkA")!))
        let data = zip.data()
        let entries = try ZipArchive.entries(data)
        #expect(entries.map(\.name) == ["layers/phone/a.txt", "layers/phone/b.txt"])
        #expect(try ZipArchive.contents(of: entries[0], in: data) == Data("plain".utf8))
        #expect(try ZipArchive.contents(of: entries[1], in: data) == Data("abcabcabcabc hello hello".utf8))
        // A flipped byte fails its CRC-32.
        var bad = data
        bad[bad.startIndex + 30 + "layers/phone/a.txt".utf8.count] ^= 0x20
        #expect(throws: ZipArchive.Problem.damaged) { try ZipArchive.contents(of: entries[0], in: bad) }
        #expect(throws: ZipArchive.Problem.notAZip) { try ZipArchive.entries(Data("not a zip at all".utf8)) }
        #expect(throws: ZipArchive.Problem.notAZip) { try ZipArchive.entries(Data()) }
    }

    static let dynamicStream = """
    fVWLboMwDPwVfg1taEGlqwRh0/5+8SP2HUSV2gYS2zmfz26Z130qy7a9puO5bssx/b3OaX6uj3n6nX/a+1H28+vwlyLmc3UDP6rnx+NgHwvli+2ZFcX0c/NsUdFQYCiUmuftQy54sYe0VMqyd0vPDZNoYdTA9uQSM4rT9pFdC68pD6hAYA7k+1P9ODujrB2JQ1uKMb738Ho1ksPwwkUflj15GlHp6WdRxYs4E4DkKdepffw4UF/wMr3fs3SwGlT2vVi6OFRQlAU2vpIERdjz0TuhrhIB2WFRJbRboiGFi7JhH2ujJbN3LAkGRxipjExHS9aFpyQ5LYPbO8MVSchahO4j+F1SwyVJhISQT+wuqxCkSX2NpY3U3swBilxZi9ZeqazQMupKOYSvOCD/cGmXIPMGaSLPAyMQQaoY+g389JGC8hLqicztgeRKW9eWNoajhXrqES8bP5rzPkyzojCwctO0xnIK5BYBZgKCBpovjUzG0Hn3nvHmhHbwsZJj1wEiNKobTXak7DbKCCwSnxTnaOE/r5rqGk1UD9DL4bPu0pUEYvBCOkxyozoD3qx+PK8TCk4GviL6a9AgScHgb16LiT7ZoL2Dc1YRhS7gfw==
    """
}

@Suite("Import her art")
struct ArtPackImportTests {
    /// A made-up PNG: the signature, an IHDR chunk header that gives its size (1x1 unless asked), and a few bytes.
    /// Nothing decodes it; stand-in art only.
    static func png(_ tag: String, width: Int = 1, height: Int = 1) -> Data {
        func be32(_ v: Int) -> [UInt8] { [UInt8(v >> 24 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF)] }
        var bytes: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        bytes += be32(13)
        bytes += Array("IHDR".utf8)
        bytes += be32(width)
        bytes += be32(height)
        bytes += [8, 6, 0, 0, 0]
        return Data(bytes) + Data(tag.utf8)
    }

    /// The phone bust (ArtPackTests' tiny manifest) and her full body with its rig and clips (BodyRigFramesTests'
    /// fixture), each file a made-up PNG; `leaving` drops files from the zip.
    static func pack(leaving out: Set<String> = [], extra: [TestZip.Entry] = [],
                     edit: (inout AliveManifest) -> Void = { _ in }) throws -> TestZip {
        var zip = TestZip()
        zip.add("layers/", Data())
        let bust = ArtPackTests.manifestJSON.replacingOccurrences(of: "watch-41", with: "phone")
        zip.add("layers/phone/manifest.json", Data(bust.utf8))
        for file in ["base.png", "eyes_closed.png", "mouth_a.png"] { zip.add("layers/phone/\(file)", png("phone \(file)")) }
        var full = try BodyRigFramesTests.manifest()
        full.target = AliveManifest.phoneFullTarget
        edit(&full)
        zip.add("layers/phone-full/", Data())
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys  // the same zip each time
        zip.add("layers/phone-full/manifest.json", try encoder.encode(full))
        let drawn = ArtPackImport.drawnFiles(full)
        for file in drawn.files.union(drawn.clipFrames).sorted() where !out.contains(file) {
            zip.add("layers/phone-full/\(file)", png("full \(file)"))
        }
        zip.entries += extra
        return zip
    }

    func store() -> ArtPackStore {
        ArtPackStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString)", isDirectory: true))
    }

    /// A pack kept before the import, so "nothing changed" is checked against something.
    func keptBefore(_ store: ArtPackStore) throws -> ArtPackInstalled {
        let (target, files) = ArtPackTests.target("before")
        let version = ArtPackTests.version("before")
        for file in target.files { try store.stage(version: version, target: "watch-41", file: file, data: files[file.name]!) }
        try store.commit(version: version, targets: ["watch-41": target])
        return try #require(store.installed())
    }

    func refused(_ zip: Data, _ store: ArtPackStore, _ before: ArtPackInstalled) -> ArtPackImport.Problem? {
        do {
            _ = try ArtPackImport.run(zip: zip, into: store)
            return nil
        } catch let problem as ArtPackImport.Problem {
            #expect(store.installed() == before, "the kept pack changed")
            #expect(!FileManager.default.fileExists(atPath: store.root.appendingPathComponent("staging").path))
            #expect(!FileManager.default.fileExists(atPath: store.root.appendingPathComponent("next").path))
            return problem
        } catch {
            Issue.record("not a Problem: \(error)")
            return nil
        }
    }

    @Test func aMadeUpPackImportsWholeAndHerBodyAndClipsLoad() throws {
        let store = store()
        let before = try keptBefore(store)
        let kept = try ArtPackImport.run(zip: try Self.pack().data(), into: store)
        #expect(kept.source == ArtPackImport.source && kept != before)
        // Exactly the zip's targets: the old Watch target is gone, the import replaced the pack whole.
        #expect(Set(kept.targets.keys) == ["phone", "phone-full"])
        #expect(kept.targets["phone-full"]?.files.first?.name == "manifest.json")
        let full = try #require(store.manifest(target: "phone-full"))
        let clipCount = try BodyRigFramesTests.manifest().clips?.count
        #expect(full.body != nil && full.clips?.count == clipCount)
        #expect(store.manifest(target: "phone") != nil)
        let frame = try #require(full.clips?.first?.frames.first?.file)
        #expect(try Data(contentsOf: try #require(store.fileURL(target: "phone-full", name: frame))) == Self.png("full \(frame)"))
        // The same zip again keeps the same version.
        #expect(try ArtPackImport.run(zip: try Self.pack().data(), into: store).version == kept.version)
        // Delete All clears it.
        store.deleteAll()
        #expect(store.installed() == nil && !store.hasFiles)
    }

    /// Her full body with a made-up 64-frame walk of her own (art pack v9's shape), padded with made-up stills to
    /// exactly `count` files in phone-full, manifest included.
    static func fullTarget(of count: Int) throws -> TestZip {
        let frames = (1...64).map { "{\"file\": \"walk_\($0).png\", \"hold\": 1}" }.joined(separator: ", ")
        let necks = Array(repeating: "{\"x\": 320, \"y\": 240, \"angle\": 0}", count: 64).joined(separator: ", ")
        let walk = """
        {"name": "walk", "canvas": {"width": 600, "height": 1000}, "fade_in": 2, "fade_out": 2, "own_head": true,
         "frames": [\(frames)], "neck_track": [\(necks)]}
        """
        let clip = try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data(walk.utf8))
        let zip = try pack { $0.clips = ($0.clips ?? []) + [clip] }
        let have = zip.entries.filter { $0.name.hasPrefix("layers/phone-full/") && !$0.name.hasSuffix("/") }.count
        #expect(have < count && have > 64)
        return try pack(extra: (0..<(count - have)).map {
            .init(name: "layers/phone-full/still_\($0).png", data: png("still \($0)"))
        }) { $0.clips = ($0.clips ?? []) + [clip] }
    }

    /// Art pack v9's phone-full is 314 files (250 and a 64-frame walk): a target takes 512 since then, 513 is refused,
    /// and the refusal says a newer Amika may take it. Made-up files only (D-009).
    @Test func aTargetTakes512FilesAndRefuses513ForANewerAmika() throws {
        #expect(ArtPackIndex.maxFiles == 512)
        for count in [314, 512] {
            let store = store()
            let kept = try ArtPackImport.run(zip: try Self.fullTarget(of: count).data(), into: store)
            #expect(kept.targets["phone-full"]?.files.count == count)
            #expect(store.manifest(target: "phone-full")?.clips?.contains { $0.name == "walk" && $0.frames.count == 64 } == true)
        }
        let store = store()
        let before = try keptBefore(store)
        let problem = refused(try Self.fullTarget(of: 513).data(), store, before)
        #expect(problem == .target("phone-full", .tooManyFiles))
        let sentence = ArtPackImport.sentence(try #require(problem))
        #expect(sentence.contains("over 512 files") && sentence.contains("newer Amika"))
    }

    /// A pack that draws her feelings comes in with them, and one of their pictures left out of the zip is noticed.
    @Test func aPacksFeelingsComeInWithTheirPictures() throws {
        func drawn(_ m: inout AliveManifest) {
            m.layers["mouth"]?.states["laugh"] = AliveManifest.Patch(file: "mouth_laugh.png", x: 1, y: 1, width: 4, height: 4)
            m.feelings = ["laugh": ["mouth": "laugh"]]
        }
        let store = store()
        _ = try ArtPackImport.run(zip: try Self.pack(edit: drawn).data(), into: store)
        let m = try #require(store.manifest(target: "phone-full"))
        #expect(m.state("mouth", for: .laughing)?.patch.file == "mouth_laugh.png")
        #expect(store.manifest(target: "phone")?.feelings == nil)   // a pack without any, as before
        let kept = try #require(store.installed())
        #expect(refused(try Self.pack(leaving: ["mouth_laugh.png"], edit: drawn).data(), store, kept) == .target("phone-full", .missingFile))
    }

    /// A newer pack may bring clips this build has no name for: they are left out, files and all, and the rest is used.
    @Test func clipsWithAnUnknownNameAreLeftOutAndThePackIsKept() throws {
        func clip(_ body: String) throws -> AliveManifest.BodyClip { try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data(body.utf8)) }
        let neck = "{\"x\": 320, \"y\": 240, \"angle\": 0}"
        let drawn = try clip("""
        {"name": "cartwheel", "canvas": {"width": 600, "height": 1000}, "frames": [{"file": "cart_1.png", "hold": 1}], "neck_track": [\(neck)]}
        """)
        let video = try clip("""
        {"name": "moonwalk", "canvas": {"width": 600, "height": 1000}, "video": "moon.mov", "neck_track": [\(neck)]}
        """)
        // `pack` puts every file the clips name in the zip; the video is no video.
        let zip = try Self.pack {
            $0.clips = ($0.clips ?? []) + [drawn, video]
        }
        #expect(Set(zip.entries.map(\.name)).isSuperset(of: ["layers/phone-full/cart_1.png", "layers/phone-full/moon.mov"]))
        let store = store()
        let kept = try ArtPackImport.run(zip: try zip.data(), into: store)
        let m = try #require(store.manifest(target: "phone-full"))
        #expect(m.skippedClips.map(\.name) == ["cartwheel", "moonwalk"])
        #expect(m.clips?.isEmpty == false && m.clips?.contains { BodyClipName(rawValue: $0.name) == nil } == false)
        let files = Set((kept.targets["phone-full"]?.files ?? []).map(\.name))
        #expect(!files.contains("cart_1.png") && !files.contains("moon.mov") && files.isSuperset(of: ArtPackImport.drawnFiles(m).files))
    }

    @Test func zipSlipLinksAndHiddenFilesAreRefusedBeforeAnythingIsWritten() throws {
        let store = store()
        let before = try keptBefore(store)
        for name in ["layers/phone/../../evil.png", "../evil.png", "/etc/evil.png", "layers/phone/.hidden.png",
                     "layers/phone/._base.png", "layers/phone/sub/base.png", "pack/layers/phone/base.png",
                     "layers/other/manifest.json", "layers/phone\\..\\evil.png", "evil.png", "layers/phone/Base.PNG",
                     "layers/phone/readme.txt", "layers/evil/"] {
            let zip = try Self.pack(extra: [.init(name: name, data: Self.png("x"))]).data()
            #expect(refused(zip, store, before) == .unsafeEntry, "\(name)")
        }
        // A link, even with a plain name (it could point anywhere once unpacked).
        let link = try Self.pack(extra: [.init(name: "layers/phone/link.png", data: Data("/etc/passwd".utf8), unixMode: 0o120777)])
        #expect(refused(link.data(), store, before) == .unsafeEntry)
        // A plain file with a Unix mode is fine.
        var plain = try Self.pack()
        plain.entries[2].unixMode = 0o100644
        #expect(refused(plain.data(), store, before) == nil)
    }

    @Test func oversizeOverfullDamagedAndLockedZipsAreRefused() throws {
        let store = store()
        let before = try keptBefore(store)
        // Declared sizes add up past 150 MB: refused from the listing, nothing inflated.
        var big = try Self.pack()
        big.entries.append(.init(name: "layers/phone/huge.png", data: Self.png("small"),
                                 deflated: Data([0x03, 0x00])))
        var bigData = big.data()
        // Patch the central directory's declared size of the last entry to 151 MB.
        let entries = try ZipArchive.entries(bigData)
        #expect(entries.last?.name == "layers/phone/huge.png")
        let cdStart = bigData.count - 22 - Int(ZipArchive.u32([UInt8](bigData.suffix(22)), 12))
        var at = cdStart
        for _ in 0..<(entries.count - 1) {
            let b = [UInt8](bigData)
            at += 46 + Int(ZipArchive.u16(b, at + 28)) + Int(ZipArchive.u16(b, at + 30)) + Int(ZipArchive.u16(b, at + 32))
        }
        let huge = UInt32(151 * 1024 * 1024)
        for i in 0..<4 { bigData[at + 24 + i] = UInt8((huge >> (8 * UInt32(i))) & 0xFF) }
        #expect(refused(bigData, store, before) == .tooBig)
        // Over 2,000 files.
        var many = try Self.pack()
        for i in 0..<2_001 { many.add("layers/watch-45/f\(i).png", Self.png("\(i)")) }
        #expect(refused(many.data(), store, before) == .tooManyFiles)
        // Not a zip; encrypted.
        #expect(refused(Data("hello".utf8), store, before) == .notAZip)
        var locked = try Self.pack()
        locked.entries[2].encrypted = true
        #expect(refused(locked.data(), store, before) == .unreadable)
        // A damaged file inside a target.
        var damaged = try Self.pack().data()
        let entries2 = try ZipArchive.entries(damaged)
        let base = try #require(entries2.first { $0.name == "layers/phone/base.png" })
        damaged[base.localHeaderOffset + 30 + base.name.utf8.count + 9] ^= 0xFF
        #expect(refused(damaged, store, before) == .target("phone", .damaged))
    }

    @Test func aBadManifestMissingFilesAndAMissingClipFrameAreRefusedByTarget() throws {
        let store = store()
        let before = try keptBefore(store)
        // A manifest the runtime cannot draw (no mouth.a).
        var bad = try Self.pack()
        let i = try #require(bad.entries.firstIndex { $0.name == "layers/phone/manifest.json" })
        bad.entries[i].data = Data(ArtPackTests.manifestJSON.replacingOccurrences(of: "\"a\":", with: "\"b\":")
            .replacingOccurrences(of: "watch-41", with: "phone").utf8)
        #expect(refused(bad.data(), store, before) == .target("phone", .manifest))
        // Not JSON at all.
        bad.entries[i].data = Data("{".utf8)
        #expect(refused(bad.data(), store, before) == .target("phone", .manifest))
        // A manifest for another target.
        bad.entries[i].data = Data(ArtPackTests.manifestJSON.utf8)
        #expect(refused(bad.data(), store, before) == .target("phone", .manifest))
        // A body part missing; a clip frame missing (refused, not dropped).
        let full = try BodyRigFramesTests.manifest()
        let part = try #require(full.body?.parts.first?.file)
        #expect(refused(try Self.pack(leaving: [part]).data(), store, before) == .target("phone-full", .missingFile))
        let frame = try #require(full.clips?.last?.frames.last?.file)
        #expect(refused(try Self.pack(leaving: [frame]).data(), store, before) == .target("phone-full", .missingClipFrame))
        // An image that is not a PNG.
        var fake = try Self.pack()
        let j = try #require(fake.entries.firstIndex { $0.name == "layers/phone/base.png" })
        fake.entries[j].data = Data("GIF89a".utf8)
        #expect(refused(fake.data(), store, before) == .target("phone", .notPNG))
        // No target at all: only folders, or PNGs with no manifest.
        var empty = TestZip()
        empty.add("layers/", Data())
        empty.add("layers/phone/base.png", Self.png("b"))
        #expect(refused(empty.data(), store, before) == .noTargets)
    }

    /// Review-49 S2: a zip made with Finder's Compress has __MACOSX/ and .DS_Store entries, and a zip of the pack's
    /// folder has that folder around layers/. Both import; the junk is never written.
    @Test func finderJunkIsSkippedAndOneWrappingFolderIsTakenOff() throws {
        let store = store()
        var finder = try Self.pack()
        finder.entries += [.init(name: "__MACOSX/", data: Data()),
                           .init(name: "__MACOSX/layers/phone/._base.png", data: Data("resource fork".utf8)),
                           .init(name: ".DS_Store", data: Data("ds".utf8)),
                           .init(name: "layers/phone/.DS_Store", data: Data("ds".utf8))]
        let plain = try ArtPackImport.run(zip: try Self.pack().data(), into: store)
        let kept = try ArtPackImport.run(zip: finder.data(), into: store)
        #expect(kept.version == plain.version)
        #expect(kept.targets["phone"]?.files.map(\.name) == plain.targets["phone"]?.files.map(\.name))
        #expect(store.fileURL(target: "phone", name: ".DS_Store") == nil)

        // The pack's folder zipped whole: "My Pack/layers/...", Finder's junk beside it too.
        var wrapped = TestZip()
        wrapped.add("My Pack/", Data())
        for e in finder.entries {
            wrapped.entries.append(.init(name: e.name.hasPrefix("__MACOSX/") ? e.name : "My Pack/" + e.name, data: e.data))
        }
        #expect(try ArtPackImport.run(zip: wrapped.data(), into: store).version == plain.version)

        // Two folders, or a folder that is not plain: still refused.
        let before = try #require(store.installed())
        var two = wrapped
        two.add("Other/layers/phone/base.png", Self.png("x"))
        #expect(refused(two.data(), store, before) == .unsafeEntry)
        for bad in ["..", ".hidden"] {
            var odd = TestZip()
            for e in try Self.pack().entries { odd.entries.append(.init(name: "\(bad)/" + e.name, data: e.data)) }
            #expect(refused(odd.data(), store, before) == .unsafeEntry, "\(bad)")
        }
    }

    /// Review-49 M2: a PNG's size in pixels is read from its IHDR before anything is staged, and held to a fixed cap per
    /// target. Made-up headers only.
    @Test func aPNGTooLargeToDrawIsRefused() throws {
        let store = store()
        let before = try keptBefore(store)
        #expect(ArtPackImport.pngSize(Self.png("x", width: 20000, height: 7))! == (20000, 7))
        #expect(ArtPackImport.pngSize(Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + Data("short".utf8)) == nil)
        func with(_ target: String, _ name: String, _ png: Data) throws -> Data {
            var zip = try Self.pack()
            let i = try #require(zip.entries.firstIndex { $0.name == "layers/\(target)/\(name)" })
            zip.entries[i].data = png
            return zip.data()
        }
        // Fixed caps, not the canvas (the lead's clarification): the phone bust's canvas is 64x64, and a layer 4 px
        // wider than it imports, as a hair band overhangs its canvas; 4096 a side imports, 4097 does not.
        for (w, h) in [(68, 64), (4096, 4096)] {
            #expect(throws: Never.self, "\(w)x\(h)") {
                try ArtPackImport.run(zip: try with("phone", "base.png", Self.png("b", width: w, height: h)), into: self.store())
            }
        }
        for (w, h) in [(4097, 64), (64, 4097), (20000, 20000)] {
            #expect(refused(try with("phone", "base.png", Self.png("b", width: w, height: h)), store, before)
                    == .target("phone", .imageTooBig), "\(w)x\(h)")
        }
        // A PNG with no IHDR is not a PNG.
        #expect(refused(try with("phone", "base.png", Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])), store, before)
                == .target("phone", .notPNG))
        #expect(ArtPackImport.maxPixels(target: "phone-full") == 4096 && ArtPackImport.maxPixels(target: "watch-45") == 1024)

        var watch = TestZip()
        watch.add("layers/watch-45/manifest.json", Data(ArtPackTests.manifestJSON.replacingOccurrences(of: "watch-41", with: "watch-45")
            .replacingOccurrences(of: #""width": 64, "height": 64"#, with: #""width": 2000, "height": 2000"#).utf8))
        watch.add("layers/watch-45/eyes_closed.png", Self.png("e"))
        watch.add("layers/watch-45/mouth_a.png", Self.png("m"))
        var big = watch
        big.add("layers/watch-45/base.png", Self.png("b", width: 1025, height: 10))
        #expect(refused(big.data(), store, before) == .target("watch-45", .imageTooBig))
        watch.add("layers/watch-45/base.png", Self.png("b", width: 1024, height: 1024))
        #expect(throws: Never.self) { try ArtPackImport.run(zip: watch.data(), into: self.store()) }
    }

    /// Review-49 S1 and S4: a Watch target over 24 MB in all, and an entry whose compressed size is past the largest
    /// file, are refused from the listing alone.
    @Test func aWatchTargetOver24MBAndAnOversizeCompressedEntryAreRefused() throws {
        func entry(_ name: String, size: Int, compressed: Int? = nil) -> ZipEntry {
            ZipEntry(name: name, method: 0, crc32: 0, compressedSize: compressed ?? size, size: size, unixMode: nil,
                     encrypted: false, localHeaderOffset: 0)
        }
        let manifest = entry("layers/watch-45/manifest.json", size: 100)
        let parts = (0..<3).map { entry("layers/watch-45/p\($0).png", size: 8 * 1024 * 1024) }
        #expect(throws: ArtPackImport.Problem.target("watch-45", .watchTooBig)) { try ArtPackImport.plan([manifest] + parts) }
        #expect(try ArtPackImport.plan([manifest] + parts.dropLast()).count == 1)
        // The same files on the phone are fine.
        let phone = [entry("layers/phone/manifest.json", size: 100)] + (0..<3).map { entry("layers/phone/p\($0).png", size: 8 * 1024 * 1024) }
        #expect(try ArtPackImport.plan(phone).count == 1)
        let packed = entry("layers/phone/p.png", size: 10, compressed: ArtPackIndex.maxFileBytes + ArtPackImport.compressedMargin + 1)
        #expect(throws: ArtPackImport.Problem.target("phone", .fileTooBig)) { try ArtPackImport.plan(phone + [packed]) }
    }

    @Test func theWatchIsNotSentClipVideos() {
        let files = ["manifest.json", "base.png", "clip_wave.mov", "CLIP.MOV"].map {
            ArtPackIndex.File(name: $0, sha256: String(repeating: "a", count: 64), bytes: 1)
        }
        #expect(ArtPackWire.watchFiles(files).map(\.name) == ["manifest.json", "base.png"])
    }

    @Test func everyProblemIsOnePlainSentence() {
        let problems: [ArtPackImport.Problem] = [.notAZip, .unreadable, .unsafeEntry, .tooBig, .tooManyFiles, .noTargets,
                                                 .target("phone-full", .missingClipFrame), .target("watch-45", .manifest),
                                                 .target("phone", .imageTooBig), .target("watch-45", .watchTooBig)]
        for p in problems {
            let s = ArtPackImport.sentence(p)
            #expect(s.hasSuffix("She keeps the art she had.") && !s.contains("\n"))
        }
        #expect(ArtPackImport.sentence(.target("phone-full", .missingClipFrame))
                == "The phone-full art in that zip has a clip with a missing frame. She keeps the art she had.")
    }
}

// Zips made by real tools from the made-up proof pack (art/proofpack.py): `zip -r` and Python's zipfile (deflated).
// Not committed; runs only when AMIKA_IMPORT_ZIPS lists them (colon-separated):
//     python3 art/proofpack.py /tmp/p && (cd /tmp/p && zip -qr /tmp/p.zip layers)
//     AMIKA_IMPORT_ZIPS=/tmp/p.zip swift test --filter "Import her art: real tools"
@Suite("Import her art: real tools")
struct ArtPackImportRealZipTests {
    static var zips: [URL] {
        (ProcessInfo.processInfo.environment["AMIKA_IMPORT_ZIPS"] ?? "").split(separator: ":")
            .map { URL(fileURLWithPath: String($0)) }
    }

    @Test(.enabled(if: !ArtPackImportRealZipTests.zips.isEmpty))
    func aZipMadeByRealToolsImports() throws {
        for zip in Self.zips {
            let store = ArtPackStore(root: FileManager.default.temporaryDirectory
                .appendingPathComponent("import-real-\(UUID().uuidString)", isDirectory: true))
            let kept = try ArtPackImport.run(zip: zip, into: store)
            #expect(Set(kept.targets.keys) == Set(ArtPackIndex.knownTargets), "\(zip.lastPathComponent)")
            for target in kept.targets.keys { #expect(store.manifest(target: target) != nil) }
            store.deleteAll()
        }
    }
}
