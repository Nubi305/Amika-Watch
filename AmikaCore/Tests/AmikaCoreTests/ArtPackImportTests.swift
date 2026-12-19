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
    /// A made-up PNG: the signature and a few bytes. Stand-in art only.
    static func png(_ tag: String) -> Data { Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + Data(tag.utf8) }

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

    @Test func zipSlipLinksAndHiddenFilesAreRefusedBeforeAnythingIsWritten() throws {
        let store = store()
        let before = try keptBefore(store)
        for name in ["layers/phone/../../evil.png", "../evil.png", "/etc/evil.png", "layers/phone/.hidden.png",
                     "layers/phone/.DS_Store", "__MACOSX/layers/phone/._base.png", "layers/phone/sub/base.png",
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

    @Test func everyProblemIsOnePlainSentence() {
        let problems: [ArtPackImport.Problem] = [.notAZip, .unreadable, .unsafeEntry, .tooBig, .tooManyFiles, .noTargets,
                                                 .target("phone-full", .missingClipFrame), .target("watch-45", .manifest)]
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
