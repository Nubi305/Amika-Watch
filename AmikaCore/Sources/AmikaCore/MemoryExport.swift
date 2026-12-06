// "Keep her memory": her whole iPhone memory as one file he keeps (Files, AirDrop, a cloud drive), sealed with a
// passphrase he types, so a reinstall (the free install to TestFlight, a new phone, a lapsed 7-day install) does not
// lose what she knows. The file is his: nothing here sends it anywhere.
//
// The file (all integers big-endian), 59 bytes of header then the sealed memory:
//   "AMIKAMEM" (8) | format (2) | KDF id (1: PBKDF2-HMAC-SHA256) | iterations (4) | salt (16) | nonce (12) | check (16)
//   AES-256-GCM ciphertext of the memory (a SQLite file, her memory's own schema) | GCM tag (16)
// The header is the GCM additional data: a changed header byte fails the tag. The key: PBKDF2-HMAC-SHA256 of his
// passphrase over the salt (32 bytes), split by HKDF-SHA256 into the cipher key and the check key; `check` is the
// first 16 bytes of HMAC-SHA256(check key, "amika-memory-check"), so a wrong passphrase is told apart from a damaged
// file (it tells an attacker nothing the tag would not: each guess still costs the full PBKDF2).
//
// The Mac can read the same file later with Python's `cryptography` (PBKDF2HMAC, HKDF, AESGCM): what comes out is a
// memory.sqlite3 that amika_brain.memory opens.
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif

public enum MemoryExport {
    /// The file's format. A file with a larger one is from a newer app and is refused; this app reads every one up to
    /// it (an older memory's tables are brought up to date as they come in, as the Mac import does).
    public static let format: UInt16 = 1
    /// OWASP's figure for PBKDF2-HMAC-SHA256 (2023). A file says its own count; a reader takes 1...10,000,000.
    public static let iterations: UInt32 = 600_000
    public static let minimumPassphrase = 8
    static let magic = Data("AMIKAMEM".utf8)
    static let headerSize = 8 + 2 + 1 + 4 + 16 + 12 + 16
    static let tagSize = 16
    static let maxIterations: UInt32 = 10_000_000

    /// Why a file was not opened. `description` is what the screen says to him.
    public enum Failure: Error, Equatable, CustomStringConvertible {
        case shortPassphrase
        case notAMemoryFile
        case newerApp
        case wrongPassphrase
        case damaged
        case notEmpty(facts: Int, turns: Int)

        public var description: String {
            switch self {
            case .shortPassphrase: return "Use a passphrase of at least \(MemoryExport.minimumPassphrase) characters."
            case .notAMemoryFile: return "That file isn't an Amika memory file. Nothing was imported."
            case .newerApp: return "This file is from a newer Amika. Update the app, then import it."
            case .wrongPassphrase: return "That passphrase doesn't open this file. Nothing was changed."
            case .damaged: return "This file is damaged or incomplete. Nothing was imported."
            case let .notEmpty(facts, turns):
                return "She already knows \(facts) things and holds \(turns) conversations here. Replacing them needs your OK."
            }
        }
    }

    /// Seals `memory` (a SQLite file's bytes) with `passphrase`. `salt` and `nonce` are fresh random bytes unless a
    /// test gives them.
    public static func seal(_ memory: Data, passphrase: String, iterations: UInt32 = MemoryExport.iterations,
                            salt: Data? = nil, nonce: Data? = nil) throws -> Data {
        guard passphrase.count >= minimumPassphrase else { throw Failure.shortPassphrase }
        let salt = salt ?? random(16)
        let nonceBytes = nonce ?? random(12)
        precondition(salt.count == 16 && nonceBytes.count == 12)
        let keys = derive(passphrase, salt: salt, iterations: iterations)
        var header = magic
        header.append(contentsOf: bigEndian(format))
        header.append(1)
        header.append(contentsOf: bigEndian(iterations))
        header.append(salt)
        header.append(nonceBytes)
        header.append(keys.check)
        let box = try AES.GCM.seal(memory, using: keys.cipher, nonce: AES.GCM.Nonce(data: nonceBytes), authenticating: header)
        return header + box.ciphertext + box.tag
    }

    /// The memory (a SQLite file's bytes) a sealed file holds. Checks in this order: is it one of these files, is it
    /// from a newer app, does the passphrase open it, is every byte as it was written.
    public static func open(_ file: Data, passphrase: String) throws -> Data {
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
        let keys = derive(passphrase, salt: salt, iterations: rounds)
        guard keys.check == check else { throw Failure.wrongPassphrase }
        let body = file.subdata(in: headerSize..<(file.count - tagSize))
        let tag = file.subdata(in: (file.count - tagSize)..<file.count)
        do {
            let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: nonce), ciphertext: body, tag: tag)
            return try AES.GCM.open(box, using: keys.cipher, authenticating: file.prefix(headerSize))
        } catch {
            throw Failure.damaged
        }
    }

    // ------------------------------------------------------------------------------------------------ keys

    static func derive(_ passphrase: String, salt: Data, iterations: UInt32) -> (cipher: SymmetricKey, check: Data) {
        let master = SymmetricKey(data: pbkdf2(Data(passphrase.precomposedStringWithCanonicalMapping.utf8), salt: salt,
                                               iterations: iterations, length: 32))
        let both = HKDF<SHA256>.deriveKey(inputKeyMaterial: master, salt: Data(), info: Data("amika-memory-v1".utf8),
                                          outputByteCount: 64)
        let bytes = both.withUnsafeBytes { Data($0) }
        let checkKey = SymmetricKey(data: bytes.suffix(32))
        let check = Data(HMAC<SHA256>.authenticationCode(for: Data("amika-memory-check".utf8), using: checkKey)).prefix(16)
        return (SymmetricKey(data: bytes.prefix(32)), Data(check))
    }

    /// PBKDF2-HMAC-SHA256 (RFC 8018), on CryptoKit's HMAC: the same code on the iPhone and on Linux.
    static func pbkdf2(_ password: Data, salt: Data, iterations: UInt32, length: Int) -> Data {
        let keyed = HMAC<SHA256>(key: SymmetricKey(data: password))  // the keyed state, copied for each round
        var out = Data()
        var block: UInt32 = 1
        while out.count < length {
            var first = keyed
            first.update(data: salt + bigEndian(block))
            var u = Data(first.finalize())
            var t = [UInt8](u)
            if iterations > 1 {
                for _ in 2...iterations {
                    var next = keyed
                    next.update(data: u)
                    u = Data(next.finalize())
                    for (i, byte) in u.enumerated() { t[i] ^= byte }
                }
            }
            out.append(contentsOf: t)
            block += 1
        }
        return out.prefix(length)
    }

    static func random(_ count: Int) -> Data {
        var rng = SystemRandomNumberGenerator()
        return Data((0..<count).map { _ in UInt8.random(in: .min ... .max, using: &rng) })
    }

    static func bigEndian<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.bigEndian) { Data($0) } }
}
