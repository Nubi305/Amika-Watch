import Foundation
import Testing
@testable import AmikaCore

// "Import Her 3D Model": every file here is made up in the test, byte by byte (D-009: no real model in a test). The
// made-up VRM is the smallest that passes: one triangle, one PNG header, the 15 required bones, the six expressions.

/// A made-up VRM 1.0, changed by the test before it is written.
private struct MadeUpVRM {
    var root: [String: Any]
    var bin: Data

    init(imageWidth: Int = 512, imageHeight: Int = 512, jpeg: Bool = false) {
        var bin = Data()
        // POSITION: 3 x VEC3 float (36 bytes); indices: 3 x ushort, padded to 8.
        for _ in 0..<9 { bin.append(contentsOf: [0, 0, 0, 0]) }
        bin.append(contentsOf: [0, 0, 1, 0, 2, 0, 0, 0])
        let image = jpeg ? Self.jpegHeader(width: imageWidth, height: imageHeight) : Self.pngHeader(width: imageWidth, height: imageHeight)
        let imageOffset = bin.count
        bin.append(image)
        while bin.count % 4 != 0 { bin.append(0) }
        self.bin = bin
        var bones: [String: Any] = [:]
        for (i, name) in VRMModelCheck.requiredBones.enumerated() { bones[name] = ["node": i] }
        var presets: [String: Any] = [:]
        for name in VRMModelCheck.requiredExpressions { presets[name] = [String: Any]() }
        let meta: [String: Any] = ["name": "Made-up test figure"]
        let vrm: [String: Any] = ["specVersion": "1.0", "meta": meta,
                                  "humanoid": ["humanBones": bones] as [String: Any],
                                  "expressions": ["preset": presets] as [String: Any]]
        let nodes: [[String: Any]] = (0..<VRMModelCheck.requiredBones.count).map { _ in [String: Any]() }
        let views: [[String: Any]] = [["buffer": 0, "byteOffset": 0, "byteLength": 36],
                                      ["buffer": 0, "byteOffset": 36, "byteLength": 6],
                                      ["buffer": 0, "byteOffset": imageOffset, "byteLength": image.count]]
        let accessors: [[String: Any]] = [["bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3"],
                                          ["bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"]]
        let primitive: [String: Any] = ["attributes": ["POSITION": 0] as [String: Any], "indices": 1]
        let imageEntry: [String: Any] = ["bufferView": 2, "mimeType": jpeg ? "image/jpeg" : "image/png"]
        var r: [String: Any] = [:]
        r["asset"] = ["version": "2.0"] as [String: Any]
        r["extensionsUsed"] = ["VRMC_vrm"]
        r["extensions"] = ["VRMC_vrm": vrm] as [String: Any]
        r["nodes"] = nodes
        r["buffers"] = [["byteLength": bin.count] as [String: Any]]
        r["bufferViews"] = views
        r["accessors"] = accessors
        r["meshes"] = [["primitives": [primitive]] as [String: Any]]
        r["images"] = [imageEntry]
        root = r
    }

    static func pngHeader(width: Int, height: Int) -> Data {
        func be(_ v: Int) -> [UInt8] { [UInt8(v >> 24 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF)] }
        var b: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        b += be(13)
        b += Array("IHDR".utf8)
        b += be(width)
        b += be(height)
        b += [8, 6, 0, 0, 0]
        return Data(b)
    }

    static func jpegHeader(width: Int, height: Int) -> Data {
        // SOI, an APP0 of 16 bytes, then SOF0 with height and width.
        var b: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]
        b += [UInt8](repeating: 0, count: 14)
        b += [0xFF, 0xC0, 0x00, 0x11, 0x08]
        b += [UInt8(height >> 8), UInt8(height & 0xFF), UInt8(width >> 8), UInt8(width & 0xFF)]
        b += [UInt8](repeating: 0, count: 10)
        return Data(b)
    }

    var vrm: [String: Any] {
        get { (root["extensions"] as! [String: Any])["VRMC_vrm"] as! [String: Any] }
        set {
            var e = root["extensions"] as! [String: Any]
            e["VRMC_vrm"] = newValue
            root["extensions"] = e
        }
    }

    func data() -> Data {
        GLBFile(json: try! JSONSerialization.data(withJSONObject: root, options: [.sortedKeys]), bin: bin).data()
    }
}

