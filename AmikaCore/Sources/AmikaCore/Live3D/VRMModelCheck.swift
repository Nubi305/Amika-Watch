import Foundation

// "Import Her 3D Model" (docs/briefs/live-3d.md, round 3): the person's own VRM, made privately in VRoid Studio, is
// picked in Files on the iPhone. Before anything keeps it, this reads the file as a hostile one could be written:
//
// - the whole file at most 60 MB, read into memory through a bounded read, never mapped (the file could change
//   under a mapping);
// - the GLB container's header and every chunk length checked against the bytes there are (no read past the end, no
//   length that lies, no overflow);
// - the JSON chunk at most 8 MB;
// - every buffer view inside the binary chunk, every accessor's last element inside its buffer view (sparse parts
//   too), every image inside the file with its own PNG IHDR or JPEG SOF at most 4096 px a side;
// - at most 120,000 triangles, counted for every node that draws a mesh (a mesh drawn by 5,000 nodes costs 5,000
//   times), at most 32 images and 64 megapixels of texture in all, and at most 16 MB of accessors with no buffer view
//   (the loader fills those with zeros): the kept model loads at every launch of the 3D look;
// - VRM 1.0 only (VRMC_vrm specVersion "1.0"): a VRM 0.x file is refused with what to do in VRoid Studio;
// - the humanoid bones VRM 1.0 requires, every bone given (optional ones too) on a real node, and the expressions her
//   face needs (aa ih ou ee oh blink), each one an object;
// - every node, mesh, skin and spring index in range, each node with at most one parent and no node its own ancestor;
// - a byte offset, where given, a whole number from 0 up (-1, 4.5, true or "0" is refused, never read as 0);
// - one binary chunk at most.
//
// Every refusal is one plain sentence (`sentence`). Plain Foundation, tested on Linux with made-up GLBs: her real
// model is never in the repository, CI or a test (D-009).

