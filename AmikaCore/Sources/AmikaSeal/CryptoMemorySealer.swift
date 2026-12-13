// AmikaSeal: the ciphers for "Keep her memory" (AmikaCore MemoryExport.swift holds the file format). Its own target so
// AmikaCore stays Foundation only (D-07): on iOS, watchOS and macOS it uses the system's CryptoKit; on Linux, where
// there is none, swift-crypto (Apple's, Apache-2.0, the same API) so it is built and tested here. The apps link
// nothing of swift-crypto (THIRD_PARTY_NOTICES.md).
import AmikaCore
import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
#if canImport(CommonCrypto)
import CommonCrypto
#endif

/// PBKDF2-HMAC-SHA256, HKDF-SHA256, AES-256-GCM and the system's secure random bytes.
public struct CryptoMemorySealer: MemorySealer {
    public init() {}

    public func keys(passphrase: Data, salt: Data, iterations: UInt32) -> MemoryKeys {
        let master = SymmetricKey(data: Self.pbkdf2(passphrase, salt: salt, iterations: iterations, length: 32))
        let both = HKDF<SHA256>.deriveKey(inputKeyMaterial: master, salt: Data(), info: Data("amika-memory-v1".utf8),
                                          outputByteCount: 64)
        let bytes = both.withUnsafeBytes { Data($0) }
        let checkKey = SymmetricKey(data: bytes.suffix(32))
        let check = Data(HMAC<SHA256>.authenticationCode(for: Data("amika-memory-check".utf8), using: checkKey)).prefix(16)
        return MemoryKeys(cipher: Data(bytes.prefix(32)), check: Data(check))
    }

    public func seal(_ plain: Data, key: Data, nonce: Data, header: Data) throws -> Data {
        let box = try AES.GCM.seal(plain, using: SymmetricKey(data: key), nonce: AES.GCM.Nonce(data: nonce), authenticating: header)
        return Data(box.ciphertext) + box.tag  // from index 0: the ciphertext can be a slice
    }

    public func open(_ sealed: Data, key: Data, nonce: Data, header: Data) throws -> Data {
        let sealed = Data(sealed)
        guard sealed.count >= 16 else { throw CryptoKitError.authenticationFailure }
        let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: nonce), ciphertext: sealed.prefix(sealed.count - 16),
                                        tag: sealed.suffix(16))
        return try AES.GCM.open(box, using: SymmetricKey(data: key), authenticating: header)
    }

    public func random(_ count: Int) -> Data {
        var rng = SystemRandomNumberGenerator()
        return Data((0..<count).map { _ in UInt8.random(in: .min ... .max, using: &rng) })
    }

    /// PBKDF2-HMAC-SHA256 (RFC 8018). On Apple platforms the OS's own (CommonCrypto's CCKeyDerivationPBKDF), so the
    /// key derivation is the system's, not the app's (export compliance, phone-ship's check of f912e7bf); on Linux,
    /// which has no CommonCrypto, `pbkdf2Loop`. The same published vectors and the committed file vector pass on both.
    public static func pbkdf2(_ password: Data, salt: Data, iterations: UInt32, length: Int) -> Data {
        #if canImport(CommonCrypto)
        var out = [UInt8](repeating: 0, count: length)
        let status = password.withUnsafeBytes { pass in
            salt.withUnsafeBytes { salted in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pass.baseAddress?.assumingMemoryBound(to: CChar.self),
                                     pass.count, salted.baseAddress?.assumingMemoryBound(to: UInt8.self), salted.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations, &out, length)
            }
        }
        precondition(status == Int32(kCCSuccess), "CCKeyDerivationPBKDF failed: \(status)")
        return Data(out)
        #else
        return pbkdf2Loop(password, salt: salt, iterations: iterations, length: length)
        #endif
    }

    /// PBKDF2-HMAC-SHA256 on CryptoKit's HMAC, for Linux (and, in tests on a Mac, checked against CommonCrypto's).
    /// The keyed HMAC is made once and copied for each round (HMAC is a value type: a copy carries its own state).
    public static func pbkdf2Loop(_ password: Data, salt: Data, iterations: UInt32, length: Int) -> Data {
        let keyed = HMAC<SHA256>(key: SymmetricKey(data: password))
        var out = Data()
        var block: UInt32 = 1
        while out.count < length {
            var first = keyed
            first.update(data: salt + withUnsafeBytes(of: block.bigEndian) { Data($0) })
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
}
