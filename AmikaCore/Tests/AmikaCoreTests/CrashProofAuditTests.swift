import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/crash-proof.md, the Fable crash audit's items 4, 5 and 16-19: each case here trapped or ran for
/// minutes before its fix, and now ends at once with a plain answer.
@Suite("Crash-proof: the audit's numbers and long messages")
struct CrashProofAuditTests {
    /// Seconds a long message may take to read: the old patterns took minutes on these, the new ones well under one.
    static let readBound = 10.0

    static func seconds(_ work: () -> Void) -> Double {
        let start = Date()
        work()
        return Date().timeIntervalSince(start)
    }

    @Test("Forget reads a number spelled past Int and stops at the word before (item 4)")
    func numberPastInt() {
        let said = "forget the one " + Array(repeating: "hundred", count: 10).joined(separator: " ") + " things"
        let out = MemoryForms.wordsToDigits(said)
        #expect(out.hasPrefix("forget the "))
        #expect(MemoryForms.wordsToDigits("two hundred and five") == "205")
        // Each half within Int, their sum past it (the Fable review, M1): it trapped at the sum; now the first word stays
        // as said and the reading goes on from the next.
        let nine = "nine " + Array(repeating: "hundred", count: 6).joined(separator: " ") + " million nine "
            + Array(repeating: "hundred", count: 9).joined(separator: " ")
        let read = MemoryForms.wordsToDigits("forget \(nine) things")
        #expect(read.hasPrefix("forget nine hundred") && read.hasSuffix(" things"))
    }

    @Test("A list of nine things before a second order is still two orders (the Fable review, M2)")
    func longListThenSecondOrder() {
        let list = "milk and eggs and bread and butter and jam and tea and rice and salt and oats"
        let shopping = Hands.twoParts("add \(list) to my shopping list and set a timer for ten minutes")
        #expect(shopping?.firstIntent == .listAdd && shopping?.secondIntent == .timer)
        let remind = Hands.twoParts("remind me to buy \(list) at 5pm and set a timer for ten minutes")
        #expect(remind?.firstIntent == .reminder && remind?.secondIntent == .timer)
    }

    @Test("A run of 20,000 spaces is read in time (the Fable review, S1)")
    func longSpaceRuns() {
        let said = "remind me to call mum" + String(repeating: " ", count: 20_000) + "x"
        #expect(Self.seconds { _ = HandsReminder.ownClause(said) } < Self.readBound)
        #expect(Self.seconds { _ = Hands.intent(said) } < Self.readBound)
        #expect(Self.seconds { _ = Hands.twoParts(said) } < Self.readBound)
        #expect(SpokenForms.oneSpace("a  b \t\n c\t") == "a b\nc ")
    }

    @Test("A reminder said with a thousand spaces is read in time (item 5, ownClause)")
    func ownClauseSpaces() {
        let said = "remind me to call mum" + String(repeating: " ", count: 1_000) + "x"
        let took = Self.seconds { _ = HandsReminder.ownClause(said) }
        #expect(took < Self.readBound)
    }

    @Test("A long run of joiners or commas is read in time (item 5, twoParts and intent)")
    func longRuns() {
        let joined = Array(repeating: "call mum", count: 400).joined(separator: " and then ")
        #expect(Self.seconds { _ = Hands.twoParts(joined) } < Self.readBound)
        let commas = String(repeating: "a,", count: 2_000)
        #expect(Self.seconds { _ = Hands.intent(commas) } < Self.readBound)
        #expect(Self.seconds { _ = MacNeed.of(commas) } < Self.readBound)
    }

    @Test("A clip whose canvas is past any screen is turned away, not read as an Int (item 16)")
    func canvasPastAnyScreen() throws {
        var clip = try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data("""
        {"name": "hair", "canvas": {"width": 600, "height": 1000},
         "frames": [{"file": "clip_hair_04.png", "hold": 3}],
         "neck_track": [{"x": 300, "y": 240, "angle": 0}]}
        """.utf8))
        #expect(clip.problem() == nil)
        for side in [1e19, .infinity, .nan] {
            clip.canvas.width = side
            #expect(clip.problem() == "clip hair: canvas", "\(side)")
        }
    }

    @Test("A REAL past Int64 in an imported memory file reads as no number (item 17)")
    func realPastInt64() {
        #expect(MemoryValue.real(1e30).int == nil)
        #expect(MemoryValue.real(-.infinity).int == nil)
        #expect(MemoryValue.real(.nan).int == nil)
        #expect(MemoryValue.real(42.9).int == 42)
    }

    @Test("A wake snippet with a negative or huge chunk count is dropped (item 18)")
    func wakeSnippetCounts() {
        var assembler = WakeSnippetAssembler()
        for total in [-2, 0, Int.max] {
            let chunk = WakeSnippetChunk(id: "w\(total)", audioData: Data([1, 2]), chunkIndex: 0, totalChunks: total, timestamp: 0)
            #expect(assembler.add(chunk, now: 0) == nil)
        }
        let whole = WakeSnippetChunk(id: "ok", audioData: Data([1, 2]), chunkIndex: 0, totalChunks: 1, timestamp: 0)
        #expect(assembler.add(whole, now: 0) == Data([1, 2]))
    }

    @Test("A Watch number past Int reads as no number (item 18, WCMessage)")
    func wireNumberPastInt() {
        #expect(Reader(["n": 1e300]).int("n") == nil)
        #expect(Reader(["n": 7.0]).int("n") == 7)
    }

    @Test("A Mac clock off by more than any Int of minutes is still said in words (item 19)")
    func clockDriftHuge() {
        #expect(!ClockDrift.amount(1e300).isEmpty)
        #expect(!ClockDrift.amount(-.greatestFiniteMagnitude).isEmpty)
    }
}
