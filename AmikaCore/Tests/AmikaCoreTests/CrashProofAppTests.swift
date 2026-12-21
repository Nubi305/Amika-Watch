import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/crash-proof.md, the crash audit's app-side items, as far as their logic lives in AmikaCore: the apps
/// call these helpers, which run here on Linux.
@Suite("Crash-proof: the apps' audio sizes and one-time opens")
struct CrashProofAppTests {
    @Test("A 0 Hz or broken rate sizes no buffer, where the taps trapped (items 9 and 10)")
    func audioRates() {
        #expect(AudioFrames.capacity(frames: 4_096, from: 48_000, to: 16_000) == UInt32(1_365 + 32))
        #expect(AudioFrames.capacity(frames: 1_024, from: 16_000, to: 16_000, pad: 0) == UInt32(1_024))
        for rate in [0, -1, Double.nan, .infinity] {
            #expect(AudioFrames.capacity(frames: 4_096, from: rate, to: 16_000) == nil, "\(rate)")
            #expect(AudioFrames.capacity(frames: 4_096, from: 16_000, to: rate) == nil, "\(rate)")
            #expect(!AudioFrames.usable(rate: rate, channels: 1), "\(rate)")
        }
        #expect(AudioFrames.capacity(frames: 4_096, from: 1e-300, to: 16_000) == nil)
        #expect(AudioFrames.capacity(frames: -1, from: 16_000, to: 16_000) == nil)
        #expect(!AudioFrames.usable(rate: 48_000, channels: 0))
        #expect(AudioFrames.usable(rate: 48_000, channels: 1))
    }

    actor Opens {
        var count = 0
        var released = false
        func open() async -> Int {
            count += 1
            let end = Date().addingTimeInterval(600)
            while !released, Date() < end { try? await Task.sleep(for: .milliseconds(5)) }
            return count
        }
        func release() { released = true }
        var arrived = 0
        func arrive() { arrived += 1 }
        func waiting() -> Bool { count == 0 || arrived < 20 }
    }

    @Test("Callers that ask while the value is being made share one making (item 3)")
    func oneMaking() async {
        let opens = Opens()
        let once = AsyncOnce<Int> { await opens.open() }
        let values = await withTaskGroup(of: Int.self, returning: [Int].self) { group in
            for _ in 0..<20 { group.addTask { await opens.arrive(); return await once.value() } }
            // All 20 ask while the first making is held open.
            let end = Date().addingTimeInterval(600)
            while await opens.waiting(), Date() < end { try? await Task.sleep(for: .milliseconds(5)) }
            await Task.yield()
            await opens.release()
            return await group.reduce(into: []) { $0.append($1) }
        }
        #expect(values == Array(repeating: 1, count: 20))
        #expect(await opens.count == 1)
        #expect(await once.started == 1)
        #expect(await once.value() == 1)
    }

    @Test("Of a task's work and its expiry, only the first completes it (item 6)")
    func firstOnly() async {
        let first = FirstOnly()
        let wins = await withTaskGroup(of: Bool.self, returning: Int.self) { group in
            for _ in 0..<100 { group.addTask { first.take() } }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        #expect(wins == 1)
        #expect(!first.take())
    }

    @Test("The art cache holds at most its cap, dropping what was drawn longest ago (item 12)")
    func artCacheCap() {
        var cache = ByteLRU<String, Int>(capBytes: 100)
        cache.insert("a", 1, bytes: 40)
        cache.insert("b", 2, bytes: 40)
        #expect(cache.value("a") == 1)  // a is now newer than b
        cache.insert("c", 3, bytes: 40)
        #expect(cache.value("b") == nil)
        #expect(cache.value("a") == 1 && cache.value("c") == 3)
        #expect(cache.bytes == 80 && cache.count == 2)
        cache.insert("huge", 4, bytes: 500)  // larger than the cap: kept alone
        #expect(cache.count == 1 && cache.value("huge") == 4)
        cache.insert("huge", 5, bytes: 10)  // the same key again: counted once
        #expect(cache.bytes == 10)
        for i in 0..<1_000 { cache.insert("k\(i)", i, bytes: 7) }
        #expect(cache.bytes <= 100)
        cache.removeAll()
        #expect(cache.count == 0 && cache.bytes == 0)
    }
}
