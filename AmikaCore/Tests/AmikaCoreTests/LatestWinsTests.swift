import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt freeze-root cause 1: her pet's publish runs off the main thread, newest snapshot wins.
@Suite("Latest wins: her pet's publish off the main thread")
struct LatestWinsTests {
    final class Gate: @unchecked Sendable {
        let lock = NSLock()
        var open = false
        /// The first job is running (an event the tests wait for; `ran == 0` was true before it began, review-62).
        var started = false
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
            gate.lock.withLock { gate.started = true }
            // R-97200: bounded at 600 s
            for _ in 0..<600_000 where !gate.lock.withLock({ gate.open }) { Thread.sleep(forTimeInterval: 0.001) }
            gate.lock.withLock { gate.log.append(0) }
        }
        #expect(within { gate.lock.withLock { gate.started } })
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
            gate.lock.withLock { gate.started = true }
            // R-97200: bounded at 600 s
            for _ in 0..<600_000 where !gate.lock.withLock({ gate.open }) { Thread.sleep(forTimeInterval: 0.001) }
            gate.lock.withLock { gate.log.append(1) }
        }
        #expect(within { gate.lock.withLock { gate.started } }, "the first job runs before the wipe is asked")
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
        let first = owed.job(owes: false)
        #expect(!owed.take(first))
        let older = owed.job(owes: true), replaced = owed.job(owes: true), newest = owed.job(owes: false)
        // review-62's nit: the older job, still running when the newer one was asked for, reloads the older snapshot
        // only; the newer snapshot's reload stays owed.
        #expect(!owed.take(older))
        #expect(replaced < newest)
        #expect(owed.take(newest))
        #expect(!owed.take(newest))
    }

    @Test func onlyTheReplyThatUsedASessionLetsItGo() throws {
        final class Session {}
        var held = HeldSession<Session>()
        let hung = Session(), later = Session()
        held.hold(hung)
        held.letGo(ObjectIdentifier(hung))
        #expect(held.current == nil)
        held.hold(later)
        held.letGo(ObjectIdentifier(hung))  // the hung reply ends during the next turn
        #expect(held.current === later)
        let brain = try ResilienceAuditTests.source("AmikaPhone/Services/PhoneBrain.swift")
        #expect(brain.contains("let used = ObjectIdentifier(session)") && brain.contains("held.letGo(used)"))
        #expect(brain.components(separatedBy: "self?.letGo(used)").count == 3)  // a failure and a cut
    }

    @Test func aNewCardIsNewOnce() {
        var seen = NewOnes<Int>()
        var said: [Bool] = []
        for ids in [[], [1], [1], [1, 2], [2]] { said.append(seen.isNew(ids)) }
        #expect(said == [false, true, false, true, false])
    }

    /// review-62 MUST 2: the chat line is on disk when the app leaves the screen, and at once when it carries the card.
    @Test func chatIsWrittenWhenTheAppLeavesAndAtOnceForACard() async throws {
        let files = LatestWins(label: "test.chat"), disk = Disk()
        files.submit { disk.write("a line") }
        files.flush()
        #expect(disk.text == "a line")  // flush returns with it written
        let app = try ResilienceAuditTests.source("AmikaPhone/AmikaPhoneApp.swift")
        let phase = try #require(app.range(of: ".onChange(of: scenePhase) { _, phase in"))
        let leaves = try #require(app.range(of: "if phase != .active { PhonePrivateFiles.chatWriter.flush() }"))
        let first = try #require(app.range(of: "PhoneResilience.shared.sceneChanged(phase)"))
        #expect(phase.upperBound < leaves.lowerBound && leaves.upperBound < first.lowerBound)
        let wiring = try ResilienceAuditTests.source("AmikaPhone/Models/PhoneWiring.swift")
        let changed = try ResilienceAuditTests.body(of: "func chatChanged", in: wiring)
        let submit = try #require(changed.range(of: "chatWriter.submit {"))
        let card = try #require(changed.range(of:
            "if cardLines.isNew(lines.filter { $0.care?.showsCard == true }.map(\\.id)) { PhonePrivateFiles.chatWriter.flush() }"))
        #expect(submit.lowerBound < card.lowerBound)
    }

    private final class Disk: @unchecked Sendable {
        private let lock = NSLock()
        private var value = ""
        var text: String { lock.withLock { value } }
        func write(_ text: String) { lock.withLock { value = text } }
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
        // The owed reload is taken first, so a care change never leaves it standing (`||` would skip a second operand);
        // the care that is drawn is read before the write, in the job that runs (one-look).
        #expect(writes[0].contains("Self.petReload.job(owes: petReloadGuard.shouldReload(") && writes[1].contains("if Self.petReload.take(job) || careChanged {"))
        let care = try #require(writes[1].range(of: "let careChanged = PetStore.read()?.snapshot.care != snapshot.care"))
        let write = try #require(writes[1].range(of: "PetStore.write(snapshot"))
        #expect(care.upperBound < write.lowerBound)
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
