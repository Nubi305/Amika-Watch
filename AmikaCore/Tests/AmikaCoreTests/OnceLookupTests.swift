import Foundation
import Testing
@testable import AmikaCore

/// The Watch's system voice is looked up once, off the caller's thread (watch-ui-green: on CI the lookup held the
/// Watch's main thread for 34 s, lead run 47172303568). `make` here stands in for it: slow, and counted.
@Suite("OnceLookup: a slow value made once, never on the caller's thread")
struct OnceLookupTests {
    private func slowLookup(_ seconds: Double = 0.4) -> OnceLookup<String> {
        OnceLookup(label: "test") {
            Thread.sleep(forTimeInterval: seconds)
            return "en-US"
        }
    }

    /// A lookup held until the test lets it go (ci-green: order, not a clock; a starved runner can hold any caller
    /// past a 0.1 s bar). It lets itself go after 600 s (R-97200) so a broken lookup cannot hang the run.
    private func heldLookup(_ gate: DispatchSemaphore) -> OnceLookup<String> {
        OnceLookup(label: "test") {
            _ = gate.wait(timeout: .now() + 600)
            return "en-US"
        }
    }

    /// Polls for the value, bounded at 600 s (R-97200).
    private func readyValue(_ lookup: OnceLookup<String>) async -> String? {
        let deadline = ContinuousClock.now + .seconds(600)
        while lookup.ready == nil, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(10)) }
        return lookup.ready
    }

    @Test func askingBeforeItIsMadeDoesNotWaitForTheMaking() async {
        let gate = DispatchSemaphore(value: 0)
        let lookup = heldLookup(gate)
        let answered = Flag()
        let got = await withCheckedContinuation { (done: CheckedContinuation<String, Never>) in
            lookup.get { answered.raise(); done.resume(returning: $0) }
            // `get` has returned while the lookup is still held: the caller (main, on the Watch) was not held for it.
            #expect(!answered.isSet && lookup.ready == nil)
            gate.signal()
        }
        #expect(got == "en-US")  // the value came when it was made
        #expect(answered.isSet)
    }

    @Test func manyAsksMakeItOnceAndEveryAskIsAnsweredOnce() async {
        let lookup = slowLookup(0.2)
        let answers = await withTaskGroup(of: String.self) { group in
            for _ in 0..<20 {
                group.addTask { await withCheckedContinuation { done in lookup.get { done.resume(returning: $0) } } }
            }
            var all: [String] = []
            for await answer in group { all.append(answer) }
            return all
        }
        #expect(answers.count == 20)
        #expect(answers.allSatisfy { $0 == "en-US" })
        #expect(lookup.made == 1)
    }

    @Test func warmUpReturnsAtOnceAndOnceMadeTheValueIsHandedOverOnTheCallersThread() async throws {
        let gate = DispatchSemaphore(value: 0)
        let lookup = heldLookup(gate)
        lookup.warmUp()
        // warmUp has returned while the lookup is still held.
        #expect(lookup.ready == nil)
        gate.signal()
        #expect(await readyValue(lookup) == "en-US")
        #expect(answeredBeforeGetReturns(lookup))  // ready: handed over at once, not later on the lookup's queue
        lookup.warmUp()  // again: nothing more is made
        #expect(lookup.made == 1)
    }

    private final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var set = false
        func raise() { lock.withLock { set = true } }
        var isSet: Bool { lock.withLock { set } }
    }

    private func answeredBeforeGetReturns(_ lookup: OnceLookup<String>) -> Bool {
        let flag = Flag()
        lookup.get { _ in flag.raise() }
        return flag.isSet
    }
}

/// No app looks up the system voice on main (lead run 47172303568: the Watch's main thread held 34 s in
/// AVSpeechSynthesisVoice.init); Shared/SystemVoice.swift does it once, off main, for the Watch and the iPhone.
@Suite("The system voice is looked up off main, in every app")
struct SystemVoiceWiringTests {
    @Test func onlySystemVoiceMakesTheVoiceAndBothAppsWarmItUpAtLaunch() throws {
        let sources = DeleteAllTests.appSources()
        #expect(sources.contains { $0.path == "Shared/SystemVoice.swift" })
        #expect(sources.contains { $0.path.hasPrefix("AmikaPhone/") } && sources.contains { $0.path.hasPrefix("AmikaWatch/") })
        for (path, text) in sources {
            let code = text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            let makes = code.filter { $0.contains("AVSpeechSynthesisVoice(") }
            if path == "Shared/SystemVoice.swift" {
                #expect(makes.count == 1, "SystemVoice makes the voice in its lookup")
            } else {
                #expect(makes.isEmpty, "\(path) looks up the system voice itself: \(makes)")
            }
        }
        for app in ["AmikaWatch/AmikaWatchApp.swift", "AmikaPhone/AmikaPhoneApp.swift"] {
            let initBody = try ResilienceAuditTests.body(of: "init()", in: try ResilienceAuditTests.source(app))
            #expect(initBody.contains("SystemVoice.warmUp()"), "\(app) warms the voice up at launch")
        }
        // Her replies read aloud wait for the voice off main; a stop during the lookup cancels the line.
        let watchPlayer = try ResilienceAuditTests.body(of: "func speak(_ text: String, speed: VoiceSpeed)",
                                                         in: try ResilienceAuditTests.source("AmikaWatch/Services/AudioManager.swift"))
        #expect(watchPlayer.contains("SystemVoice.withEnglish") && watchPlayer.contains("speakTurn == turn"))
        let stream = try ResilienceAuditTests.source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(try ResilienceAuditTests.body(of: "private func playNext()", in: stream).contains("self.readTurn == turn"))
        #expect(try ResilienceAuditTests.body(of: "func stop()", in: stream).contains("readTurn += 1"))
        let listening = try ResilienceAuditTests.body(of: "func say(text: String, audio: Data?, speed: VoiceSpeed) async",
                                                      in: try ResilienceAuditTests.source("AmikaPhone/Services/PhoneAlwaysListening.swift"))
        #expect(listening.contains("SystemVoice.withEnglish") && listening.contains("self.generation.current == number"))
        // A slow lookup never holds a sentence for long: after SystemVoice.lookupWait it is read in the default voice.
        let voice = try ResilienceAuditTests.source("Shared/SystemVoice.swift")
        #expect(voice.contains("static let lookupWait: TimeInterval = 2") && voice.contains("once.run { then(nil) }"))
    }
}