public enum VRMModelCheck {
    public static let maxFileBytes = 60 * 1024 * 1024
    public static let maxJSONBytes = 8 * 1024 * 1024
    public static let maxImageSide = 4096
    public static let maxTriangles = 120_000
    public static let maxImages = 32
    public static let maxTexturePixels = 64 * 1024 * 1024
    /// Accessors with no buffer view are allocated and zero-filled by the loader: at most this many bytes of them.
    public static let maxUnbackedAccessorBytes = 16 * 1024 * 1024
    /// The longest name shown in Settings.
    public static let maxNameLength = 100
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
        /// VRMC_vrm's specVersion is not "1.0".
        case unsupportedVersion(String)
        case tooManyImages(Int)
        /// All the textures together, in megapixels.
        case texturesTooBig(megapixels: Int)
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
        case .unsupportedVersion(let v):
            return "That model says it is VRM \(v.prefix(20)); Amika reads VRM 1.0. Export VRM 1.0 from VRoid Studio. \(kept)"
        case .tooManyImages(let n):
            return "That model has \(n) textures; Amika takes up to 32 on the phone. \(kept)"
        case .texturesTooBig(let mp):
            return "That model's textures add up to \(mp) megapixels; Amika takes up to 64 on the phone. In VRoid Studio, export with a smaller texture size. \(kept)"
        }
    }

    /// Reads `url` into memory through a bounded read (at most 60 MB and one byte more, whatever the file says its
    /// size is, and no mapping: the file cannot change under the check) and checks it.
    public static func check(fileAt url: URL) throws -> (data: Data, summary: Summary) {
        let data = try read(url, limit: maxFileBytes)
        return (data, try check(data))
    }

    /// At most `limit` bytes of `url`; `tooBig` past that, `damaged` when it cannot be read.
    static func read(_ url: URL, limit: Int) throws -> Data {
        let handle: FileHandle
        do { handle = try FileHandle(forReadingFrom: url) } catch { throw Problem.damaged }
        defer { try? handle.close() }
        var data = Data()
        while true {
            let chunk: Data
            do { chunk = try handle.read(upToCount: 1 << 20) ?? Data() } catch { throw Problem.damaged }
            if chunk.isEmpty { break }
            data.append(chunk)
            guard data.count <= limit else { throw Problem.tooBig }
        }
        return data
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
        guard let version = vrm["specVersion"] as? String, version == "1.0" else {
            throw Problem.unsupportedVersion((vrm["specVersion"] as? String) ?? "with no version")
        }
        let binLength = glb.bin?.count ?? 0
        let nodeList = root["nodes"] as? [Any] ?? []
        guard root["nodes"] == nil || root["nodes"] is [Any] else { throw Problem.damaged }
        let nodes = nodeList.count

        // Humanoid bones and expressions.
        let humanBones = (vrm["humanoid"] as? [String: Any])?["humanBones"] as? [String: Any] ?? [:]
        let missingBones = requiredBones.filter { name in
            guard let bone = humanBones[name] as? [String: Any], let node = JSONInt.of(bone["node"]) else { return true }
            return node >= nodes
        }
        if !missingBones.isEmpty { throw Problem.missingBones(missingBones) }
        // Every bone given, the optional ones too, is an object on a real node.
        for (_, value) in humanBones {
            guard let bone = value as? [String: Any], let node = JSONInt.of(bone["node"]), node < nodes else {
                throw Problem.damaged
            }
        }
        let expressionSets = vrm["expressions"] as? [String: Any] ?? [:]
        let presets = (expressionSets["preset"] as? [String: Any]) ?? [:]
        let missingExpressions = requiredExpressions.filter { presets[$0] == nil }
        if !missingExpressions.isEmpty { throw Problem.missingExpressions(missingExpressions) }
        for set in [presets, expressionSets["custom"] as? [String: Any] ?? [:]] {
            for (_, value) in set where !(value is [String: Any]) { throw Problem.damaged }
        }
        guard expressionSets["custom"] == nil || expressionSets["custom"] is [String: Any] else { throw Problem.damaged }

        // The node tree: indices in range, one parent each, no cycles.
        let meshCount = (root["meshes"] as? [Any])?.count ?? 0
        let skinList = root["skins"] as? [Any] ?? []
        var parent = [Int?](repeating: nil, count: nodes)
        var meshOfNode: [Int] = []
        for (i, n) in nodeList.enumerated() {
            guard let node = n as? [String: Any] else { throw Problem.damaged }
            if node["children"] != nil {
                guard let children = node["children"] as? [Any] else { throw Problem.damaged }
                for c in children {
                    guard let child = JSONInt.of(c), child < nodes, child != i, parent[child] == nil else { throw Problem.damaged }
                    parent[child] = i
                }
            }
            if node["mesh"] != nil {
                guard let mesh = JSONInt.of(node["mesh"]), mesh < meshCount else { throw Problem.damaged }
                meshOfNode.append(mesh)
            }
            if node["skin"] != nil {
                guard let skin = JSONInt.of(node["skin"]), skin < skinList.count else { throw Problem.damaged }
            }
        }
        for start in 0..<nodes {
            var at = parent[start], steps = 0
            while let p = at {
                steps += 1
                guard p != start, steps <= nodes else { throw Problem.damaged }
                at = parent[p]
            }
        }
        for s in skinList {
            guard let skin = s as? [String: Any], let joints = skin["joints"] as? [Any],
                  joints.allSatisfy({ JSONInt.of($0).map { $0 < nodes } ?? false }) else { throw Problem.damaged }
            if skin["skeleton"] != nil, (JSONInt.of(skin["skeleton"]).map { $0 >= nodes } ?? true) { throw Problem.damaged }
        }
        for sc in root["scenes"] as? [Any] ?? [] {
            guard let scene = sc as? [String: Any] else { throw Problem.damaged }
            for n in scene["nodes"] as? [Any] ?? [] {
                guard let node = JSONInt.of(n), node < nodes, parent[node] == nil else { throw Problem.damaged }
            }
        }
        // Spring joints and colliders on real nodes.
        if let springBone = extensions["VRMC_springBone"] as? [String: Any] {
            for c in springBone["colliders"] as? [Any] ?? [] {
                guard let collider = c as? [String: Any], let node = JSONInt.of(collider["node"]), node < nodes else {
                    throw Problem.damaged
                }
            }
            for sp in springBone["springs"] as? [Any] ?? [] {
                guard let spring = sp as? [String: Any], let joints = spring["joints"] as? [Any] else { throw Problem.damaged }
                for j in joints {
                    guard let joint = j as? [String: Any], let node = JSONInt.of(joint["node"]), node < nodes else {
                        throw Problem.damaged
                    }
                }
            }
        }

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
            guard let offset = offsetOf(view) else { throw Problem.damaged }
            guard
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
        var unbacked = 0
        for a in accessors {
            guard let accessor = a as? [String: Any], let count = JSONInt.of(accessor["count"]),
                  let componentSize = componentSizes[JSONInt.of(accessor["componentType"]) ?? -1],
                  let components = typeComponents[accessor["type"] as? String ?? ""] else { throw Problem.damaged }
            let element = componentSize * components
            if let viewIndex = JSONInt.of(accessor["bufferView"]) {
                guard viewIndex < viewLengths.count else { throw Problem.damaged }
                let stride = viewStrides[viewIndex] ?? element
                guard stride >= element else { throw Problem.accessorOutOfBounds }
                guard let offset = offsetOf(accessor) else { throw Problem.damaged }
                guard fits(offset: offset, count: count, stride: stride, element: element, in: viewLengths[viewIndex]) else {
                    throw Problem.accessorOutOfBounds
                }
            } else if accessor["bufferView"] != nil {
                throw Problem.damaged
            } else {
                // No buffer view: the loader allocates and zero-fills it.
                let (bytes, overflow) = count.multipliedReportingOverflow(by: element)
                unbacked += overflow ? Int.max / 2 : bytes
                guard unbacked <= maxUnbackedAccessorBytes else { throw Problem.damaged }
            }
            if let sparse = accessor["sparse"] as? [String: Any] {
                guard let n = JSONInt.of(sparse["count"]), n <= count,
                      let indices = sparse["indices"] as? [String: Any], let values = sparse["values"] as? [String: Any],
                      let iv = JSONInt.of(indices["bufferView"]), iv < viewLengths.count,
                      let isize = componentSizes[JSONInt.of(indices["componentType"]) ?? -1],
                      let vv = JSONInt.of(values["bufferView"]), vv < viewLengths.count else { throw Problem.damaged }
                guard let indexOffset = offsetOf(indices), let valueOffset = offsetOf(values) else { throw Problem.damaged }
                guard fits(offset: indexOffset, count: n, stride: isize, element: isize, in: viewLengths[iv]),
                      fits(offset: valueOffset, count: n, stride: element, element: element, in: viewLengths[vv]) else {
                    throw Problem.accessorOutOfBounds
                }
            }
            accessorCounts.append(count)
        }
        // Images: PNG or JPEG inside the file, at most 4096 px a side by their own headers.
        let images = root["images"] as? [Any] ?? []
        guard images.count <= maxImages else { throw Problem.tooManyImages(images.count) }
        var pixels = 0
        for i in images {
            guard let image = i as? [String: Any], image["uri"] == nil, let viewIndex = JSONInt.of(image["bufferView"]),
                  viewIndex < viewLengths.count, let bin = glb.bin else { throw Problem.imageUnreadable }
            let start = bin.startIndex + viewOffsets[viewIndex]
            let bytes = bin[start..<(start + viewLengths[viewIndex])]
            guard let (w, h) = ImageHeader.size(bytes) else { throw Problem.imageUnreadable }
            guard w <= maxImageSide, h <= maxImageSide else { throw Problem.imageTooBig(width: w, height: h) }
            pixels += w * h
            guard pixels <= maxTexturePixels else { throw Problem.texturesTooBig(megapixels: (pixels + 999_999) / 1_000_000) }
        }
        // Triangles: each mesh's own, then counted once for every node that draws it (or once, if none does).
        var meshTriangles: [Int] = []
        for m in root["meshes"] as? [Any] ?? [] {
            var triangles = 0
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
            meshTriangles.append(triangles)
        }
        var triangles = meshTriangles.reduce(0, +)
        var drawn = 0
        for mesh in meshOfNode {
            drawn += meshTriangles[mesh]
            guard drawn <= maxTriangles else { throw Problem.tooManyTriangles(drawn) }
        }
        triangles = max(triangles, drawn)
        guard triangles <= maxTriangles else { throw Problem.tooManyTriangles(triangles) }
        let springs = ((extensions["VRMC_springBone"] as? [String: Any])?["springs"] as? [Any])?.count ?? 0
        let name = String((((vrm["meta"] as? [String: Any])?["name"] as? String) ?? "").prefix(maxNameLength))
        return Summary(name: name, triangles: triangles, images: images.count, springs: springs,
                       expressions: presets.keys.sorted())
    }

    /// A byte offset: 0 when absent, the whole number given, or nil (refused) for anything else.
    static func offsetOf(_ object: [String: Any]) -> Int? {
        guard let value = object["byteOffset"] else { return 0 }
        return JSONInt.of(value)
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

    /// Every length checked against the bytes there are; chunks of other types are skipped, as glTF allows.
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
            } else if type == binType {
                // One binary chunk; a second one is not glTF.
                guard bin == nil else { throw VRMModelCheck.Problem.damaged }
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
