import Foundation
import Testing
@testable import AmikaCore

// Review fable-app items 12 and 13 (docs/reviews/fable-app.md): his waiting words in files out of backups, moved once
// from UserDefaults; Delete All fences a turn in flight; the outbox does not grow for ever with no Mac; an alarm's
// label stays off the lock screen. Every text here is made up.

private final class FakeFolders: ProtectedFolders, @unchecked Sendable {
    var made: [(URL, DataProtection)] = []
    func make(_ folder: URL, protection: DataProtection) throws {
        made.append((folder, protection))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    func reprotect(_ folder: URL, protection: DataProtection) throws {}
    func opening(_ file: URL) throws {}
}

private func tempFolder() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("private-\(UUID().uuidString)", isDirectory: true)
}

@Suite struct PrivateFileTests {
    @Test func aWriteMakesTheFolderWithItsClassAndReadsBack() throws {
        let folders = FakeFolders()
        let file = PrivateFile(folder: tempFolder(), name: PrivateFiles.outbox)
        defer { try? FileManager.default.removeItem(at: file.folder) }
        file.write(Data("made-up turn".utf8), files: folders)
        #expect(file.read() == Data("made-up turn".utf8))
        #expect(folders.made.count == 1)
        #expect(folders.made.first?.0 == file.folder)
        #expect(folders.made.first?.1 == .completeUntilFirstUserAuthentication)
        #expect(PrivateFile.protection == HerMemoryFiles.protection)  // the same class as her memory
    }

    @Test func writingNothingRemovesTheFile() {
        let file = PrivateFile(folder: tempFolder(), name: PrivateFiles.chat)
        defer { try? FileManager.default.removeItem(at: file.folder) }
        file.write(Data("x".utf8), files: FakeFolders())
        file.write(nil, files: FakeFolders())
        #expect(file.read() == nil)
    }

    @Test func aFolderThatCannotBeMadeKeepsNothing() {
        struct Refusing: ProtectedFolders {
            func make(_ folder: URL, protection: DataProtection) throws { throw CocoaError(.fileWriteNoPermission) }
            func reprotect(_ folder: URL, protection: DataProtection) throws {}
            func opening(_ file: URL) throws {}
        }
        let file = PrivateFile(folder: tempFolder(), name: PrivateFiles.hands)
        file.write(Data("x".utf8), files: Refusing())
        #expect(file.read() == nil)
    }

    @Test func whatUserDefaultsHeldMovesOnceAndTheKeyGoes() throws {
        let suite = "amika.test.private.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let file = PrivateFile(folder: tempFolder(), name: PrivateFiles.outbox)
        defer { try? FileManager.default.removeItem(at: file.folder) }
        defaults.set(Data("older build".utf8), forKey: PhoneTurnOutbox.storageKey)

        #expect(file.migrate(from: defaults, key: PhoneTurnOutbox.storageKey, files: FakeFolders()) == Data("older build".utf8))
        #expect(defaults.data(forKey: PhoneTurnOutbox.storageKey) == nil)
        // A second launch: nothing in UserDefaults, the file stays.
        #expect(file.migrate(from: defaults, key: PhoneTurnOutbox.storageKey, files: FakeFolders()) == Data("older build".utf8))
    }

    @Test func aFileAlreadyThereIsNotReplacedByAnOldKey() throws {
        let suite = "amika.test.private.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let file = PrivateFile(folder: tempFolder(), name: PrivateFiles.chat)
        defer { try? FileManager.default.removeItem(at: file.folder) }
        file.write(Data("newer".utf8), files: FakeFolders())
        defaults.set(Data("stale".utf8), forKey: ChatCache.key)
        #expect(file.migrate(from: defaults, key: ChatCache.key, files: FakeFolders()) == Data("newer".utf8))
        #expect(defaults.data(forKey: ChatCache.key) == nil)
    }

    @Test func everyFileHasItsOwnNameAndDeleteAllListsTheFolder() {
        #expect(Set(PrivateFiles.all).count == PrivateFiles.all.count)
        #expect(DeleteAll.knownStoringCalls.values.contains(.privateFiles))
        #expect(!DeleteAll.keptKeys.contains(ChatCache.key))
    }
}

@Suite struct WipeFenceTests {
    @Test func aTurnThatBeganBeforeDeleteAllIsNotCurrent() {
        var fence = WipeFence()
        fence.start("turn-1")
        #expect(fence.current("turn-1"))
        fence.wipe()
        #expect(!fence.current("turn-1"))
        fence.start("turn-2")
        #expect(fence.current("turn-2"))
    }

    @Test func aTurnNeverStartedHereIsCurrent() {
        var fence = WipeFence()
        fence.wipe()
        #expect(fence.current("never-started"))
    }

