import Foundation

// A zip file read for "Import her art" (ArtPackImport): the central directory listed and checked before anything is
// written, then one entry at a time decompressed in memory. Plain Swift so it is tested on Linux and needs nothing
// the iPhone does not have: stored and deflated entries only (what Finder, `zip` and Python's zipfile write), no
// zip64, no encryption, no multi-disk archives. Every length and offset is checked against the file before it is used.

/// One file or folder the zip lists.
public struct ZipEntry: Sendable, Equatable {
    public var name: String
    /// 0 stored, 8 deflated.
    public var method: Int
    public var crc32: UInt32
    public var compressedSize: Int
    public var size: Int
    /// The entry's attributes as a Unix zip tool wrote them (its type and mode), else nil.
    public var unixMode: UInt32?
    public var encrypted: Bool
    var localHeaderOffset: Int

    public var isFolder: Bool { name.hasSuffix("/") }
    /// A symbolic link, as a Unix zip tool records one (`zip -y`; Finder's "Compress" too).
    public var isSymlink: Bool { unixMode.map { $0 & 0o170000 == 0o120000 } ?? false }
}

public enum ZipArchive {
    public enum Problem: Error, Equatable {
        case notAZip
        case unsupported(String)
        case damaged
    }

    /// The entries of a zip, in the order its central directory lists them. Throws `notAZip` when there is no end
    /// record, `unsupported` for zip64, multi-disk or an unknown method, `damaged` when a record runs off the file.
    public static func entries(_ data: Data) throws -> [ZipEntry] {
        // Only the end of the file and the central directory are copied out, never the whole zip.
        let tailStart = max(0, data.count - 22 - 0xFFFF)
        let tail = [UInt8](data[(data.startIndex + tailStart)...])
        guard let endInTail = endRecord(tail) else { throw Problem.notAZip }
        let e = endInTail
        guard u16(tail, e + 4) == 0, u16(tail, e + 6) == 0 else { throw Problem.unsupported("multi-disk") }
        let count = Int(u16(tail, e + 10))
        guard count != 0xFFFF else { throw Problem.unsupported("zip64") }
        let cdSize = try size(u32(tail, e + 12)), cdOffset = try size(u32(tail, e + 16))
        guard Int64(cdOffset) + Int64(cdSize) <= Int64(tailStart) + Int64(endInTail) else { throw Problem.damaged }
        let cd = [UInt8](data[(data.startIndex + cdOffset)..<(data.startIndex + cdOffset + cdSize)])
        var out: [ZipEntry] = []
        var at = 0
        for _ in 0..<count {
            guard at + 46 <= cd.count, u32(cd, at) == 0x0201_4b50 else { throw Problem.damaged }
            let madeBy = u16(cd, at + 4) >> 8
            let flags = u16(cd, at + 8)
            let method = Int(u16(cd, at + 10))
            let crc = u32(cd, at + 16)
            let csize = try size(u32(cd, at + 20)), length = try size(u32(cd, at + 24))
            let nameLength = Int(u16(cd, at + 28)), extraLength = Int(u16(cd, at + 30))
            let commentLength = Int(u16(cd, at + 32))
            let external = u32(cd, at + 38)
            let local = try size(u32(cd, at + 42))
            let nameStart = at + 46
            guard nameStart + nameLength + extraLength + commentLength <= cd.count else { throw Problem.damaged }
            // A name that is not UTF-8 is kept as something no check accepts.
            let name = String(bytes: cd[nameStart..<(nameStart + nameLength)], encoding: .utf8) ?? "\u{FFFD}"
            out.append(ZipEntry(name: name, method: method, crc32: crc, compressedSize: csize, size: length,
                                unixMode: madeBy == 3 ? external >> 16 : nil, encrypted: flags & 1 != 0,
                                localHeaderOffset: local))
            at = nameStart + nameLength + extraLength + commentLength
        }
        return out
    }

