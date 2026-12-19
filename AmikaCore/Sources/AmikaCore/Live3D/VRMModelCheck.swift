import Foundation

// "Import Her 3D Model" (docs/briefs/live-3d.md, round 3): the person's own VRM, made privately in VRoid Studio, is
// picked in Files on the iPhone. Before anything keeps it, this reads the file as a hostile one could be written:
//
// - the whole file at most 60 MB, read from a copy or mapped only if safe (never .alwaysMapped: the file could change
//   under a mapping);
// - the GLB container's header and every chunk length checked against the bytes there are (no read past the end, no
//   length that lies, no overflow);
// - the JSON chunk at most 8 MB;
// - every buffer view inside the binary chunk, every accessor's last element inside its buffer view (sparse parts
//   too), every image inside the file with its own PNG IHDR or JPEG SOF at most 4096 px a side;
// - at most 120,000 triangles;
// - VRM 1.0 only (VRMC_vrm): a VRM 0.x file is refused with what to do in VRoid Studio;
// - the humanoid bones VRM 1.0 requires, and the expressions her face needs (aa ih ou ee oh blink).
//
// Every refusal is one plain sentence (`sentence`). Plain Foundation, tested on Linux with made-up GLBs: her real
// model is never in the repository, CI or a test (D-009).

public enum VRMModelCheck {
    public static let maxFileBytes = 60 * 1024 * 1024
    public static let maxJSONBytes = 8 * 1024 * 1024
    public static let maxImageSide = 4096
    public static let maxTriangles = 120_000
    public static let requiredExpressions = ["aa", "ih", "ou", "ee", "oh", "blink"]
    /// VRM 1.0's required humanoid bones (VRMC_vrm humanoid).
    public static let requiredBones = ["hips", "spine", "head", "leftUpperArm", "leftLowerArm", "leftHand",
                                       "rightUpperArm", "rightLowerArm", "rightHand", "leftUpperLeg", "leftLowerLeg",
                                       "leftFoot", "rightUpperLeg", "rightLowerLeg", "rightFoot"]

    public enum Problem: Error, Equatable, Sendable {
        case tooBig
        case notGLB
        /// A length that runs past the file, a chunk cut short, an index to nothing.
        case damaged
        case jsonTooBig
        case notJSON
        case vrm0
        case notVRM
        case missingBones([String])
        case missingExpressions([String])
        /// An image wider or taller than 4096 px.
        case imageTooBig(width: Int, height: Int)
        /// An image that is not a PNG or JPEG kept inside the file.
        case imageUnreadable
        /// An accessor that reads past its buffer view.
        case accessorOutOfBounds
        case tooManyTriangles(Int)
    }

    /// What the model is, once it passes.
    public struct Summary: Equatable, Sendable {
        public var name: String
        public var triangles: Int
        public var images: Int
        public var springs: Int
        public var expressions: [String]
    }

    /// One plain sentence for Settings: what is wrong and that nothing changed.
    public static func sentence(_ problem: Problem) -> String {
        let kept = "Nothing was changed."
        switch problem {
        case .tooBig: return "That file is over 60 MB, more than Amika can load on the phone. \(kept)"
        case .notGLB: return "That file isn't a VRM model. Pick the .vrm file VRoid Studio exported. \(kept)"
        case .damaged: return "That VRM file is damaged or cut short, so Amika didn't load it. \(kept)"
        case .jsonTooBig: return "That VRM file's description part is over 8 MB, so Amika didn't read it. \(kept)"
        case .notJSON: return "That VRM file's description part can't be read, so Amika didn't load it. \(kept)"
        case .vrm0:
            return "That model is VRM 0.x. In VRoid Studio, export VRM 1.0 and import that file instead. \(kept)"
        case .notVRM: return "That file is a 3D model but not a VRM avatar. Export it from VRoid Studio as VRM 1.0. \(kept)"
        case .missingBones(let names):
            return "That model is missing body bones Amika needs (\(names.joined(separator: ", "))). \(kept)"
        case .missingExpressions(let names):
            return "That model is missing expressions Amika needs for talking and blinking (\(names.joined(separator: ", "))). In VRoid Studio, keep the default expressions when you export. \(kept)"
        case .imageTooBig(let w, let h):
            return "That model has a \(w) x \(h) texture; Amika takes textures up to 4096 px a side. In VRoid Studio, export with a smaller texture size. \(kept)"
        case .imageUnreadable:
            return "That model has a texture that isn't a PNG or JPEG inside the file. \(kept)"
        case .accessorOutOfBounds: return "That VRM file has data that points outside itself, so Amika didn't load it. \(kept)"
        case .tooManyTriangles(let n):
            return "That model has \(n.formatted()) triangles; Amika takes up to 120,000 on the phone. In VRoid Studio, lower the polygon count when you export. \(kept)"
        }
    }