    @Test func itRemembersOnlyTheLastTurns() {
        var fence = WipeFence()
        for n in 0...WipeFence.remembered { fence.start("t\(n)") }
        fence.wipe()
        #expect(fence.current("t0"))  // forgotten: counts as current
        #expect(!fence.current("t\(WipeFence.remembered)"))
    }
}

@Suite struct OutboxAgeTests {
    let now = Date(timeIntervalSince1970: 1_796_000_000)

    func turn(_ id: String, daysAgo: Double) -> PhoneTurn {
        PhoneTurn(turnId: id, sessionId: "s", user: "made-up question", amika: "made-up answer",
                  at: ISO8601.string(now.addingTimeInterval(-daysAgo * 86_400), timeZone: TimeZone(identifier: "UTC")!))
    }

    @Test func aTurnOlderThanAWeekIsNotQueued() {
        var outbox = PhoneTurnOutbox()
        outbox.append(turn("old", daysAgo: 8), now: now)
        outbox.append(turn("new", daysAgo: 1), now: now)
        #expect(outbox.pending.map(\.turnId) == ["new"])
    }

    @Test func pruneDropsWhatGrewOldWhileWaiting() {
        var outbox = PhoneTurnOutbox()
        outbox.append(turn("a", daysAgo: 6), now: now)
        outbox.append(turn("b", daysAgo: 0), now: now)
        outbox.prune(now: now.addingTimeInterval(2 * 86_400))
        #expect(outbox.pending.map(\.turnId) == ["b"])
        #expect(outbox.dropped == 1)
    }

    @Test func aTimeThatCannotBeReadIsKeptAndTheCapStillHolds() {
        var outbox = PhoneTurnOutbox()
        for n in 0..<(PhoneTurnOutbox.capacity + 5) {
            outbox.append(PhoneTurn(turnId: "t\(n)", sessionId: "s", user: "hi", amika: "hello", at: "not a time"), now: now)
        }
        #expect(outbox.pending.count == PhoneTurnOutbox.capacity)
        outbox.prune(now: now)
        #expect(outbox.pending.count == PhoneTurnOutbox.capacity)
    }

    @Test func restoreKeepsTheAgeLimit() {
        var outbox = PhoneTurnOutbox()
        outbox.restore([turn("old", daysAgo: 10), turn("fresh", daysAgo: 2)], now: now)
        #expect(outbox.pending.map(\.turnId) == ["fresh"])
    }
}

@Suite struct HandsLockScreenTests {
    @Test func anAlarmsLabelIsNotOnTheLockScreen() {
        let alarm = HandsBooking(id: "a", kind: .alarm, fireAt: 0, text: "call the made-up clinic")
        #expect(alarm.lockScreenText == "Alarm")
    }

    @Test func aTimerShowsHerOwnLineOnly() {
        let timer = HandsBooking(id: "t", kind: .timer, fireAt: 0, text: "Your 10 minutes timer is done.")
        #expect(timer.lockScreenText == "Your 10 minutes timer is done.")
        let other = HandsBooking(id: "u", kind: .timer, fireAt: 0, text: "something he said")
        #expect(other.lockScreenText == "Timer")
    }

    @Test func aTimerBookedByHerHandsShowsNoneOfHisWords() {
        let clock = HandsClock(now: Date(timeIntervalSince1970: 1_796_000_000), timeZone: TimeZone(identifier: "America/New_York")!)
        let reply = HandsTimer.timer("set a timer for 10 minutes for the made-up pasta", clock: clock, id: "x")
        guard case .book(let booking)? = reply.actions.first else { Issue.record("no booking"); return }
        #expect(!booking.lockScreenText.contains("pasta"))
        // A name he gave it, before or after the duration, stays off the lock screen too (round 18).
        for said in ["set a made-up pasta timer for 9 minutes", "fifteen minute made-up egg timer", "timer for 10 minutes for the made-up rice"] {
            guard case .book(let b)? = HandsTimer.timer(said, clock: clock, id: "y").actions.first else { Issue.record("\(said)"); continue }
            #expect(b.lockScreenText == "Timer", "\(said): \(b.lockScreenText)")
        }
        #expect(HandsBooking(id: "o", kind: .timer, fireAt: 0, text: "Your pasta timer is done.").lockScreenText == "Timer")
    }
}

// Review fable-app item 14: Delete All wipes this iPhone first, then asks the Mac, and only a paired one.
@MainActor
@Suite struct DeleteAllOrderTests {
    final class Steps { var done: [String] = [] }
    struct Unreachable: Error {}

    func response(deleted: Bool, memory: String = "wiped") -> DeleteDataResponse {
        DeleteDataResponse(deleted: deleted, counts: [:], openamikaMemory: memory, openamikaBackupId: nil, error: deleted ? "" : "openamika_busy")
    }