private func problem(_ data: Data) -> VRMModelCheck.Problem? {
    do {
        _ = try VRMModelCheck.check(data)
        return nil
    } catch let p as VRMModelCheck.Problem {
        return p
    } catch {
        Issue.record("not a Problem: \(error)")
        return nil
    }
}

private func le(_ v: UInt32) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }

/// Overwrites 4 bytes at `at` with `v`, little-endian.
private func patched(_ data: Data, at: Int, _ v: UInt32) -> Data {
    var d = data
    d.replaceSubrange(at..<(at + 4), with: le(v))
    return d
}

@Suite("Import Her 3D Model: the file check")
struct VRMModelCheckTests {
    @Test func aWholeMadeUpVRMPasses() throws {
        let summary = try VRMModelCheck.check(MadeUpVRM().data())
        #expect(summary.name == "Made-up test figure")
        #expect(summary.triangles == 1)
        #expect(summary.images == 1)
        #expect(Set(VRMModelCheck.requiredExpressions).isSubset(of: summary.expressions))
        // A JPEG texture passes too.
        #expect(problem(MadeUpVRM(jpeg: true).data()) == nil)
        // And the container round-trips.
        let glb = try GLBFile.parse(MadeUpVRM().data())
        #expect(glb.data() == MadeUpVRM().data())
    }

    @Test func aFileCutShortAnywhereIsRefusedNeverRead() {
        let data = MadeUpVRM().data()
        // Every length from empty to one byte short, the chunk boundaries among them.
        for n in 0..<data.count {
            let cut = data.prefix(n)
            let p = problem(Data(cut))
            #expect(p == .notGLB || p == .damaged, "cut at \(n): \(String(describing: p))")
        }
        // Cut at the boundaries with the header's total length told to match: the chunk lengths now lie.
        let jsonLength = Int(data[12]) | Int(data[13]) << 8 | Int(data[14]) << 16 | Int(data[15]) << 24
        for n in [12, 16, 20, 20 + jsonLength, 28 + jsonLength, data.count - 1] {
            let cut = patched(Data(data.prefix(n)), at: 8, UInt32(n))
            #expect(problem(cut) == .damaged, "cut at \(n)")
        }
    }

    @Test func lengthsThatLieAreRefused() {
        let data = MadeUpVRM().data()
        let jsonLength = Int(data[12]) | Int(data[13]) << 8 | Int(data[14]) << 16 | Int(data[15]) << 24
        // The header's total, the JSON chunk's length, the BIN chunk's length: too big, huge, and too small.
        for (at, v) in [(8, UInt32(data.count + 4)), (8, UInt32.max), (12, UInt32(data.count)), (12, UInt32.max),
                        (20 + jsonLength, UInt32.max), (20 + jsonLength, UInt32(data.count))] {
            #expect(problem(patched(data, at: at, v)) == .damaged, "at \(at) = \(v)")
        }
        // A JSON chunk that is not first.
        #expect(problem(patched(data, at: 16, GLBFile.binType)) == .damaged)
    }

    @Test func notAGLBIsSaidSo() {
        #expect(problem(Data("hello".utf8)) == .notGLB)
        #expect(problem(Data(repeating: 0, count: 64)) == .notGLB)
        // glTF version 1.
        #expect(problem(patched(MadeUpVRM().data(), at: 4, 1)) == .notGLB)
    }

    @Test func aHugeJSONChunkIsNotRead() {
        var glb = try! GLBFile.parse(MadeUpVRM().data())
        glb.json = Data(repeating: 0x20, count: VRMModelCheck.maxJSONBytes + 4)
        #expect(problem(glb.data()) == .jsonTooBig)
        glb.json = Data("{not json".utf8)
        #expect(problem(glb.data()) == .notJSON)
    }

    @Test func aFileOver60MBIsRefusedFirst() {
        #expect(problem(Data(count: VRMModelCheck.maxFileBytes + 1)) == .tooBig)
    }

    @Test func vrm0IsAskedToBeExportedAsVRM1() {
        var m = MadeUpVRM()
        m.root["extensions"] = ["VRM": ["exporterVersion": "VRoid Studio-1.0"]]
        #expect(problem(m.data()) == .vrm0)
        #expect(VRMModelCheck.sentence(.vrm0).contains("export VRM 1.0"))
        m.root["extensions"] = [String: Any]()
        #expect(problem(m.data()) == .notVRM)
    }

