import Foundation
import Testing
@testable import AmikaCore

/// phone-hands round 4 (fc64f240) in the app: every turn's entry calls PhoneHands.turnBegins once, before anything
/// decides which path answers it, so a slot the hands left on one turn is gone at the turn after next whichever path
/// (her mind, Lite, the Mac, the stream, the hands) the turn between took. The app does not compile on Linux: the
/// lines are read from its source.
@Suite struct PhoneHandsTurnBeginsWiringTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let call = "PhoneHands.shared.turnBegins()"

    static func phoneModel() throws -> String {
        try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
    }

    static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "func \(function)("))
        let rest = source[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n    }\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// The four entries: the Watch's audio, the Watch's typed words, the iPhone's own (its queued turns go through it),
    /// and a turn the Watch did by itself, which no path here answers.
    @Test(arguments: ["answerAudioSteps", "answerTextSteps", "phoneTurnSteps", "fileDoneOnWatch"])
    func eachEntryBeginsTheTurnBeforeAnyPathIsChosen(entry: String) throws {
        let body = try Self.body(of: entry, in: Self.phoneModel())
        let begins = try #require(body.range(of: Self.call), "\(entry) never tells the hands a turn began")
        #expect(body.components(separatedBy: Self.call).count == 2, "\(entry) begins the turn more than once")
        for path in ["answerOnIPhone(", "liteText(", "liteAudio(", "liteRoute(", "streamToWatch(", "PhoneHands.shared.line(",
                     "client()", "decide("] {
            if let used = body.range(of: path) {
                #expect(begins.lowerBound < used.lowerBound, "\(entry) chooses a path (\(path)) before the turn begins")
            }
        }
    }

    /// Once per turn in the whole app: a second call on a path would use the slot up before his answer reaches it.
    @Test func noOtherPlaceBeginsATurn() throws {
        #expect(try Self.phoneModel().components(separatedBy: Self.call).count == 5)
        for file in ["AmikaPhone/Services/PhoneBrain.swift", "AmikaPhone/Services/PhoneHerMind.swift",
                     "AmikaPhone/Services/StreamingRelay.swift"] {
            let source = try String(contentsOf: Self.root.appendingPathComponent(file), encoding: .utf8)
            #expect(!source.contains("turnBegins()"), "\(file) begins a turn too")
        }
        let phoneTurns = try Self.body(of: "phoneTurns", in: Self.phoneModel())
        #expect(!phoneTurns.contains("turnBegins") && phoneTurns.contains("await phoneTurn(text: next.text"))
    }

    /// What the calls give, path by path: asked on one turn, the next turn answers it whatever the path of the one
    /// before; a turn between that no path hands to the slot (the Mac's, her mind's) leaves the turn after it nothing.
    @Test func aSlotLeftByOneTurnIsGoneAtTheNextWhicheverPathItTakes() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        for between in ["mind", "mac", "stream", "lite"] {
            var slot = HandsSlot()
            slot.began()  // the asking turn's entry
            _ = slot.turn("set a timer", now: now)  // the hands ask how long
            slot.began()  // the next turn's entry, any path
            if between == "lite" { _ = slot.turn("what's for dinner", now: now.addingTimeInterval(3)) }  // the hands read it
            slot.began()  // the turn after
            #expect(slot.asked == nil, "\(between)")
            #expect(slot.turn("ten minutes", now: now.addingTimeInterval(8)) == nil, "\(between)")
        }
        var answered = HandsSlot()
        answered.began()
        _ = answered.turn("set a timer", now: now)
        answered.began()
        #expect(answered.turn("ten minutes", now: now.addingTimeInterval(5))?.intent == .timer)
    }
}