    /// An entry's bytes, decompressed and checked against its size and CRC-32. Never more than `entry.size` bytes are
    /// made, whatever the compressed stream says.
    public static func contents(of entry: ZipEntry, in data: Data) throws -> Data {
        guard !entry.encrypted else { throw Problem.unsupported("encrypted") }
        let start = entry.localHeaderOffset
        guard start >= 0, Int64(start) + 30 <= Int64(data.count) else { throw Problem.damaged }
        let header = [UInt8](data[data.startIndex + start ..< data.startIndex + start + 30])
        guard u32(header, 0) == 0x0403_4b50 else { throw Problem.damaged }
        let body = start + 30 + Int(u16(header, 26)) + Int(u16(header, 28))
        guard Int64(body) + Int64(entry.compressedSize) <= Int64(data.count) else { throw Problem.damaged }
        let packed = [UInt8](data[data.startIndex + body ..< data.startIndex + body + entry.compressedSize])
        let out: [UInt8]
        switch entry.method {
        case 0:
            guard packed.count == entry.size else { throw Problem.damaged }
            out = packed
        case 8:
            out = try Inflate.raw(packed, limit: entry.size)
        default:
            throw Problem.unsupported("method \(entry.method)")
        }
        guard out.count == entry.size, CRC32.of(out) == entry.crc32 else { throw Problem.damaged }
        return Data(out)
    }

    /// A 32-bit size or offset as an Int: the zip64 marker is refused, and on a 32-bit Watch a value past Int.max is
    /// damage rather than a trap (the Watch never imports a zip, but this compiles there).
    static func size(_ v: UInt32) throws -> Int {
        guard v != 0xFFFF_FFFF else { throw Problem.unsupported("zip64") }
        guard let n = Int(exactly: v) else { throw Problem.damaged }
        return n
    }

    /// The end of central directory record: the last signature whose comment runs exactly to the end of the file.
    static func endRecord(_ b: [UInt8]) -> Int? {
        guard b.count >= 22 else { return nil }
        var at = b.count - 22
        let lowest = max(0, b.count - 22 - 0xFFFF)
        while at >= lowest {
            if u32(b, at) == 0x0605_4b50, at + 22 + Int(u16(b, at + 20)) == b.count { return at }
            at -= 1
        }
        return nil
    }

    static func u16(_ b: [UInt8], _ at: Int) -> UInt32 {
        guard at >= 0, at + 2 <= b.count else { return 0 }
        return UInt32(b[at]) | UInt32(b[at + 1]) << 8
    }

    static func u32(_ b: [UInt8], _ at: Int) -> UInt32 {
        guard at >= 0, at + 4 <= b.count else { return 0 }
        return UInt32(b[at]) | UInt32(b[at + 1]) << 8 | UInt32(b[at + 2]) << 16 | UInt32(b[at + 3]) << 24
    }
}

/// CRC-32 (IEEE 802.3, as zip uses).
public enum CRC32 {
    static let table: [UInt32] = (0..<256).map { n -> UInt32 in
        var c = UInt32(n)
        for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }

    public static func of(_ bytes: [UInt8]) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        for b in bytes { c = table[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFF_FFFF
    }
}

/// Raw DEFLATE (RFC 1951) decompression: stored, fixed and dynamic Huffman blocks.
public enum Inflate {
    public enum Problem: Error, Equatable {
        case damaged
        case tooLong
    }

    /// The decompressed bytes, at most `limit` of them (`tooLong` past that: a zip bomb stops here).
    public static func raw(_ input: [UInt8], limit: Int) throws -> [UInt8] {
        var s = State(input: input, limit: limit)
        try s.run()
        return s.out
    }

    struct Huffman {
        var count = [Int](repeating: 0, count: 16)
        var symbol: [Int]

        /// Canonical codes from code lengths. Over-subscribed lengths are damage; an incomplete set is allowed (a
        /// single distance code is legal) and a code outside it fails when read.
        init(lengths: [Int]) throws {
            symbol = [Int](repeating: 0, count: lengths.count)
            for l in lengths { count[l] += 1 }
            var left = 1
            for len in 1..<16 {
                left <<= 1
                left -= count[len]
                if left < 0 { throw Problem.damaged }
            }
            var offs = [Int](repeating: 0, count: 16)
            for len in 1..<15 { offs[len + 1] = offs[len] + count[len] }
            for (sym, l) in lengths.enumerated() where l != 0 {
                symbol[offs[l]] = sym
                offs[l] += 1
            }
        }
    }

    static let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115,
                             131, 163, 195, 227, 258]
    static let lengthExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    static let distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537,
                           2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    static let distExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    static let order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

    static let fixed: (Huffman, Huffman) = {
        var l = [Int](repeating: 8, count: 288)
        for i in 144..<256 { l[i] = 9 }
        for i in 256..<280 { l[i] = 7 }
        // Lengths that are valid by construction.
        return (try! Huffman(lengths: l), try! Huffman(lengths: [Int](repeating: 5, count: 30)))
    }()

