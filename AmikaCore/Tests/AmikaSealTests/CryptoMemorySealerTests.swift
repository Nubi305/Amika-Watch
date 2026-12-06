import AmikaCore
import AmikaSeal
import Foundation
import Testing

@Suite("AmikaSeal: the ciphers of Keep her memory")
struct CryptoMemorySealerTests {
    static func hex(_ data: Data) -> String { data.map { String(format: "%02x", $0) }.joined() }
    static func bytes(_ hex: String) -> Data {
        Data(stride(from: 0, to: hex.count, by: 2).map { UInt8(hex[hex.index(hex.startIndex, offsetBy: $0)...].prefix(2), radix: 16)! })
    }

    @Test("PBKDF2-HMAC-SHA256 gives the published answers")
    func pbkdf2() {
        let p = Data("password".utf8), s = Data("salt".utf8)
        #expect(Self.hex(CryptoMemorySealer.pbkdf2(p, salt: s, iterations: 1, length: 32)) == "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b")
        #expect(Self.hex(CryptoMemorySealer.pbkdf2(p, salt: s, iterations: 2, length: 32)) == "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43")
        #expect(Self.hex(CryptoMemorySealer.pbkdf2(p, salt: s, iterations: 4096, length: 32)) == "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a")
        #expect(Self.hex(CryptoMemorySealer.pbkdf2(Data("passwordPASSWORDpassword".utf8), salt: Data("saltSALTsaltSALTsaltSALTsaltSALTsalt".utf8),
                                                   iterations: 4096, length: 40))
                == "348c89dbcbd32b2f32d814b8116e84cf2b17347ebc1800181c4e2a1fb8dd53e1c635518c7dac47e9")
    }

    @Test("the loop (Linux's) and the system's PBKDF2 (CommonCrypto on a Mac) give the same bytes")
    func pbkdf2BothPaths() {
        let p = Data("made-up passphrase é".utf8), s = Data((0..<16).map { UInt8($0) })
        for rounds: UInt32 in [1, 2, 1000] {
            #expect(CryptoMemorySealer.pbkdf2Loop(p, salt: s, iterations: rounds, length: 32)
                    == CryptoMemorySealer.pbkdf2(p, salt: s, iterations: rounds, length: 32))
        }
        #expect(Self.hex(CryptoMemorySealer.pbkdf2Loop(Data("password".utf8), salt: Data("salt".utf8), iterations: 4096, length: 32))
                == "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a")
    }

    @Test("AES-256-GCM gives the published answer (GCM spec, test case 16) and refuses a changed byte")
    func gcm() throws {
        let sealer = CryptoMemorySealer()
        let key = Self.bytes("feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308")
        let nonce = Self.bytes("cafebabefacedbaddecaf888")
        let plain = Self.bytes("d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39")
        let header = Self.bytes("feedfacedeadbeeffeedfacedeadbeefabaddad2")
        let sealed = try sealer.seal(plain, key: key, nonce: nonce, header: header)
        #expect(Self.hex(sealed) == "522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662"
                + "76fc6ece0f4e1768cddf8853bb2d551b")
        #expect(try sealer.open(sealed, key: key, nonce: nonce, header: header) == plain)
        var changed = sealed
        changed[3] ^= 1
        #expect(throws: (any Error).self) { try sealer.open(changed, key: key, nonce: nonce, header: header) }
        #expect(throws: (any Error).self) { try sealer.open(sealed, key: key, nonce: nonce, header: header + Data([0])) }
        #expect(throws: (any Error).self) { try sealer.open(Data(count: 5), key: key, nonce: nonce, header: header) }
    }

    @Test("his keys: the same passphrase and salt make the same keys, another passphrase other ones")
    func keys() {
        let sealer = CryptoMemorySealer()
        let salt = Data(repeating: 3, count: 16)
        let a = sealer.keys(passphrase: Data("made-up passphrase".utf8), salt: salt, iterations: 1000)
        #expect(a == sealer.keys(passphrase: Data("made-up passphrase".utf8), salt: salt, iterations: 1000))
        #expect(a.cipher.count == 32 && a.check.count == 16 && a.cipher.prefix(16) != a.check)
        #expect(a.check != sealer.keys(passphrase: Data("made-up passphrasf".utf8), salt: salt, iterations: 1000).check)
        #expect(sealer.random(16) != sealer.random(16))
    }

    @Test("unlocking at the shipped count (time printed; Linux, not the phone)")
    func speed() throws {
        let sealer = CryptoMemorySealer()
        let memory = Data(repeating: 0x41, count: 2_000_000)
        let start = Date()
        let file = try MemoryExport.seal(memory, passphrase: "made-up passphrase 7", sealer: sealer)
        let sealed = Date().timeIntervalSince(start)
        let again = Date()
        #expect(try MemoryExport.open(file, passphrase: "made-up passphrase 7", sealer: sealer) == memory)
        print(String(format: "MEMORY-EXPORT (%d rounds, 2 MB): seal %.2f s, open %.2f s", MemoryExport.iterations, sealed,
                     Date().timeIntervalSince(again)))
    }
}