    /// Reads `url` safely (a copy, or a mapping only where the system says it is safe) and checks it.
    public static func check(fileAt url: URL) throws -> (data: Data, summary: Summary) {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= maxFileBytes else { throw Problem.tooBig }
        let data: Data
        do { data = try Data(contentsOf: url, options: .mappedIfSafe) } catch { throw Problem.damaged }
        return (data, try check(data))
    }

    /// Checks a whole VRM file in memory.
    public static func check(_ data: Data) throws -> Summary {
        guard data.count <= maxFileBytes else { throw Problem.tooBig }
        let glb = try GLBFile.parse(data)
        guard let object = try? JSONSerialization.jsonObject(with: glb.json), let root = object as? [String: Any] else {
            throw Problem.notJSON
        }
        let extensions = root["extensions"] as? [String: Any] ?? [:]
        guard let vrm = extensions["VRMC_vrm"] as? [String: Any] else {
            throw extensions["VRM"] != nil ? Problem.vrm0 : Problem.notVRM
        }
        let binLength = glb.bin?.count ?? 0
        let nodes = (root["nodes"] as? [Any])?.count ?? 0

        // Humanoid bones and expressions.
        let humanBones = (vrm["humanoid"] as? [String: Any])?["humanBones"] as? [String: Any] ?? [:]
        let missingBones = requiredBones.filter { name in
            guard let bone = humanBones[name] as? [String: Any], let node = JSONInt.of(bone["node"]) else { return true }
            return node >= nodes
        }
        if !missingBones.isEmpty { throw Problem.missingBones(missingBones) }
        let presets = ((vrm["expressions"] as? [String: Any])?["preset"] as? [String: Any]) ?? [:]
        let missingExpressions = requiredExpressions.filter { presets[$0] == nil }
        if !missingExpressions.isEmpty { throw Problem.missingExpressions(missingExpressions) }

        // Buffers: one, the GLB's binary chunk; nothing fetched from elsewhere.
        let buffers = root["buffers"] as? [Any] ?? []
        for (i, b) in buffers.enumerated() {
            guard let buffer = b as? [String: Any], i == 0, buffer["uri"] == nil,
                  let length = JSONInt.of(buffer["byteLength"]), length <= binLength else { throw Problem.damaged }
        }
        // Buffer views inside the binary chunk.
        var viewLengths: [Int] = []
        var viewStrides: [Int?] = []
        var viewOffsets: [Int] = []
        for v in root["bufferViews"] as? [Any] ?? [] {
            guard let view = v as? [String: Any], JSONInt.of(view["buffer"]) == 0, !buffers.isEmpty,
                  let length = JSONInt.of(view["byteLength"]) else { throw Problem.damaged }
            let offset = JSONInt.of(view["byteOffset"]) ?? 0
            guard view["byteOffset"] == nil || JSONInt.of(view["byteOffset"]) != nil,
                  offset <= binLength, length <= binLength - offset else { throw Problem.damaged }
            var stride: Int?
            if view["byteStride"] != nil {
                guard let s = JSONInt.of(view["byteStride"]), (4...252).contains(s) else { throw Problem.damaged }
                stride = s
            }
            viewLengths.append(length)
            viewStrides.append(stride)
            viewOffsets.append(offset)
        }
        // Accessors: the last element inside the buffer view.
        let accessors = root["accessors"] as? [Any] ?? []
        var accessorCounts: [Int] = []
        for a in accessors {
            guard let accessor = a as? [String: Any], let count = JSONInt.of(accessor["count"]),
                  let componentSize = componentSizes[JSONInt.of(accessor["componentType"]) ?? -1],
                  let components = typeComponents[accessor["type"] as? String ?? ""] else { throw Problem.damaged }
            let element = componentSize * components
            if let viewIndex = JSONInt.of(accessor["bufferView"]) {
                guard viewIndex < viewLengths.count else { throw Problem.damaged }
                let stride = viewStrides[viewIndex] ?? element
                guard stride >= element else { throw Problem.accessorOutOfBounds }
                let offset = JSONInt.of(accessor["byteOffset"]) ?? 0
                guard fits(offset: offset, count: count, stride: stride, element: element, in: viewLengths[viewIndex]) else {
                    throw Problem.accessorOutOfBounds
                }
            } else if accessor["bufferView"] != nil {
                throw Problem.damaged
            }
            if let sparse = accessor["sparse"] as? [String: Any] {
                guard let n = JSONInt.of(sparse["count"]), n <= count,
                      let indices = sparse["indices"] as? [String: Any], let values = sparse["values"] as? [String: Any],
                      let iv = JSONInt.of(indices["bufferView"]), iv < viewLengths.count,
                      let isize = componentSizes[JSONInt.of(indices["componentType"]) ?? -1],
                      let vv = JSONInt.of(values["bufferView"]), vv < viewLengths.count else { throw Problem.damaged }
                guard fits(offset: JSONInt.of(indices["byteOffset"]) ?? 0, count: n, stride: isize, element: isize, in: viewLengths[iv]),
                      fits(offset: JSONInt.of(values["byteOffset"]) ?? 0, count: n, stride: element, element: element, in: viewLengths[vv]) else {
                    throw Problem.accessorOutOfBounds
                }
            }
            accessorCounts.append(count)
        }
        // Images: PNG or JPEG inside the file, at most 4096 px a side by their own headers.
        let images = root["images"] as? [Any] ?? []
        for i in images {
            guard let image = i as? [String: Any], image["uri"] == nil, let viewIndex = JSONInt.of(image["bufferView"]),
                  viewIndex < viewLengths.count, let bin = glb.bin else { throw Problem.imageUnreadable }
            let start = bin.startIndex + viewOffsets[viewIndex]
            let bytes = bin[start..<(start + viewLengths[viewIndex])]
            guard let (w, h) = ImageHeader.size(bytes) else { throw Problem.imageUnreadable }
            guard w <= maxImageSide, h <= maxImageSide else { throw Problem.imageTooBig(width: w, height: h) }
        }
        // Triangles.
        var triangles = 0
        for m in root["meshes"] as? [Any] ?? [] {
            guard let mesh = m as? [String: Any] else { throw Problem.damaged }
            for p in mesh["primitives"] as? [Any] ?? [] {
                guard let primitive = p as? [String: Any] else { throw Problem.damaged }
                let mode = JSONInt.of(primitive["mode"]) ?? 4
                let attributes = primitive["attributes"] as? [String: Any] ?? [:]
                let source = JSONInt.of(primitive["indices"]) ?? JSONInt.of(attributes["POSITION"])
                guard let index = source, index < accessorCounts.count else { throw Problem.damaged }
                let n = accessorCounts[index]
                let t = mode == 4 ? n / 3 : (mode == 5 || mode == 6 ? max(0, n - 2) : 0)
                triangles += t
                guard triangles <= maxTriangles else { throw Problem.tooManyTriangles(triangles) }
            }
        }
        let springs = ((extensions["VRMC_springBone"] as? [String: Any])?["springs"] as? [Any])?.count ?? 0
        let name = ((vrm["meta"] as? [String: Any])?["name"] as? String) ?? ""
        return Summary(name: name, triangles: triangles, images: images.count, springs: springs,
                       expressions: presets.keys.sorted())
    }

