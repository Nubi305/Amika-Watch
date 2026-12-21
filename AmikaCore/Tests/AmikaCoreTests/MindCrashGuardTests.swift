import Foundation
import Testing
@testable import AmikaCore

/// crash-hunt: a launch after the app died inside her mind's work steps her down one rung for that build
/// (GPU -> CPU -> off); a new build starts again; a clean run leaves no trace. A "crash" here is a guard whose work
/// began and never ended, read by the next guard on the same folder, as the next launch reads it.
@Suite("Her mind's crash guard")
struct MindCrashGuardTests {
    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("mind-crash-\(UUID().uuidString)", isDirectory: true)
    }

    /// Fails before the guard exists in the app: with no guard her GPU is used again after every crash.
    @Test func aCrashOnTheGPUMovesHerToTheCPUForThisBuild() {
        let dir = folder()
        let first = MindCrashGuard(folder: dir, build: "28")
        #expect(first.rung == .gpu && first.crashedIn == nil && first.note == nil)
        first.begin(.gpu)  // the app dies here
        let next = MindCrashGuard(folder: dir, build: "28")
        #expect(next.crashedIn == .gpu)
        #expect(next.rung == .cpu)
        #expect(next.note?.contains("processor") == true)
        // and stays there for the build, launch after launch
        #expect(MindCrashGuard(folder: dir, build: "28").rung == .cpu)
    }

    @Test func aCrashOnTheCPUTooTurnsHerMindOffUntilANewBuild() {
        let dir = folder()
        MindCrashGuard(folder: dir, build: "28").begin(.gpu)
        MindCrashGuard(folder: dir, build: "28").begin(.cpu)
        let third = MindCrashGuard(folder: dir, build: "28")
        #expect(third.crashedIn == .cpu && third.rung == .off)
        #expect(third.note?.contains("crisis help always works") == true)
        let fixed = MindCrashGuard(folder: dir, build: "29")
        #expect(fixed.rung == .gpu && fixed.crashedIn == nil)
    }

    @Test func workThatEndsLeavesNoCrash() {
        let dir = folder()
        let guardOne = MindCrashGuard(folder: dir, build: "28")
        guardOne.begin(.gpu)
        guardOne.begin(.gpu)  // a load and a reply overlapping
        guardOne.end()
        guardOne.end()
        let next = MindCrashGuard(folder: dir, build: "28")
        #expect(next.crashedIn == nil && next.rung == .gpu)
    }

    @Test func theEngineIsGuardedAroundLoadAndReplyAndAThrowIsNoCrash() throws {
        let dir = folder()
        let crashGuard = MindCrashGuard(folder: dir, build: "28")
        let inner = RecordingMindEngine()
        let engine = GuardedMindEngine(inner, crashGuard: crashGuard)
        try engine.load(compute: .gpu, threads: 2)
        _ = try engine.reply(MindRequest(messages: [MindMessage(role: "user", content: "Hi")], prefixCount: 0, sampling: MindSampling())) { _ in true }
        inner.failNext = true
        #expect(throws: (any Error).self) { _ = try engine.reply(MindRequest(messages: [MindMessage(role: "user", content: "Hi")], prefixCount: 0, sampling: MindSampling())) { _ in true } }
        #expect(MindCrashGuard(folder: dir, build: "28").rung == .gpu)
        #expect(inner.calls.contains(.load(.gpu, 2)) && inner.calls.contains(.reply(.gpu)))
    }

    @Test func aResetStartsAgainAtTheGPU() {
        let dir = folder()
        MindCrashGuard(folder: dir, build: "28").begin(.gpu)
        let after = MindCrashGuard(folder: dir, build: "28")
        #expect(after.rung == .cpu)
        after.reset()
        #expect(after.rung == .gpu && MindCrashGuard(folder: dir, build: "28").rung == .gpu)
    }

    /// Review (Fable, crash-hunt): a reply still running when they leave the app (send, then lock the phone) may be
    /// suspended and then reclaimed by iOS, or swiped away. That is not a crash of hers and counts nothing.
    @Test func workLeftRunningInTheBackgroundIsNoCrash() {
        let dir = folder()
        let running = MindCrashGuard(folder: dir, build: "28")
        running.begin(.cpu)
        running.setInFront(false)  // the app went to the background mid-reply, then iOS ended it
        #expect(MindCrashGuard(folder: dir, build: "28").crashedIn == nil)
        let background = MindCrashGuard(folder: dir, build: "28")
        background.setInFront(false)
        background.begin(.cpu)  // a Watch turn while the app is in the background, ended by iOS
        #expect(MindCrashGuard(folder: dir, build: "28").rung == .gpu)
        let back = MindCrashGuard(folder: dir, build: "28")
        back.begin(.gpu)
        back.setInFront(false)
        back.setInFront(true)  // in front again with the reply still running: a crash now counts
        #expect(MindCrashGuard(folder: dir, build: "28").crashedIn == .gpu)
    }

    /// One crash on the CPU alone (no GPU crash before it) steps her to the CPU, not off: off needs a crash on each,
    /// or two on the CPU.
    @Test func oneCPUCrashAloneKeepsHerOnTheCPU() {
        let dir = folder()
        MindCrashGuard(folder: dir, build: "28").begin(.cpu)
        let once = MindCrashGuard(folder: dir, build: "28")
        #expect(once.crashedIn == .cpu && once.rung == .cpu)
        once.begin(.cpu)
        #expect(MindCrashGuard(folder: dir, build: "28").rung == .off)
    }
}

