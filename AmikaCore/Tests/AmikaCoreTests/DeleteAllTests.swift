import Foundation
import Testing
@testable import AmikaCore

@Suite("Delete All on the devices (spec 20.2, D-29, red team RT-13 and RT-14)")
struct DeleteAllTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let appFolders = ["AmikaPhone", "AmikaWatch", "Shared", "AmikaWidgets", "AmikaComplication", "AmikaShare", "AmikaMac"]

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

    @Test func everyDefaultsKeyGoesButTheBridgeAddressAndTheLock() {
        let domain = ["amika.lite.history", "amika.lite.persona", "amika.settings", "amika.bridgeURL", "amika.digest",
                      "amika.lastText", "amika.phoneIdeaOutbox", "amikaTheme", "AmikaScheme", "some.future.key",
                      "amika.faceIDLock"]
        let doomed = DeleteAll.keysToRemove(from: domain)
        #expect(Set(domain).subtracting(doomed) == ["amika.bridgeURL", "amika.faceIDLock"])
        #expect(doomed.contains("some.future.key"))  // a key nobody listed still goes
    }

    @Test func aWipeNeverTurnsOffTheFaceIDLock() throws {
        // Review N3: the key AppLock reads is the one Delete All keeps.
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/AppLock.swift"),
                                encoding: .utf8)
        #expect(source.contains(#"static let defaultsKey = "amika.faceIDLock""#))
        #expect(DeleteAll.keysToRemove(from: ["amika.faceIDLock"]).isEmpty)
    }

    @Test func deleteAllRemovesHerArtOnBothDevices() throws {
        // Re-review v15-alive-r2: the art pack is a store (DeleteAll.Store.artPack) and both wipes delete it.
        func body(_ file: String, of function: String) throws -> Substring {
            let source = try String(contentsOf: Self.repo.appendingPathComponent(file), encoding: .utf8)
            let start = try #require(source.range(of: "func \(function)("))
            let rest = source[start.upperBound...]
            return rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        }
        #expect(try body("AmikaPhone/Models/PhoneModel.swift", of: "wipeThisPhone").contains("ArtPackSync.shared.deleteAll()"))
        #expect(try body("AmikaWatch/ViewModels/WatchViewModel.swift", of: "wipeThisWatch").contains("ArtPackReceiver.deleteAll()"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.artPack))
    }

    @Test func deleteAllRemovesTheWatchsCrisisScreenFile() throws {
        // watch-alone step 1: the file the iPhone sent (DeleteAll.Store.watchCrisisScreen).
        func body(_ file: String, of function: String) throws -> Substring {
            let source = try String(contentsOf: Self.repo.appendingPathComponent(file), encoding: .utf8)
            let start = try #require(source.range(of: "func \(function)("))
            let rest = source[start.upperBound...]
            return rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        }
        let watch = try body("AmikaWatch/ViewModels/WatchViewModel.swift", of: "wipeThisWatch")
        let wiped = try #require(watch.range(of: "WatchCrisisScreen.shared.deleteAll()"))
        let queue = try #require(watch.range(of: "connectivity.wipeOutgoing()"))
        #expect(queue.lowerBound < wiped.lowerBound, "its hello must outlive the queue's wipe, or the file is not sent again")
        #expect(try body("AmikaWatch/Services/WatchCrisisScreen.swift", of: "deleteAll").contains("store.deleteAll()"))
        #expect(try body("AmikaPhone/Models/PhoneModel.swift", of: "wipeThisPhone").contains("WatchScreenSync.shared.deleteAll()"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.watchCrisisScreen))
    }

    @Test func deleteAllRemovesTheCrashReportsOnBothDevices() throws {
        // crash-shield: the reports and breadcrumbs (DeleteAll.Store.crashShield) go with both Delete Alls.
        func body(_ file: String, of function: String) throws -> Substring {
            let source = try String(contentsOf: Self.repo.appendingPathComponent(file), encoding: .utf8)
            let start = try #require(source.range(of: "func \(function)("))
            let rest = source[start.upperBound...]
            return rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        }
        #expect(try body("AmikaPhone/Models/PhoneModel.swift", of: "wipeThisPhone").contains("PhoneCrashShield.shared.deleteAll()"))
        #expect(try body("AmikaWatch/ViewModels/WatchViewModel.swift", of: "wipeThisWatch").contains("AppCrashShield.deleteAll()"))
        #expect(try body("AmikaPhone/Services/PhoneCrashShield.swift", of: "deleteAll").contains("AppCrashShield.deleteAll()"))
        // KSCrash's reports (local-only, inside the shield's folder) go with them.
        let both = try body("Shared/AppCrashShield.swift", of: "deleteAll")
        #expect(both.contains("shared.deleteAll()") && both.contains("NativeCrashCatcher.deleteAll()"))
        #expect(try body("Shared/NativeCrashCatcher.swift", of: "deleteAll").contains("deleteReport(with: id)"))
        // Never KSCrash's deleteAllReports: in 2.6.1 it empties this run's sidecars too, and the next launch then
        // reads "first launch" and sees no memory kill (review of the native catcher).
        let code = try String(contentsOf: Self.repo.appendingPathComponent("Shared/NativeCrashCatcher.swift"), encoding: .utf8)
            .split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
        #expect(!code.contains("deleteAllReports"))
        #expect(code.contains("cleanupOrphanedRunSidecars()"))
        #expect(try String(contentsOf: Self.repo.appendingPathComponent("Shared/NativeCrashCatcher.swift"), encoding: .utf8)
            .contains("config.installPath = folder(in: shieldFolder).path"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.crashShield))
    }

    @Test func deleteAllRemovesHerCheckupReports() throws {
        // review-63 item 3: her checkup's kept reports (DeleteAll.Store.checkups) go with Delete All, a run in progress
        // with them, and the wipe deletes the very store the reports are written to.
        func body(_ file: String, of function: String) throws -> Substring {
            let source = try String(contentsOf: Self.repo.appendingPathComponent(file), encoding: .utf8)
            let start = try #require(source.range(of: "func \(function)("))
            let rest = source[start.upperBound...]
            let whole = rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
            // Code lines only: a call commented out does not count.
            return Substring(whole.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n"))
        }
        #expect(try body("AmikaPhone/Models/PhoneModel.swift", of: "wipeThisPhone").contains("CheckupModel.shared.wipe()"))
        let wipe = try body("AmikaPhone/Views/CheckupViews.swift", of: "wipe")
        #expect(wipe.contains("PhoneCheckupFiles.store.deleteAll()"))
        #expect(wipe.contains("task?.cancel()") && wipe.contains("entries = []"))
        let views = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Views/CheckupViews.swift"), encoding: .utf8)
        #expect(views.contains("PhoneCheckupFiles.store.add("), "the reports are kept in the store the wipe deletes")
        #expect(DeleteAll.knownStoringCalls["AmikaPhone/Services/PhoneCheckup.swift FileManager.default.urls(for:"] == .checkups)
    }

    @Test func deleteAllRemovesHerImported3DModel() throws {
        // live-3d round 3: her own VRM (DeleteAll.Store.her3DModel) goes with Delete All and with Remove.
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(source.range(of: "func wipeThisPhone("))
        let rest = source[start.upperBound...]
        let body = rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        #expect(body.contains("Her3DModel.shared.deleteAll()"))
        let importer = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Live3D/Live3DImport.swift"), encoding: .utf8)
        #expect(importer.contains("Her3DModelFiles.deleteAll()"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.her3DModel))
    }

    @Test func deleteAllRemovesHerMemoryOnThePhone() throws {
        // phone-turn round 3: her MemoryStore on the iPhone (DeleteAll.Store.memory) and the crisis screen's last turn.
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let start = try #require(source.range(of: "func wipeThisPhone("))
        let rest = source[start.upperBound...]
        let body = rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
        #expect(body.contains("PhoneHerMind.shared.wipe()") && body.contains("PhoneCrisisScreen.shared.forget()"))
        let herMind = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)
        #expect(herMind.contains("PhoneMemoryFiles.deleteAll()"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.memory))
    }

    @Test func aBusyOpenAmikaOffersDeleteAnyway() {
        // Review N4: only a busy OpenAmika gets the force button; everything else is retried as it is.
        func response(_ memory: String, deleted: Bool = false, error: String = "") -> DeleteDataResponse {
            DeleteDataResponse(deleted: deleted, counts: [:], openamikaMemory: memory, openamikaBackupId: nil, error: error)
        }
        let busy = DeleteAll.outcome(of: response("busy", error: "openamika_busy"))
        #expect(busy.offerForce && busy.line == "Amika is busy - try again in a few seconds, or delete anyway")
        #expect(!DeleteAll.outcome(of: response("wiped", deleted: true)).offerForce)
        #expect(!DeleteAll.outcome(of: response("unreachable", error: "openamika_unreachable")).offerForce)
        #expect(!DeleteAll.outcome(of: response("refused", error: "openamika_refused")).offerForce)
        #expect(!DeleteAll.bridgeUnreachable.offerForce)
        #expect(DeleteAll.forceWarning.contains("stops") && DeleteAll.forceWarning.contains("wipes her memory"))
    }

    @Test func anIdeaFromBeforeTheWipeIsDroppedAndOneDuringItWaits() {
        // Re-review note 2: a Quick Idea arriving while the iPhone deletes everything.
        let pressed = Date(timeIntervalSince1970: 1000)
        #expect(DeleteAll.arrival(ofIdeaMadeAt: Date(timeIntervalSince1970: 990), wipeStartedAt: pressed, wiping: true) == .drop)
        #expect(DeleteAll.arrival(ofIdeaMadeAt: Date(timeIntervalSince1970: 990), wipeStartedAt: pressed, wiping: false) == .drop)
        #expect(DeleteAll.arrival(ofIdeaMadeAt: Date(timeIntervalSince1970: 1005), wipeStartedAt: pressed, wiping: true) == .hold)
        #expect(DeleteAll.arrival(ofIdeaMadeAt: Date(timeIntervalSince1970: 1005), wipeStartedAt: pressed, wiping: false) == .forward)
        #expect(DeleteAll.arrival(ofIdeaMadeAt: Date(timeIntervalSince1970: 5), wipeStartedAt: nil, wiping: false) == .forward)
    }

    @Test func aClipMadeBeforeAWipeDoneOnTheWatchIsDropped() {
        // Re-review note 4: an hourly clip still in transfer when the Watch wiped.
        #expect(DeleteAll.isFromBeforeWipe(99, wipedAt: 100))
        #expect(!DeleteAll.isFromBeforeWipe(101, wipedAt: 100))
        #expect(!DeleteAll.isFromBeforeWipe(1, wipedAt: nil))
        #expect(DeleteAll.keptKeys.isSuperset(of: [DeleteAll.handledKey, DeleteAll.handledAtKey]))
    }

    @Test func deleteAnywaySendsForce() async throws {
        let body = #"{"deleted": true, "counts": {}, "openamika_memory": "wiped", "openamika_backup_id": "b", "error": ""}"#
        let transport = FakeTransport([HTTPResponse(status: 200, body: Data(body.utf8))])
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "K", transport: transport)
        _ = try await client.deleteAllData(force: true)
        let sent = try #require(transport.sent.first?.body)
        let json = try #require(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect(json["force"] as? Bool == true && json["confirm"] as? String == "DELETE")
    }

    @Test func bridgeAnswersAreNeverCachedOnDisk() {
        // Review N5: the shared URLSession's cache would keep digest snippets in Library/Caches past Delete All.
        #expect(URLSessionTransport.session.configuration.urlCache == nil)
        #expect(URLSessionTransport.session.configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
    }

    @Test func everyDefaultsKeyTheAppsNameIsCoveredByTheWipe() {
        // The literal keys in the sources: none may be kept but the Bridge address, the lock and the Watch's last wipe.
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
        let kept = Set(keys).subtracting(DeleteAll.keysToRemove(from: keys))
        #expect(kept.isSubset(of: DeleteAll.keptKeys) && kept.isSuperset(of: ["amika.bridgeURL", "amika.faceIDLock"]))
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
        #expect(response.userMessage == "Almost done - the Mac is finishing the last step on its own")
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