    static let componentSizes: [Int: Int] = [5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4]
    static let typeComponents: [String: Int] = ["SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16]

    /// offset + stride * (count - 1) + element <= length, with no overflow.
    static func fits(offset: Int, count: Int, stride: Int, element: Int, in length: Int) -> Bool {
        guard offset >= 0, count >= 0, offset <= length else { return false }
        guard count > 0 else { return true }
        let (span, o1) = stride.multipliedReportingOverflow(by: count - 1)
        let (end, o2) = span.addingReportingOverflow(element)
        guard !o1, !o2 else { return false }
        return end <= length - offset
    }
}

/// A JSON number that is a whole, non-negative Int, or nil.
enum JSONInt {
    static func of(_ value: Any?) -> Int? {
        guard let value, !isBoolean(value) else { return nil }
        if let i = value as? Int { return i >= 0 ? i : nil }
        if let d = value as? Double, d >= 0, d < 9e15, d == d.rounded() { return Int(d) }
        if let n = value as? NSNumber {
            let d = n.doubleValue
            return d >= 0 && d < 9e15 && d == d.rounded() ? Int(d) : nil
        }
        return nil
    }

    /// JSON `true`/`false`, and only that: `value is Bool` also holds for the numbers 0 and 1 once they are
    /// NSNumbers, which refused a model whose hips are node 0.
    static func isBoolean(_ value: Any) -> Bool {
        if value is Bool && !(value is NSNumber) { return true }
        guard let n = value as? NSNumber else { return false }
        return type(of: n) == booleanClass
    }

    /// The class JSON `true`/`false` come back as, on Apple's Foundation and on Linux's.
    private static let booleanClass: AnyClass = type(of: NSNumber(value: true))
}

/// The binary glTF container: a 12-byte header, a JSON chunk, an optional binary chunk.
public struct GLBFile: Sendable {
    public var json: Data
    public var bin: Data?

    static let magic: UInt32 = 0x4654_6C67  // "glTF"
    static let jsonType: UInt32 = 0x4E4F_534A  // "JSON"
    static let binType: UInt32 = 0x004E_4942  // "BIN\0"

