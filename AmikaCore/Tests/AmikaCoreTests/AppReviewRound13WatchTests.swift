import Foundation
import Testing
@testable import AmikaCore

/// fable-review-app round 13 on the Watch side of Delete All. 13-a: a Talk or Text the Watch sent before the wipe and
/// the iPhone gets after it is dropped as a Quick Idea is, never answered or kept. 13-c: the Stop the Watch's own wipe
/// sends for its old turn cuts nothing in the new generation. (13-b, the Watch's care card, stays: the Watch has no
/// other way to the helplines.) The app does not compile on Linux: its lines are read from its source.
@Suite struct AppReviewRound13WatchTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func phoneModel() throws -> String {
        try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
    }

    static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "func \(function)("))
        let rest = source[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n    }\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// The text of one `case .x` of PhoneModel.handle, up to the next case.
    static func handleCase(_ name: String) throws -> String {
        let handle = try body(of: "handle", in: phoneModel())
        let start = try #require(handle.range(of: "case .\(name)("))
        let rest = handle[start.upperBound...]
        let end = rest.range(of: "\n        case .")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    // MARK: 13-a

    @Test func aRequestSaidBeforeTheWipeIsDroppedAndOneAfterItIsNot() {
        let wipe = Date(timeIntervalSince1970: 1_780_000_000)
        #expect(DeleteAll.saidBefore(wipe.timeIntervalSince1970 - 0.5, wipeStartedAt: wipe))
        #expect(!DeleteAll.saidBefore(wipe.timeIntervalSince1970, wipeStartedAt: wipe))
        #expect(!DeleteAll.saidBefore(wipe.timeIntervalSince1970 + 3, wipeStartedAt: wipe))
        #expect(!DeleteAll.saidBefore(wipe.timeIntervalSince1970 - 3600, wipeStartedAt: nil))  // no Delete All ran
        // The same line as a Quick Idea's (DeleteAll.arrival): what was said before the wipe is dropped.
        #expect(DeleteAll.arrival(ofIdeaMadeAt: wipe.addingTimeInterval(-0.5), wipeStartedAt: wipe, wiping: false) == .drop)
    }

    @Test(arguments: [("talkRequest", "chunk.timestamp", "PhoneTalkVoice.shared.noteTurn"),
                      ("textRequest", "request.timestamp", "chat.append"),
                      ("talkStart", "startedAt", "assemblers[id] = ")])
    func eachWatchRequestIsHeldToTheWipesTimeBeforeAnythingOfIt(name: String, stamp: String, first: String) throws {
        let body = try Self.handleCase(name)
        let guardLine = try #require(body.range(of: "DeleteAll.saidBefore(\(stamp), wipeStartedAt: wipeStartedAt)"),
                                     "\(name) is answered when it was said before Delete All")
        let used = try #require(body.range(of: first))
        #expect(guardLine.lowerBound < used.lowerBound, "\(name) keeps something of a request from before the wipe")
    }

    @Test func aTalkHalfArrivedAtTheWipeNeverStartsAgain() throws {
        let wipe = try Self.body(of: "wipeThisPhone", in: Self.phoneModel())
        let marked = try #require(wipe.range(of: "droppedTalks.insert(id)"))  // round 48-2 (49-3: or answered, if it had ended)
        let cleared = try #require(wipe.range(of: "assemblers = [:]"))
        #expect(marked.lowerBound < cleared.lowerBound)
        // A chunk of a finished Talk is not assembled (review B1), and a dropped request's later chunks are not either
        // (round 48-2: they are dropped, and its last chunk is answered with the fixed line).
        let talk = try Self.handleCase("talkRequest")
        #expect(talk.contains("guard !finishedTalks.contains(chunk.id) else { break }"))
        let dropped = try #require(talk.range(of: "guard !droppedTalks.contains(chunk.id), !DeleteAll.saidBefore(chunk.timestamp, wipeStartedAt: wipeStartedAt) else {"))
        let assembled = try #require(talk.range(of: "entry.assembler.add("))
        #expect(dropped.lowerBound < assembled.lowerBound)
        var finished = FinishedTalks()
        finished.insert("t-before-wipe")
        #expect(finished.contains("t-before-wipe"))
    }

    // MARK: 13-c

    @Test func theWipeEmptiesWatchStopsBeforeAnyAwait() throws {
        let wipe = try Self.body(of: "wipeThisPhone", in: Self.phoneModel())
        let emptied = try #require(wipe.range(of: "watchStops = WatchStops()"))
        let firstAwait = try #require(wipe.range(of: "await "))
        #expect(emptied.lowerBound < firstAwait.lowerBound)
    }

    @Test func aStopOfATurnFromBeforeTheWipeCutsNothing() throws {
        let body = try Self.handleCase("talkInterrupted")
        #expect(body.contains("let current = connectivity.isCurrent(id)"))
        #expect(body.contains("if current, case .cut(let words) = watchStops.stopped(id, heardWords: heardWords)"))
        #expect(body.contains("} else if current, let session = streaming.finishedWatchTurn(id) {"))
        // What the guard reads: a turn begun before the wipe is not current after it; one begun after is.
        var fence = WatchReplyFence()
        fence.began("old")
        fence.wipe()
        fence.began("new")
        #expect(!fence.current("old") && fence.current("new"))
        // And an emptied WatchStops cuts nothing for an id it never saw.
        var stops = WatchStops()
        #expect(stops.stopped("old", heardWords: 3) == .none)
    }
}