    @Test func withNoMacTheIPhoneIsWipedAndNothingIsAsked() async {
        let steps = Steps()
        let outcome = await DeleteAll.run(macPaired: false, wipeHere: { steps.done.append("wipe here") },
                                          askMac: { steps.done.append("ask mac"); return response(deleted: true) })
        #expect(steps.done == ["wipe here"])
        #expect(outcome == DeleteAll.noMac)
        #expect(!outcome.line.contains("Mac is on"))  // never "delete again when the Mac is on" to someone with no Mac
    }

    @Test func theIPhoneIsWipedBeforeTheMacIsAsked() async {
        let steps = Steps()
        let outcome = await DeleteAll.run(macPaired: true, wipeHere: { steps.done.append("wipe here") },
                                          askMac: { steps.done.append("ask mac"); return response(deleted: true) })
        #expect(steps.done == ["wipe here", "ask mac"])
        #expect(outcome.line == "All Amika data deleted")
        #expect(!outcome.offerForce)
    }

    @Test func aMacThatDoesNotAnswerIsSaidPlainly() async {
        let steps = Steps()
        let outcome = await DeleteAll.run(macPaired: true, wipeHere: { steps.done.append("wipe here") },
                                          askMac: { steps.done.append("ask mac"); throw Unreachable() })
        #expect(steps.done == ["wipe here", "ask mac"])
        #expect(outcome == DeleteAll.bridgeUnreachable)
    }

    @Test func aBusyMacStillOffersDeleteAnyway() async {
        let outcome = await DeleteAll.run(macPaired: true, wipeHere: {}, askMac: { response(deleted: false, memory: "busy") })
        #expect(outcome.offerForce)
    }

    @Test func eachCaseHasItsOwnLine() {
        let lines = [DeleteAll.noMac.line, DeleteAll.bridgeUnreachable.line, DeleteAll.outcome(of: response(deleted: true)).line]
        #expect(Set(lines).count == 3)
    }

    @Test func aMacIsPairedOnlyWithASavedAddressAndAKey() {
        #expect(!DeleteAll.macPaired(savedBridgeURL: nil, apiKey: ""))
        #expect(!DeleteAll.macPaired(savedBridgeURL: nil, apiKey: "made-up-key"))  // the placeholder address is not a Mac
        #expect(!DeleteAll.macPaired(savedBridgeURL: "http://192.168.1.10:8000", apiKey: " "))
        #expect(DeleteAll.macPaired(savedBridgeURL: "http://192.168.1.10:8000", apiKey: "made-up-key"))
        #expect(DeleteAll.macPaired(savedBridgeURL: nil, apiKey: "", uiTestBridge: true))
    }
}

// Review fable-app item 16: MetricKit's past payloads from before Delete All are not saved again.
@Suite struct DiagnosticsCutoffTests {
    func payload(end: String?) -> Data {
        var root: [String: Any] = ["crashDiagnostics": [["diagnosticMetaData": ["appVersion": "1.0", "signal": 11]]]]
        if let end { root["timeStampEnd"] = end; root["timeStampBegin"] = end }
        return try! JSONSerialization.data(withJSONObject: root)
    }
    // 2026-12-05 09:59:00 UTC
    let deletedAt: TimeInterval = 1_796_464_740

    @Test func aPayloadFromBeforeTheDeleteIsDropped() {
        #expect(DiagnosticPayloadReader.fromBeforeDelete(payload(end: "2026-12-04 09:00:00 +0000"), deletedAt: deletedAt))
        #expect(DiagnosticPayloadReader.fromBeforeDelete(payload(end: "2026-12-04T09:00:00Z"), deletedAt: deletedAt))
    }

    @Test func aPayloadFromAfterTheDeleteIsKept() {
        #expect(!DiagnosticPayloadReader.fromBeforeDelete(payload(end: "2026-12-06 09:00:00 +0000"), deletedAt: deletedAt))
    }

    @Test func withNoDeleteOrNoTimeNothingIsDropped() {
        #expect(!DiagnosticPayloadReader.fromBeforeDelete(payload(end: "2026-12-04 09:00:00 +0000"), deletedAt: nil))
        #expect(!DiagnosticPayloadReader.fromBeforeDelete(payload(end: nil), deletedAt: deletedAt))
        #expect(!DiagnosticPayloadReader.fromBeforeDelete(payload(end: "yesterday"), deletedAt: deletedAt))
    }

    @Test func theDeleteTimeSurvivesDeleteAllsSweep() {
        #expect(DeleteAll.keptKeys.contains(DiagnosticPayloadReader.deletedAtKey))
        #expect(!DeleteAll.keysToRemove(from: [DiagnosticPayloadReader.deletedAtKey]).contains(DiagnosticPayloadReader.deletedAtKey))
    }

    @Test func theTimeReads() {
        #expect(DiagnosticPayloadReader.endTime(of: payload(end: "2026-12-05 09:59:00 +0000"))?.timeIntervalSince1970 == deletedAt)
    }
}