    public init(json: Data, bin: Data?) {
        self.json = json
        self.bin = bin
    }

    /// Every length checked against the bytes there are; chunks after the binary one are skipped, as glTF allows.
    public static func parse(_ data: Data) throws -> GLBFile {
        let bytes = data
        func u32(_ at: Int) -> UInt32? {
            guard at >= 0, at <= bytes.count - 4 else { return nil }
            let i = bytes.startIndex + at
            return UInt32(bytes[i]) | UInt32(bytes[i + 1]) << 8 | UInt32(bytes[i + 2]) << 16 | UInt32(bytes[i + 3]) << 24
        }
        guard bytes.count >= 12, u32(0) == magic else { throw VRMModelCheck.Problem.notGLB }
        guard u32(4) == 2 else { throw VRMModelCheck.Problem.notGLB }
        guard let total = u32(8), Int(total) == bytes.count else { throw VRMModelCheck.Problem.damaged }
        var at = 12
        var json: Data?
        var bin: Data?
        while at < bytes.count {
            guard let length = u32(at).map(Int.init), let type = u32(at + 4) else { throw VRMModelCheck.Problem.damaged }
            let start = at + 8
            guard length <= bytes.count - start else { throw VRMModelCheck.Problem.damaged }
            if json == nil {
                guard type == jsonType else { throw VRMModelCheck.Problem.damaged }
                guard length <= VRMModelCheck.maxJSONBytes else { throw VRMModelCheck.Problem.jsonTooBig }
                json = bytes.subdata(in: (bytes.startIndex + start)..<(bytes.startIndex + start + length))
            } else if bin == nil, type == binType {
                bin = bytes.subdata(in: (bytes.startIndex + start)..<(bytes.startIndex + start + length))
            }
            at = start + length
        }
        guard let json else { throw VRMModelCheck.Problem.damaged }
        return GLBFile(json: json, bin: bin)
    }

    /// The file's bytes: chunks padded to 4 bytes (the JSON with spaces, the binary with zeros).
    public func data() -> Data {
        func le(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }
        var j = json
        while j.count % 4 != 0 { j.append(0x20) }
        var b = bin
        if b != nil { while b!.count % 4 != 0 { b!.append(0) } }
        let total = 12 + 8 + j.count + (b.map { 8 + $0.count } ?? 0)
        var out = Data()
        out.reserveCapacity(total)
        out.append(contentsOf: [0x67, 0x6C, 0x54, 0x46] + le(2) + le(total))
        out.append(contentsOf: le(j.count) + [0x4A, 0x53, 0x4F, 0x4E])
        out.append(j)
        if let b {
            out.append(contentsOf: le(b.count) + [0x42, 0x49, 0x4E, 0x00])
            out.append(b)
        }
        return out
    }
}

/// An image's size from its own header: a PNG's IHDR, or a JPEG's first SOF marker. Nil for anything else.
enum ImageHeader {
    static func size(_ bytes: Data) -> (Int, Int)? {
        let b = bytes
        let s = b.startIndex
        func at(_ i: Int) -> Int? { i >= 0 && i < b.count ? Int(b[s + i]) : nil }
        func be16(_ i: Int) -> Int? { guard let x = at(i), let y = at(i + 1) else { return nil }; return x << 8 | y }
        func be32(_ i: Int) -> Int? { guard let x = be16(i), let y = be16(i + 2) else { return nil }; return x << 16 | y }
        // PNG: signature, then the IHDR chunk: length 13, "IHDR", width, height.
        if b.count >= 24, Array(b.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] {
            guard Array(b[(s + 12)..<(s + 16)]) == Array("IHDR".utf8), let w = be32(16), let h = be32(20), w > 0, h > 0 else {
                return nil
            }
            return (w, h)
        }
        // JPEG: SOI, then markers with lengths until a SOF (C0-CF but C4, C8, CC).
        guard at(0) == 0xFF, at(1) == 0xD8 else { return nil }
        var i = 2
        var steps = 0
        while i + 4 <= b.count, steps < 10_000 {
            steps += 1
            guard at(i) == 0xFF, let marker = at(i + 1) else { return nil }
            if marker == 0xFF { i += 1; continue }  // fill byte
            if marker == 0xD8 || (0xD0...0xD7).contains(marker) || marker == 0x01 { i += 2; continue }
            guard marker != 0xD9, marker != 0xDA, let length = be16(i + 2), length >= 2 else { return nil }
            if (0xC0...0xCF).contains(marker), ![0xC4, 0xC8, 0xCC].contains(marker) {
                guard let h = be16(i + 5), let w = be16(i + 7), w > 0, h > 0 else { return nil }
                return (w, h)
            }
            i += 2 + length
        }
        return nil
    }
}
