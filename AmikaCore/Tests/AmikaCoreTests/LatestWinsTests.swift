import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt freeze-root cause 1: her pet's publish runs off the main thread, newest snapshot wins.
@Suite("Latest wins: her pet's publish off the main thread")
struct LatestWinsTests {
    final class Gate: @unchecked Sendable {
        let lock = NSLock()
        var open = false
        var log: [Int] = []
        var threads: [Bool] = []
    }

    /// Polls `ok` (R-97200: bounded at 600 s, never a fixed wait).
    private func within(_ ok: () -> Bool) -> Bool {
        for _ in 0..<60_000 where !ok() { Thread.sleep(forTimeInterval: 0.01) }
        return ok()
    }

    @Test func jobsWaitingBehindARunningOneCollapseToTheNewest() {
        let worker = LatestWins(label: "test.latest")
        let gate = Gate()
        worker.submit {
            // R-97200: bounded at 600 s
            for _ in 0..<600_000 where !gate.lock.withLock({ gate.open }) { Thread.sleep(forTimeInterval: 0.001) }
            gate.lock.withLock { gate.log.append(0) }
        }
        #expect(within { worker.ran == 0 && gate.lock.withLock { gate.log.isEmpty } })
        for n in 1...5 { worker.submit { gate.lock.withLock { gate.log.append(n) } } }
        gate.lock.withLock { gate.open = true }
        #expect(within { gate.lock.withLock { gate.log.count } == 2 })
        worker.flush()
        #expect(gate.lock.withLock { gate.log } == [0, 5])  // the four older snapshots never ran
        #expect(worker.dropped == 4)
    }

    @Test func aJobRunsOffTheCallersThread() {
        let worker = LatestWins(label: "test.latest.thread")
        let gate = Gate()
        let caller = ObjectIdentifier(Thread.current)
        worker.submit { gate.lock.withLock { gate.threads.append(ObjectIdentifier(Thread.current) == caller) } }
        worker.flush()
        #expect(gate.lock.withLock { gate.threads } == [false])
    }

    @Test func eachJobSubmittedWhileIdleRuns() {
        let worker = LatestWins(label: "test.latest.idle")
        let gate = Gate()
        for n in 1...3 {
            worker.submit { gate.lock.withLock { gate.log.append(n) } }
            worker.flush()
        }
        #expect(gate.lock.withLock { gate.log } == [1, 2, 3] && worker.dropped == 0)
    }

    @Test func aWipeDropsTheJobWaitingAndWaitsForTheOneRunning() {
        let worker = LatestWins(label: "test.latest.wipe")
        let gate = Gate()
        worker.submit {
            // R-97200: bounded at 600 s
            for _ in 0..<600_000 where !gate.lock.withLock({ gate.open }) { Thread.sleep(forTimeInterval: 0.001) }
            gate.lock.withLock { gate.log.append(1) }
        }
        #expect(within { worker.ran == 0 })
        worker.submit { gate.lock.withLock { gate.log.append(2) } }  // written before the wipe: must never land after it
        Thread { gate.lock.withLock { gate.open = true } }.start()
        worker.discardAndWait()
        #expect(gate.lock.withLock { gate.log } == [1])  // the running one finished first; the waiting one never ran
        worker.flush()
        #expect(gate.lock.withLock { gate.log } == [1])
    }

    // Cause 7: Chat's file was written on main at each new line; Delete All and a forget keep their order with it.
    @Test func chatsFileIsWrittenOffMainAndEveryWipeWaitsForIt() throws {
        let root = PhoneHandsTurnBeginsWiringTests.root
        let wiring = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneWiring.swift"), encoding: .utf8)
        let changed = try AppReviewRound13WatchTests.body(of: "chatChanged", in: wiring)
        #expect(changed.contains("PhonePrivateFiles.chatWriter.submit {"))
        #expect(!changed.components(separatedBy: "PhonePrivateFiles.chatWriter.submit {")[0].contains("ChatCache.encode("))
        let wipe = try AppReviewRound13WatchTests.body(of: "wipe", in: wiring)
        let drop = try #require(wipe.range(of: "PhonePrivateFiles.chatWriter.discardAndWait()"))
        let remove = try #require(wipe.range(of: "PhonePrivateFiles.file(PrivateFiles.chat).remove()"))
        #expect(drop.lowerBound < remove.lowerBound)
        let files = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhonePrivateFiles.swift"), encoding: .utf8)
        let all = try AppReviewRound13WatchTests.body(of: "deleteAll", in: files)
        #expect(all.contains("chatWriter.discardAndWait()"))
        let forget = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneForget.swift"), encoding: .utf8)
        let flush = try #require(forget.range(of: "PhonePrivateFiles.chatWriter.flush()"))
        let read = try #require(forget.range(of: "let saved = PhonePrivateFiles.read(PrivateFiles.chat"))
        #expect(flush.lowerBound < read.lowerBound)
    }

    @Test func whatAReplacedJobOwedIsDoneOnceByTheNext() {
        let owed = OwedOnce()
        #expect(!owed.take())
        owed.raise()
        owed.raise()
        #expect(owed.take())
        #expect(!owed.take())
    }

    // The app's side, pinned on Linux (the lead's cause 1): a typed turn's "still thinking" moves her face and the
    // Chat label only, never the pet's publish; the publish writes and reloads on the worker, not on main.
    @Test func stillThinkingOnATypedTurnPublishesNothingAndThePublishIsOffMain() throws {
        let root = PhoneHandsTurnBeginsWiringTests.root
        let pet = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Pet/PhonePet.swift"), encoding: .utf8)
        let still = try AppReviewRound13WatchTests.body(of: "petStillThinking", in: pet)
        #expect(still.contains("guard publish else { return }"))
        let publish = try AppReviewRound13WatchTests.body(of: "publishPet", in: pet)
        #expect(publish.contains("Self.petWriter.submit {"))
        let writes = publish.components(separatedBy: "Self.petWriter.submit {")
        // A reload counted for a publish that a newer one replaces is still owed, and Delete All waits for the writer.
        #expect(publish.contains("Self.petReload.raise()") && writes[1].contains("if Self.petReload.take() {"))
        let phone = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let wipe = try AppReviewRound13WatchTests.body(of: "wipeThisPhone", in: phone)
        let waits = try #require(wipe.range(of: "Self.petWriter.discardAndWait()"))
        let clear = try #require(wipe.range(of: "PetStore.clear()"))
        #expect(waits.upperBound < clear.lowerBound)
        #expect(!writes[0].contains("PetStore.write(") && !writes[0].contains("reloadTimelines("))
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(model.contains("self.petStillThinking(true, publish: fromWatch)"))
        #expect(model.contains("petStillThinking(false, publish: fromWatch)"))
        #expect(!model.contains("petStillThinking(true)") && !model.contains("petStillThinking(false)"))
    }
}
