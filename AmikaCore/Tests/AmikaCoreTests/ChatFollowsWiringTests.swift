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
        #expect(rest.contains("} else if newest.newLine(fromThem: !line.fromAmika) {\n                    follow(proxy)"))
        #expect(rest.contains(".onChange(of: model.streaming.draftIsEmpty) { follow(proxy) }"))  // crash-hunt cause 5
        #expect(rest.contains("if newest.saw(spot) { follow(proxy) }"))  // her words, by the conversation's height
        #expect(rest.contains("withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: anchor) }"))
    }

    /// One mechanism (the lead's decision): only ChatFollow scrolls Chat, and only follow(_:) goes to the newest line.
    @Test func oneScrollerAndAWayBack() throws {
        let views = try source("AmikaPhone/Views/PhoneViews.swift")
        #expect(views.components(separatedBy: "to: Self.bottomID").count == 2)
        // follow(_:) itself refuses while they are scrolled up, so a caller that only knows "her words began" can't pull them
        #expect(views.contains("private func follow(_ proxy: ScrollViewProxy) {\n        guard newest.mayFollow else { return }\n"))
        #expect(views.contains("var mayFollow: Bool { rules.following }"))
        #expect(views.components(separatedBy: "proxy.scrollTo(").count == 3, "both in ChatFollow.settle")
        #expect(views.contains("ChatNewestButton(newest: newest) { follow(proxy) }"))
        #expect(views.contains(".accessibilityLabel(\"Go to the newest message\")"))
    }

    /// The way back floats: outside the bottom bar (inside it, it made the bar 44 pt taller over a crisis card's row),
    /// no strip behind it, and told where each card is. What covers the bottom is taken off what is seen.
    @Test func theWayBackTakesNoRoomAndKnowsTheCards() throws {
        let views = try source("AmikaPhone/Views/PhoneViews.swift")
        #expect(views.contains(".overlay(alignment: .bottomTrailing) { ChatNewestButton(newest: newest) { follow(proxy) } }"))
        #expect(views.contains(".safeAreaBar(edge: .bottom) {\n                ChatComposer(model: model)\n            }"))
        let from = try #require(views.range(of: "struct ChatNewestButton: View {"))
        let to = try #require(views.range(of: "struct LiteDraftRow: View {"))
        #expect(!views[from.lowerBound..<to.lowerBound].contains(".background("))
        #expect(views.contains("action: { newest.card(key, at: $0) }"))
        #expect(views.contains("coveredBottom: geometry.contentInsets.bottom"))
        #expect(!views.contains("geometry.visibleRect"))
    }

    /// freeze-root: ChatView's body must not run per token, so it reads neither draft nor whether it follows; the rows
    /// that show her words are views of their own.
    @Test func chatsBodyReadsNoToken() throws {
        let views = try source("AmikaPhone/Views/PhoneViews.swift")
        let from = try #require(views.range(of: "struct ChatView: View {"))
        let to = try #require(views.range(of: "enum ChatScroll {"))
        let chat = String(views[from.lowerBound..<to.lowerBound])
        // the stored flag (draftIsEmpty) flips twice a reply; the draft itself changes at each word
        let noFlag = chat.replacingOccurrences(of: "streaming.draftIsEmpty", with: "")
        #expect(!chat.contains("liteDraft") && !noFlag.contains("streaming.draft") && !chat.contains("newest.showsWayBack"))
        #expect(chat.contains("LiteDraftRow(model: model)") && chat.contains("StreamingDraftRow(model: model)"))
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
