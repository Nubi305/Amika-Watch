// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import XCTest
import AmikaCore
@testable import Amika

/// Import Her Art through the app (step 6): a made-up pack zip (stand-in bytes, never her picture) imported by
/// ArtPackSync into the app's own pack folder, shown as "from a file", left alone by a sync, and removed by Delete
/// All's art step. A refused zip changes nothing and leaves one sentence. AmikaCore's ArtPackImportTests cover every
/// check on Linux; this covers the app's wiring.
@MainActor
final class ArtPackImportPhoneTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        ArtPackSync.shared.deleteAll()
    }

    override func tearDown() async throws {
        ArtPackSync.shared.deleteAll()
        try? FileManager.default.removeItem(at: folder)
    }

    static let manifest = #"""
    {"schema": "amika-alive/1", "target": "phone", "canvas": {"width": 64, "height": 64}, "base": "base.png",
     "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                 "closed": {"file": "eyes_closed.png", "x": 10, "y": 10, "width": 20, "height": 8}}},
                "mouth": {"default": "closed", "states": {"closed": {"file": null},
                 "a": {"file": "mouth_a.png", "x": 15, "y": 30, "width": 10, "height": 6}}}}}
    """#

    /// A made-up 1x1 PNG header (signature and IHDR: the importer reads the size from it) and a tag. Never decoded.
    static func png(_ tag: String) -> Data {
        var bytes: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13]
        bytes += Array("IHDR".utf8)
        bytes += [0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0]
        return Data(bytes) + Data(tag.utf8)
    }

    /// A stored (uncompressed) zip of `files`, in order.
    static func zip(_ files: [(String, Data)]) -> Data {
        var out = Data(), cd = Data()
        func le16(_ v: Int, _ d: inout Data) { d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF)) }
        func le32(_ v: UInt32, _ d: inout Data) { for i in 0..<4 { d.append(UInt8((v >> (8 * UInt32(i))) & 0xFF)) } }
        for (path, data) in files {
            let name = Data(path.utf8), crc = CRC32.of([UInt8](data)), offset = UInt32(out.count)
            le32(0x0403_4b50, &out); le16(20, &out); le16(0, &out); le16(0, &out); le16(0, &out); le16(0, &out)
            le32(crc, &out); le32(UInt32(data.count), &out); le32(UInt32(data.count), &out)
            le16(name.count, &out); le16(0, &out); out.append(name); out.append(data)
            le32(0x0201_4b50, &cd); le16(20, &cd); le16(20, &cd); le16(0, &cd); le16(0, &cd); le16(0, &cd); le16(0, &cd)
            le32(crc, &cd); le32(UInt32(data.count), &cd); le32(UInt32(data.count), &cd); le16(name.count, &cd)
            for _ in 0..<4 { le16(0, &cd) }
            le32(0, &cd); le32(offset, &cd); cd.append(name)
        }
        let at = out.count
        out.append(cd)
        le32(0x0605_4b50, &out); le16(0, &out); le16(0, &out); le16(files.count, &out); le16(files.count, &out)
        le32(UInt32(cd.count), &out); le32(UInt32(at), &out); le16(0, &out)
        return out
    }

    func write(_ files: [(String, Data)], _ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Self.zip(files).write(to: url)
        return url
    }

    var pack: [(String, Data)] {
        [("layers/phone/manifest.json", Data(Self.manifest.utf8))]
            + ["base.png", "eyes_closed.png", "mouth_a.png"].map { ("layers/phone/\($0)", Self.png($0)) }
    }

    func testAPackZipImportsAndDeleteAllRemovesIt() async throws {
        let sync = ArtPackSync.shared
        await sync.importPack(from: try write(pack, "pack.zip"))
        XCTAssertNil(sync.lastProblem)
        XCTAssertEqual(sync.keptTargets, ["phone"])
        XCTAssertTrue(sync.keptFromFile)
        let store = try XCTUnwrap(ArtPackFiles.store)
        XCTAssertNotNil(store.manifest(target: "phone"))
        // Kept out of backups, like her other private data.
        let root = try XCTUnwrap(ArtPackFiles.root)
        XCTAssertEqual(try root.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
        // The players draw it.
        XCTAssertNotNil(AliveArtLibrary.shared.art)

        // A zip-slip zip is refused, with one sentence, and the imported pack stays.
        await sync.importPack(from: try write(pack + [("layers/phone/../../evil.png", Self.png("x"))], "slip.zip"))
        XCTAssertEqual(sync.lastProblem, ArtPackImport.sentence(.unsafeEntry))
        XCTAssertEqual(sync.keptTargets, ["phone"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.deletingLastPathComponent()
            .appendingPathComponent("evil.png").path))

        // Delete All's art step.
        sync.deleteAll()
        XCTAssertTrue(sync.keptTargets.isEmpty)
        XCTAssertFalse(sync.keptFromFile)
        XCTAssertNil(store.installed())
        XCTAssertFalse(store.hasFiles)
    }
}
