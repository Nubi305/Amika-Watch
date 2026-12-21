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
        #expect(rest.contains(".onChange(of: model.streaming.draft.text.isEmpty) { follow(proxy) }"))
        #expect(rest.contains("if reduceMotion { proxy.scrollTo(Self.bottomID, anchor: .bottom) }"))
    }

    @Test func aUITestSendsAShortALongAndAnEmojiMessage() throws {
        let test = try source("AmikaPhoneUITests/ChatFollowsUITests.swift")
        #expect(test.contains("func testHerReplyToALongMessageComesOnScreen()"))
        #expect(test.contains("\"-AmikaProbeRealTurn\""))
        #expect(test.contains("while Date().timeIntervalSince(started) < 600 {"))
    }
}
