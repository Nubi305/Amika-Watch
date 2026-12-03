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

    @Test func askingBeforeItIsMadeDoesNotWaitForTheMaking() async {
        let lookup = slowLookup()
        let start = Date()
        let got = await withCheckedContinuation { (done: CheckedContinuation<String, Never>) in
            lookup.get { done.resume(returning: $0) }
            // `get` has returned: the caller (main, on the Watch) was not held for the 0.4 s lookup.
            #expect(Date().timeIntervalSince(start) < 0.2)
        }
        #expect(got == "en-US")
        #expect(Date().timeIntervalSince(start) >= 0.35)  // the value came when it was made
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
        let lookup = slowLookup(0.2)
        let start = Date()
        lookup.warmUp()
        #expect(Date().timeIntervalSince(start) < 0.1)
        #expect(lookup.ready == nil)
        try await Task.sleep(for: .milliseconds(600))
        #expect(lookup.ready == "en-US")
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

/// The Watch never looks up the system voice on main (lead run 47172303568: 34 s in AVSpeechSynthesisVoice.init).
@Suite("The Watch's system voice is looked up off main")
struct SystemVoiceWiringTests {
    @Test func onlySystemVoiceMakesTheVoiceAndTheAppWarmsItUpAtLaunch() throws {
        let watch = DeleteAllTests.appSources().filter { $0.path.hasPrefix("AmikaWatch/") }
        #expect(watch.contains { $0.path == "AmikaWatch/Services/SystemVoice.swift" })
        for (path, text) in watch {
            let code = text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            let makes = code.filter { $0.contains("AVSpeechSynthesisVoice(") }
            if path == "AmikaWatch/Services/SystemVoice.swift" {
                #expect(makes.count == 1, "SystemVoice makes the voice in its lookup")
            } else {
                #expect(makes.isEmpty, "\(path) looks up the system voice itself: \(makes)")
            }
        }
        let app = try ResilienceAuditTests.source("AmikaWatch/AmikaWatchApp.swift")
        #expect(app.contains("SystemVoice.warmUp()"))
        let player = try ResilienceAuditTests.source("AmikaWatch/Services/AudioManager.swift")
        #expect(player.contains("SystemVoice.withEnglish"))
    }
}
