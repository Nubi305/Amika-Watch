import Foundation
import Testing
@testable import AmikaCore

/// The app review's privacy finding A: no request carrying his words leaves the iPhone unless a Mac was paired (an
/// address he saved and a key), and the example address is never one a request goes to.
@Suite("No Bridge request unless a Mac was paired")
struct BridgePairingTests {
    final class Recorder: HTTPTransport, @unchecked Sendable {
        private let lock = NSLock()
        private var _sent: [String] = []
        var sent: [String] { lock.lock(); defer { lock.unlock() }; return _sent }
        func send(_ request: HTTPRequest) async throws -> HTTPResponse {
            lock.withLock { _sent.append("\(request.method) \(request.url.absoluteString)") }
            return HTTPResponse(status: 200, headers: [:], body: Data(#"{"crisis": false}"#.utf8))
        }
    }

    @Test("Nothing saved, no key, or an address that is not one: not paired")
    func notPaired() {
        #expect(BridgePairing.address(saved: nil, apiKey: "") == nil)
        #expect(BridgePairing.address(saved: nil, apiKey: "made-up-key") == nil, "the hint address is not a default")
        #expect(BridgePairing.address(saved: "", apiKey: "made-up-key") == nil)
        #expect(BridgePairing.address(saved: "  ", apiKey: "made-up-key") == nil)
        #expect(BridgePairing.address(saved: "http://192.168.4.20:8000", apiKey: "") == nil, "no key from pairing")
        #expect(BridgePairing.address(saved: "not a url", apiKey: "made-up-key") == nil)
        #expect(BridgePairing.address(saved: "ftp://192.168.4.20", apiKey: "made-up-key") == nil)
        #expect(BridgePairing.address(saved: " http://192.168.4.20:8000 ", apiKey: "made-up-key")?.absoluteString == "http://192.168.4.20:8000")
        #expect(BridgePairing.isPaired(saved: "https://mac.local:8000", apiKey: "made-up-key"))
    }

    @Test("An unpaired iPhone sends nothing: his words never reach a transport")
    func unpairedSendsNothing() async {
        let wire = Recorder()
        for (saved, key) in [(nil, ""), (nil, "made-up-key"), ("http://192.168.4.20:8000", ""), ("", "made-up-key")] as [(String?, String)] {
            #expect(throws: BridgeError.unreachable(BridgePairing.notPaired)) {
                _ = try BridgePairing.client(saved: saved, apiKey: key, transport: wire)
            }
            let bridge = try? BridgePairing.client(saved: saved, apiKey: key, transport: wire)
            _ = try? await bridge?.brainScreen("I feel low tonight")  // made up
        }
        #expect(wire.sent.isEmpty)
    }

    @Test("Paired: requests go to the saved address only")
    func pairedGoesToTheSavedAddress() async throws {
        let wire = Recorder()
        let bridge = try BridgePairing.client(saved: "http://192.168.4.20:8000", apiKey: "made-up-key", transport: wire)
        _ = try? await bridge.brainScreen("hello")
        #expect(wire.sent.allSatisfy { $0.hasPrefix("POST http://192.168.4.20:8000/") } && !wire.sent.isEmpty)
        #expect(!wire.sent.contains { $0.contains(BridgePairing.hint) })
    }

    /// The app's wiring, read from its source (phone-wiring's way: no simulator on Linux): the client asks
    /// BridgePairing before any network transport, the field starts empty, and a turn's Bridge comes from client().
    @Test("The app asks BridgePairing before any network request, and the field holds no address by default")
    func theAppIsGuarded() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains(#"var bridgeURL = UserDefaults.standard.string(forKey: "amika.bridgeURL") ?? """#))
        #expect(!model.contains(#"?? "http://192.168.1.10:8000""#))
        let client = try #require(model.range(of: "func client() throws -> BridgeClient {")).upperBound
        let body = String(model[client...].prefix(1_400))
        let guardAt = try #require(body.range(of: "guard let url = BridgePairing.address(saved: saved, apiKey: apiKey) else { throw BridgeError.unreachable(BridgePairing.notPaired) }"))
        let network = try #require(body.range(of: "transport: URLSessionTransport()"))
        #expect(guardAt.lowerBound < network.lowerBound)
        #expect(body.components(separatedBy: "URLSessionTransport()").count == 2, "one network transport, after the guard")
        // Nowhere else in the app makes a network Bridge client.
        let app = root.appendingPathComponent("AmikaPhone")
        let files = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            if file.lastPathComponent == "PhoneModel.swift" { continue }
            #expect(!text.contains("BridgeClient(baseURL:"), "\(file.lastPathComponent) makes its own Bridge client")
        }
    }
}

@Suite("One meaning of paired, and the Chat half of the wipe fence")
struct PairedOnceTests {
    @Test("Delete All's paired is BridgePairing's: the same answer for every made-up saved address and key")
    func deleteAllAgrees() {
        let saved: [String?] = [nil, "", "  ", "http://192.168.1.10:8000", "https://mac.example.test", "192.168.1.10:8000", "ftp://x.test"]
        for url in saved {
            for key in ["", " ", "made-up-key"] {
                #expect(DeleteAll.macPaired(savedBridgeURL: url, apiKey: key) == BridgePairing.isPaired(saved: url, apiKey: key),
                        "\(String(describing: url)) \(key)")
            }
        }
        #expect(DeleteAll.macPaired(savedBridgeURL: nil, apiKey: "", uiTestBridge: true))
    }

    @Test("A turn Delete All came during adds nothing to Chat (phone-hands' WipeFence)")
    func chatFence() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let body = String(model[try #require(model.range(of: "func answerOnIPhone(")).lowerBound...])
        let fence = try #require(body.range(of: "guard brain.current(id), !gone(id) else { return true }")).lowerBound
        let chat = try #require(body.range(of: "chat.append(ChatLine(fromAmika: false, text: heard")).lowerBound
        #expect(fence < chat)
    }
}
