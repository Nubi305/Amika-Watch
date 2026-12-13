// "Keep her memory": her whole iPhone memory as one file they keep (Files, AirDrop, a cloud drive), sealed with a
// passphrase they type, so a reinstall (the free install to TestFlight, a new phone, a lapsed 7-day install) does not
// lose what she knows. The file is theirs: nothing here sends it anywhere.
//
// The file (all integers big-endian), 59 bytes of header then the sealed memory:
//   "AMIKAMEM" (8) | format (2) | KDF id (1: PBKDF2-HMAC-SHA256) | iterations (4) | salt (16) | nonce (12) | check (16)
//   AES-256-GCM ciphertext of the memory (a SQLite file, her memory's own schema) | GCM tag (16)
// The header is the GCM additional data: a changed header byte fails the tag. The key: PBKDF2-HMAC-SHA256 of their
// passphrase over the salt (32 bytes), split by HKDF-SHA256 into the cipher key and the check key; `check` is the
// first 16 bytes of HMAC-SHA256(check key, "amika-memory-check"), so a wrong passphrase is told apart from a damaged
// file (it tells an attacker nothing the tag would not: each guess still costs the full PBKDF2).
//
// The Mac can read the same file later with Python's `cryptography` (PBKDF2HMAC, HKDF, AESGCM): what comes out is a
// memory.sqlite3 that amika_brain.memory opens.
//
// The ciphers are not here: AmikaCore stays Foundation only (D-07). They come in as a `MemorySealer`, which the
// AmikaSeal target gives (CryptoKit on Apple, swift-crypto on Linux); this file is the format, its checks and the
// version rule.
import Foundation

/// The two keys their passphrase makes: the cipher's (32 bytes) and the check value (16 bytes).
public struct MemoryKeys: Sendable, Equatable {
    public let cipher: Data
    public let check: Data
    public init(cipher: Data, check: Data) { self.cipher = cipher; self.check = check }
}

/// The primitives the file needs (AmikaSeal's CryptoMemorySealer).
public protocol MemorySealer: Sendable {
    /// PBKDF2-HMAC-SHA256 of the passphrase over the salt (32 bytes), split by HKDF-SHA256 (info "amika-memory-v1")
    /// into the cipher key and the check key; the check is the first 16 bytes of HMAC-SHA256(check key,
    /// "amika-memory-check").
    func keys(passphrase: Data, salt: Data, iterations: UInt32) -> MemoryKeys
    /// AES-256-GCM: the ciphertext, then the 16-byte tag.
    func seal(_ plain: Data, key: Data, nonce: Data, header: Data) throws -> Data
    /// Throws when the tag does not match.
    func open(_ sealed: Data, key: Data, nonce: Data, header: Data) throws -> Data
    /// Bytes from the system's secure generator.
    func random(_ count: Int) -> Data
}

public enum MemoryExport {
    /// The file's format. A file with a larger one is from a newer app and is refused; this app reads every one up to
    /// it (an older memory's tables are brought up to date as they come in, as the Mac import does).
    /// Raise it with the next change to how her facts are keyed (MemoryStore.rekeyMarks' `straight_keys` past '2'):
    /// it is the only thing that stops this app re-keying a newer app's file back to its own rule (round 20, docs/KNOWN_ISSUES.md).
    public static let format: UInt16 = 1
    /// OWASP's figure for PBKDF2-HMAC-SHA256 (2023). A file says its own count; a reader takes 1...2,000,000 (review
    /// round 15: a 10,000,000-round file was a 62 s wait in a debug build), room for the count to grow 3 times.
    public static let iterations: UInt32 = 600_000
    public static let minimumPassphrase = 8
    static let magic = Data("AMIKAMEM".utf8)
    static let headerSize = 8 + 2 + 1 + 4 + 16 + 12 + 16
    static let tagSize = 16
    static let maxIterations: UInt32 = 2_000_000
    /// The largest file read: far over any memory she keeps (5,000 turns and 2,000 facts are a few MB), so a wrong
    /// file picked by mistake is refused before it is read whole.
    public static let largestFile = 256 * 1024 * 1024

