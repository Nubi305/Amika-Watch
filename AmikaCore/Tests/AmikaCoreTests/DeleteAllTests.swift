import Foundation
import Testing
@testable import AmikaCore

@Suite("Delete All on the devices (spec 20.2, D-29, red team RT-13 and RT-14)")
struct DeleteAllTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let appFolders = ["AmikaPhone", "AmikaWatch", "Shared", "AmikaWidgets", "AmikaComplication"]

    static func appSources() -> [(path: String, text: String)] {
        var out: [(String, String)] = []
        for folder in appFolders {
            let root = repo.appendingPathComponent(folder)
            guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walker where url.pathExtension == "swift" {
                guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
                out.append((String(url.path.dropFirst(repo.path.count + 1)), text))
            }
        }
        return out.sorted { $0.0 < $1.0 }
    }

    @Test func everyStoringCallInTheAppsIsAListedStore() throws {
        let sources = Self.appSources()
        try #require(sources.count > 20, "the app sources were not found next to AmikaCore")
        var found: Set<String> = []
        for (path, text) in sources {
            for line in text.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                for pattern in DeleteAll.storingCallPatterns where line.contains(pattern) {
                    found.insert("\(path) \(pattern)")
                }
            }
        }
        let known = Set(DeleteAll.knownStoringCalls.keys)
        // A new store: list it in DeleteAll.knownStoringCalls and wipe it in the app's Delete All.
        #expect(found.subtracting(known).sorted() == [])
        // A store that went away: take it off the list.
        #expect(known.subtracting(found).sorted() == [])
    }

    @Test func everyDefaultsKeyGoesButTheBridgeAddress() {
        let domain = ["amika.lite.history", "amika.lite.persona", "amika.settings", "amika.bridgeURL", "amika.digest",
                      "amika.lastText", "amika.phoneIdeaOutbox", "amikaTheme", "AmikaScheme", "some.future.key"]
        let doomed = DeleteAll.keysToRemove(from: domain)
        #expect(doomed.count == domain.count - 1 && !doomed.contains("amika.bridgeURL"))
        #expect(doomed.contains("some.future.key"))  // a key nobody listed still goes
    }

    @Test func everyDefaultsKeyTheAppsNameIsCoveredByTheWipe() {
        // The literal keys in the sources: none may be kept but the Bridge address.
        var keys: Set<String> = []
        let literal = try! NSRegularExpression(pattern: #"(?:AppStorage\(\s*"([^"]+)"|"(amika\.[A-Za-z.]+)")"#)
        for (_, text) in Self.appSources() {
            let range = NSRange(text.startIndex..., in: text)
            for match in literal.matches(in: text, range: range) {
                for group in 1...2 {
                    if let r = Range(match.range(at: group), in: text) { keys.insert(String(text[r])) }
                }
            }
        }
        #expect(keys.contains("amika.lite.history") && keys.contains("amika.lastText"))
        #expect(Set(keys).subtracting(DeleteAll.keysToRemove(from: keys)) == ["amika.bridgeURL"])
    }

    @Test func theConfirmationIsD29WordForWord() {
        #expect(DeleteAll.confirmation == "This deletes everything Amika keeps, including backups. It cannot be undone.")
        #expect(DeleteAll.confirmWord == "DELETE")
    }

    @Test func theWatchMessageRoundTrips() throws {
        let message = WCMessage.deleteAll(id: "d1", timestamp: 5)
        let wire = message.dictionary()
        #expect(wire["type"] as? String == "delete_all")
        #expect(WCMessage(dictionary: wire) == message)
    }

    @Test func aFinishingBridgeIsNeverShownAsDeleted() async throws {
        // RT-09: 202 while a backup program holds bridge.db; the body is what the Bridge's test_redteam_lifecycle asserts.
        let body = #"{"deleted": false, "counts": {"feedback": 1, "backups": 0}, "openamika_memory": "skipped_mock", "openamika_backup_id": null, "error": "finishing"}"#
        let transport = FakeTransport([HTTPResponse(status: 202, body: Data(body.utf8))])
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "K", transport: transport)
        let response = try await client.deleteAllData()
        #expect(!response.deleted && response.error == "finishing")
        #expect(response.userMessage == "Almost done - the PC is finishing the last step on its own")
        #expect(response.userMessage != "All Amika data deleted")
    }

    @Test func theBridgeKeyStaysOnThisIPhone() throws {
        // RT-12. The Keychain itself is not reachable from Linux tests: this reads the source (behaviour on a device:
        // not measured). Saved ThisDeviceOnly, and an older AfterFirstUnlock item is changed in place, never deleted.
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/PhoneServices.swift"),
                                encoding: .utf8)
        #expect(source.contains("static var accessible: CFString { kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly }"))
        #expect(source.contains("add[kSecAttrAccessible as String] = accessible"))
        #expect(source.contains("SecItemUpdate(base as CFDictionary, [kSecAttrAccessible as String: accessible]"))
        let plain = try NSRegularExpression(pattern: #"kSecAttrAccessible(AfterFirstUnlock|WhenUnlocked|Always)\b(?!ThisDeviceOnly)"#)
        #expect(plain.numberOfMatches(in: source, range: NSRange(source.startIndex..., in: source)) == 0)
    }

    @Test func ideasDisplayWithoutBidiControls() {
        let record = IdeaRecord(id: "a", text: "pay \u{202E}0001\u{202C} to \u{2066}Bob\u{2069}\u{200F}", source: "watch",
                                createdAt: "", receivedAt: "")
        #expect(record.displayText == "pay 0001 to Bob")
        let family = "👨\u{200D}👩\u{200D}👧 می\u{200C}خواهم"  // joiners hold emoji and Persian words together
        #expect(DisplayText.withoutBidiControls(family) == family)
    }
}