    struct State {
        let input: [UInt8]
        let limit: Int
        var pos = 0
        var bitBuffer: UInt64 = 0
        var bitCount = 0
        var out: [UInt8] = []

        init(input: [UInt8], limit: Int) {
            self.input = input
            self.limit = limit
            out.reserveCapacity(min(limit, 64 * 1024 * 1024))
        }

        mutating func bits(_ n: Int) throws -> Int {
            while bitCount < n {
                guard pos < input.count else { throw Problem.damaged }
                bitBuffer |= UInt64(input[pos]) << UInt64(bitCount)
                pos += 1
                bitCount += 8
            }
            let v = Int(bitBuffer & ((1 << UInt64(n)) - 1))
            bitBuffer >>= UInt64(n)
            bitCount -= n
            return v
        }

        mutating func decode(_ h: Huffman) throws -> Int {
            var code = 0, first = 0, index = 0
            for len in 1..<16 {
                code |= try bits(1)
                let count = h.count[len]
                if code - count < first { return h.symbol[index + (code - first)] }
                index += count
                first += count
                first <<= 1
                code <<= 1
            }
            throw Problem.damaged
        }

        mutating func run() throws {
            var last = 0
            repeat {
                last = try bits(1)
                switch try bits(2) {
                case 0: try stored()
                case 1: try codes(Inflate.fixed.0, Inflate.fixed.1)
                case 2:
                    let (lit, dist) = try dynamic()
                    try codes(lit, dist)
                default: throw Problem.damaged
                }
            } while last == 0
        }

        mutating func stored() throws {
            // The rest of the current byte is padding.
            bitBuffer = 0
            bitCount = 0
            guard pos + 4 <= input.count else { throw Problem.damaged }
            let len = Int(input[pos]) | Int(input[pos + 1]) << 8
            let nlen = Int(input[pos + 2]) | Int(input[pos + 3]) << 8
            pos += 4
            guard len == ~nlen & 0xFFFF, pos + len <= input.count else { throw Problem.damaged }
            guard out.count + len <= limit else { throw Problem.tooLong }
            out.append(contentsOf: input[pos..<(pos + len)])
            pos += len
        }

        mutating func codes(_ lit: Huffman, _ dist: Huffman) throws {
            while true {
                let sym = try decode(lit)
                if sym < 256 {
                    guard out.count < limit else { throw Problem.tooLong }
                    out.append(UInt8(sym))
                } else if sym == 256 {
                    return
                } else {
                    let li = sym - 257
                    guard li < 29 else { throw Problem.damaged }
                    let length = Inflate.lengthBase[li] + (try bits(Inflate.lengthExtra[li]))
                    let di = try decode(dist)
                    guard di < 30 else { throw Problem.damaged }
                    let distance = Inflate.distBase[di] + (try bits(Inflate.distExtra[di]))
                    guard distance <= out.count else { throw Problem.damaged }
                    guard out.count + length <= limit else { throw Problem.tooLong }
                    let from = out.count - distance
                    for i in 0..<length { out.append(out[from + i]) }
                }
            }
        }

        mutating func dynamic() throws -> (Huffman, Huffman) {
            let nlen = try bits(5) + 257, ndist = try bits(5) + 1, ncode = try bits(4) + 4
            guard nlen <= 286, ndist <= 30 else { throw Problem.damaged }
            var lengths = [Int](repeating: 0, count: 19)
            for i in 0..<ncode { lengths[Inflate.order[i]] = try bits(3) }
            let lencode = try Huffman(lengths: lengths)
            var all: [Int] = []
            while all.count < nlen + ndist {
                let sym = try decode(lencode)
                switch sym {
                case 0..<16: all.append(sym)
                case 16:
                    guard let prev = all.last else { throw Problem.damaged }
                    all += [Int](repeating: prev, count: 3 + (try bits(2)))
                case 17: all += [Int](repeating: 0, count: 3 + (try bits(3)))
                default: all += [Int](repeating: 0, count: 11 + (try bits(7)))
                }
            }
            guard all.count == nlen + ndist, all[256] != 0 else { throw Problem.damaged }
            return (try Huffman(lengths: Array(all[0..<nlen])), try Huffman(lengths: Array(all[nlen...])))
        }
    }
}