    /// Why a file was not opened. `description` is what the screen says to them.
    public enum Failure: Error, Equatable, Sendable, CustomStringConvertible {
        case shortPassphrase
        case notAMemoryFile
        case newerApp
        case wrongPassphrase
        case damaged
        case notEmpty(facts: Int, turns: Int)
        case tooLarge

        public var description: String {
            switch self {
            case .shortPassphrase: return "Use a passphrase of at least \(MemoryExport.minimumPassphrase) characters."
            case .notAMemoryFile: return "That file isn't an Amika memory file. Nothing was imported."
            case .newerApp: return "This file is from a newer Amika. Update the app, then import it."
            case .wrongPassphrase: return "That passphrase doesn't open this file. Nothing was changed."
            case .damaged: return "This file is damaged or incomplete. Nothing was imported."
            case .tooLarge: return "That file is far larger than any Amika memory file. Nothing was read."
            case let .notEmpty(facts, turns):
                return "She already knows \(facts) things about you and holds \(KeepMemoryWords.exchanges(turns)) here. "
                    + "Replacing them needs your OK."
            }
        }
    }

    /// Seals `memory` (a SQLite file's bytes) with `passphrase`. `salt` and `nonce` are fresh random bytes unless a
    /// test gives them.
    public static func seal(_ memory: Data, passphrase: String, sealer: MemorySealer, iterations: UInt32 = MemoryExport.iterations,
                            salt: Data? = nil, nonce: Data? = nil) throws -> Data {
        guard passphrase.count >= minimumPassphrase else { throw Failure.shortPassphrase }
        let salt = salt ?? sealer.random(16)
        let nonceBytes = nonce ?? sealer.random(12)
        precondition(salt.count == 16 && nonceBytes.count == 12)
        let keys = sealer.keys(passphrase: words(passphrase), salt: salt, iterations: iterations)
        var header = magic
        header.append(contentsOf: bigEndian(format))
        header.append(1)
        header.append(contentsOf: bigEndian(iterations))
        header.append(salt)
        header.append(nonceBytes)
        header.append(keys.check)
        return header + (try sealer.seal(memory, key: keys.cipher, nonce: nonceBytes, header: header))
    }

    /// The memory (a SQLite file's bytes) a sealed file holds. Checks in this order: is it one of these files, is it
    /// from a newer app, does the passphrase open it, is every byte as it was written.
    public static func open(_ file: Data, passphrase: String, sealer: MemorySealer) throws -> Data {
        guard file.count <= largestFile else { throw Failure.tooLarge }
        let file = Data(file)  // indices from 0
        guard file.count >= magic.count, file.prefix(magic.count) == magic else { throw Failure.notAMemoryFile }
        guard file.count >= headerSize + tagSize else { throw Failure.damaged }
        var at = magic.count
        func take(_ n: Int) -> Data { defer { at += n }; return file.subdata(in: at..<(at + n)) }
        let fileFormat = take(2).reduce(0) { UInt16($0) << 8 | UInt16($1) }
        guard fileFormat <= format else { throw Failure.newerApp }
        guard fileFormat >= 1, take(1) == Data([1]) else { throw Failure.damaged }
        let rounds = take(4).reduce(0) { UInt32($0) << 8 | UInt32($1) }
        guard (1...maxIterations).contains(rounds) else { throw Failure.damaged }
        let salt = take(16), nonce = take(12), check = take(16)
        let keys = sealer.keys(passphrase: words(passphrase), salt: salt, iterations: rounds)
        guard keys.check == check else { throw Failure.wrongPassphrase }
        do {
            return try sealer.open(file.subdata(in: headerSize..<file.count), key: keys.cipher, nonce: nonce,
                                   header: file.prefix(headerSize))
        } catch {
            throw Failure.damaged
        }
    }

    /// Before a picked file is read whole (review round 15-5): its size and its first bytes. Nil when the rest is worth
    /// reading.
    public static func precheck(size: Int, head: Data) -> Failure? {
        if size > largestFile { return .tooLarge }
        if size < headerSize + tagSize || !Data(head).starts(with: magic) { return .notAMemoryFile }
        return nil
    }

    /// Their passphrase as bytes: UTF-8 of its composed form, so an accent typed either way is the same passphrase.
    static func words(_ passphrase: String) -> Data { Data(passphrase.precomposedStringWithCanonicalMapping.utf8) }

    static func bigEndian<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }
}
