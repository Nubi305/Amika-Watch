import Foundation
import Testing
@testable import AmikaCore

/// crash-hunt step 3: Chat follows each new line to the bottom, so her reply to a long message comes on screen
/// (release probe 50806131934). The behaviour is checked by AmikaPhoneUITests/ChatFollowsUITests on the simulator;
/// this pins the wiring on Linux.
@Suite("Chat follows each new line")
struct ChatFollowsWiringTests {
    private func source(_ path: String) throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func chatScrollsToItsEndAtEachNewLineAndHerFirstWords() throws {
        let views = try source("AmikaPhone/Views/PhoneViews.swift")
        let chat = try #require(views.range(of: "struct ChatView: View {"))
        let rest = String(views[chat.lowerBound...])
        #expect(rest.contains("ScrollViewReader { proxy in"))
        #expect(rest.contains("Color.clear.frame(height: 1).id(Self.bottomID).accessibilityHidden(true)"))
        #expect(rest.contains(".onChange(of: model.chat.last?.id) { follow(proxy) }"))
        #expect(rest.contains(".onChange(of: model.streaming.draftIsEmpty) { follow(proxy) }"))
        #expect(rest.contains("if reduceMotion { proxy.scrollTo(Self.bottomID, anchor: .bottom) }"))
    }

    /// Chat reads `draftIsEmpty`, never her words as they come: each word would evaluate the whole Chat again
    /// (crash-hunt's FreezeCausesTests holds the same).
    @Test func onlyTheDraftRowReadsHerWords() throws {
        let views = try source("AmikaPhone/Views/PhoneViews.swift")
        #expect(!views.replacingOccurrences(of: "streaming.draftIsEmpty", with: "").contains("streaming.draft"))
        let relay = try source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(relay.contains("if empty != draftIsEmpty { draftIsEmpty = empty }"))
        // Message E: words taken back are put new in one place, which ends in draftChanged too.
        let redraw = "        if !text.hasPrefix(draft.text) { draft.reset() }\n        if text.count > draft.text.count { draft.append(String(text.dropFirst(draft.text.count))) }\n        draftChanged()\n"
        #expect(relay.contains(redraw))
        #expect(relay.components(separatedBy: "draft.reset()\n        draftChanged()").count + 1
                == relay.components(separatedBy: "draft.reset()").count)
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        let early = try #require(model.components(separatedBy: "\n").first { $0.contains("var earlyCard: ") })
        #expect(early.contains("cards.shown(landed: hasCard)") && !early.contains("draft"))
    }

    @Test func aUITestSendsAShortALongAndAnEmojiMessage() throws {
        let test = try source("AmikaPhoneUITests/ChatFollowsUITests.swift")
        #expect(test.contains("func testHerReplyToALongMessageComesOnScreen()"))
        #expect(test.contains("\"-AmikaProbeRealTurn\""))
        #expect(test.contains("while Date().timeIntervalSince(started) < 600 {"))
    }
}