    @Test func missingExpressionsAreNamed() {
        var m = MadeUpVRM()
        var vrm = m.vrm
        var presets = (vrm["expressions"] as! [String: Any])["preset"] as! [String: Any]
        presets["oh"] = nil
        presets["blink"] = nil
        vrm["expressions"] = ["preset": presets]
        m.vrm = vrm
        #expect(problem(m.data()) == .missingExpressions(["oh", "blink"]))
        #expect(VRMModelCheck.sentence(.missingExpressions(["oh", "blink"])).contains("oh, blink"))
    }

    @Test func missingOrDanglingBonesAreNamed() {
        var m = MadeUpVRM()
        var vrm = m.vrm
        var humanoid = vrm["humanoid"] as! [String: Any]
        var bones = humanoid["humanBones"] as! [String: Any]
        bones["head"] = nil
        bones["leftFoot"] = ["node": 999]
        humanoid["humanBones"] = bones
        vrm["humanoid"] = humanoid
        m.vrm = vrm
        #expect(problem(m.data()) == .missingBones(["head", "leftFoot"]))
        // Node 0 and node 1 are real nodes (the made-up hips and spine are on them); JSON true is not a node.
        bones["head"] = ["node": 2]
        bones["leftFoot"] = ["node": 11]
        bones["spine"] = ["node": true]
        humanoid["humanBones"] = bones
        vrm["humanoid"] = humanoid
        m.vrm = vrm
        #expect(problem(m.data()) == .missingBones(["spine"]))
    }

    @Test func anOversizedImageIsRefusedByItsOwnHeader() {
        #expect(problem(MadeUpVRM(imageWidth: 4096, imageHeight: 4096).data()) == nil)
        #expect(problem(MadeUpVRM(imageWidth: 4097, imageHeight: 16).data()) == .imageTooBig(width: 4097, height: 16))
        #expect(problem(MadeUpVRM(imageWidth: 16, imageHeight: 65_535, jpeg: true).data()) == .imageTooBig(width: 16, height: 65_535))
        // An IHDR claiming 2^31 a side.
        #expect(problem(MadeUpVRM(imageWidth: 0x7FFF_FFFF, imageHeight: 1).data()) == .imageTooBig(width: 0x7FFF_FFFF, height: 1))
    }

    @Test func imagesThatAreNotEmbeddedPNGOrJPEGAreRefused() {
        var m = MadeUpVRM()
        m.root["images"] = [["uri": "https://example.invalid/skin.png"]]
        #expect(problem(m.data()) == .imageUnreadable)
        m = MadeUpVRM()
        m.root["images"] = [["bufferView": 0, "mimeType": "image/png"]]  // the vertex data, not an image
        #expect(problem(m.data()) == .imageUnreadable)
        m = MadeUpVRM()
        m.root["images"] = [["bufferView": 99]]
        #expect(problem(m.data()) == .imageUnreadable)
    }

    @Test func anAccessorPastItsBufferViewIsRefused() {
        var m = MadeUpVRM()
        m.root["accessors"] = [["bufferView": 0, "componentType": 5126, "count": 4, "type": "VEC3"],  // 48 > 36
                               ["bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"]]
        #expect(problem(m.data()) == .accessorOutOfBounds)
        // A count that overflows count x stride.
        m.root["accessors"] = [["bufferView": 0, "componentType": 5126, "count": Int.max / 2, "type": "VEC3"],
                               ["bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"]]
        #expect(problem(m.data()) == .accessorOutOfBounds)
        // An offset past the view.
        m.root["accessors"] = [["bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3", "byteOffset": 4],
                               ["bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"]]
        #expect(problem(m.data()) == .accessorOutOfBounds)
        // A stride smaller than the element.
        m = MadeUpVRM()
        var views = m.root["bufferViews"] as! [[String: Any]]
        views[0]["byteStride"] = 4
        m.root["bufferViews"] = views
        #expect(problem(m.data()) == .accessorOutOfBounds)
        // A sparse part past its view.
        m = MadeUpVRM()
        m.root["accessors"] = [["bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3",
                                "sparse": ["count": 3, "indices": ["bufferView": 1, "componentType": 5125],
                                           "values": ["bufferView": 1]]],
                               ["bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"]]
        #expect(problem(m.data()) == .accessorOutOfBounds)
    }

    @Test func viewsAndBuffersOutsideTheFileAreRefused() {
        var m = MadeUpVRM()
        var views = m.root["bufferViews"] as! [[String: Any]]
        views[1]["byteLength"] = 1_000_000
        m.root["bufferViews"] = views
        #expect(problem(m.data()) == .damaged)
        m = MadeUpVRM()
        m.root["buffers"] = [["byteLength": 16, "uri": "data:application/octet-stream;base64,AAAA"]]
        #expect(problem(m.data()) == .damaged)
        m = MadeUpVRM()
        m.root["accessors"] = [["bufferView": 0, "componentType": 1234, "count": 3, "type": "VEC3"]]
        #expect(problem(m.data()) == .damaged)
        m = MadeUpVRM()
        m.root["meshes"] = [["primitives": [["attributes": ["POSITION": 7]]]]]
        #expect(problem(m.data()) == .damaged)
        m = MadeUpVRM()
        var negative = m.root["bufferViews"] as! [[String: Any]]
        negative[0]["byteOffset"] = -4
        m.root["bufferViews"] = negative
        #expect(problem(m.data()) == .damaged)
    }

    @Test func tooManyTrianglesIsRefusedWithTheCount() {
        var m = MadeUpVRM()
        // 120,003 indices without the bytes for them would be out of bounds; an accessor with no buffer view (all
        // zeros, as glTF allows) has a count and no bytes.
        m.root["accessors"] = [["bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3"],
                               ["componentType": 5125, "count": 360_003, "type": "SCALAR"]]
        #expect(problem(m.data()) == .tooManyTriangles(120_001))
        m.root["accessors"] = [["bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3"],
                               ["componentType": 5125, "count": 360_000, "type": "SCALAR"]]
        #expect(problem(m.data()) == nil)
    }

    @Test func everyRefusalIsOnePlainSentenceThatSaysNothingChanged() {
        let all: [VRMModelCheck.Problem] = [.tooBig, .notGLB, .damaged, .jsonTooBig, .notJSON, .vrm0, .notVRM,
                                             .missingBones(["head"]), .missingExpressions(["aa"]),
                                             .imageTooBig(width: 8192, height: 8192), .imageUnreadable,
                                             .accessorOutOfBounds, .tooManyTriangles(200_000)]
        for p in all {
            let s = VRMModelCheck.sentence(p)
            #expect(s.hasSuffix("Nothing was changed."), "\(p)")
            #expect(!s.contains("Problem") && !s.contains("nil"), "\(p)")
        }
    }

    @Test func randomBytesNeverCrashTheCheck() {
        // Made-up noise with a valid header, then flips in a whole file: the check returns or refuses.
        var seed: UInt64 = 0x5EED
        func next() -> UInt64 { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return seed >> 33 }
        let good = MadeUpVRM().data()
        for _ in 0..<400 {
            var d = good
            for _ in 0..<(1 + Int(next() % 6)) {
                d[Int(next() % UInt64(d.count))] = UInt8(next() & 0xFF)
            }
            _ = problem(d)
        }
    }
}

@Suite("Import Her 3D Model: her model stays on this iPhone")
struct Her3DModelStaysTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    @Test func theImporterNeverSendsLogsOrBacksItUp() throws {
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Live3D/Live3DImport.swift"), encoding: .utf8)
        let code = source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
        // Never to the Watch, a Mac or the network; nothing about the file logged (D-009).
        for word in ["WatchConnectivity", "WCSession", "transferFile", "sendMessage", "URLSession", "URLRequest", "Logger",
                     "print(", "NSLog", "os_log", "BridgeClient", "ubiquity"] {
            #expect(!code.contains(word), "\(word)")
        }
        // Kept out of backups, unreadable while locked, read mapped only if safe.
        #expect(code.contains("isExcludedFromBackup = true"))
        #expect(code.contains(".completeFileProtection") && code.contains("FileProtectionType.complete]"))
        #expect(code.contains("VRMModelCheck.check(fileAt:") && !code.contains(".alwaysMapped"))
        let check = try String(contentsOf: Self.repo.appendingPathComponent("AmikaCore/Sources/AmikaCore/Live3D/VRMModelCheck.swift"), encoding: .utf8)
        #expect(check.contains("options: .mappedIfSafe") && !check.contains("options: .alwaysMapped"))
        // Checked, then tuned, off the main thread.
        #expect(code.contains("Task.detached") && code.contains("VRMModelCheck.check(") && code.contains("SpringTuner.tune("))
    }

    @Test func privacySaysSo() throws {
        let privacy = try String(contentsOf: Self.repo.appendingPathComponent("PRIVACY.md"), encoding: .utf8)
        #expect(privacy.contains("Her 3D model, if you import one"))
        #expect(privacy.contains("Never sent to the Watch"))
    }
}
