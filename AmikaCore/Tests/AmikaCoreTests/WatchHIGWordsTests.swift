import Foundation
import Testing
@testable import AmikaCore

// watch-link step 7: the Apple-guidelines audit's HIG 6-8 on the Watch. The app targets do not build on Linux (D-07), so
// their sources are read as text here; the Watch UI tests (ScreensUITests, WatchReplyUITests, WatchApprovalUITests)
// assert the same labels and titles on the simulator in macOS CI.
@Suite("Watch HIG: named answers, a neutral Later, verbs to confirm, titled screens")
struct WatchHIGWordsTests {
    static func source(_ path: String) throws -> String { try ResilienceAuditTests.source(path) }

    @Test func theWords() {
        #expect(WatchScreenTitle.all == ["Talk", "Digest", "Message", "Look", "Settings"])
        #expect(WatchScreenTitle.all.allSatisfy { $0.count <= 8 })  // short, for a Watch title bar
        #expect(ApprovalCardWords.deny == "Deny" && ApprovalCardWords.later == "Later")
        #expect(WatchSendConfirm.send == "Send" && WatchSendConfirm.cancel == "Cancel")
    }

    @Test func eachMainScreenHasItsTitle() throws {
        let views = try Self.source("AmikaWatch/Views/WatchViews.swift")
        let screens: [(String, String)] = [("struct TalkView", "talk"), ("struct DigestListView", "digest"),
                                           ("struct ThreadDetailView", "message"), ("struct LookView", "look"),
                                           ("struct WatchSettingsView", "settings")]
        for (screen, title) in screens {
            let body = try ResilienceAuditTests.body(of: screen, in: views)
            #expect(body.contains(".navigationTitle(WatchScreenTitle.\(title))"), "\(screen) has no title")
        }
    }

    @Test func theSendConfirmationUsesVerbs() throws {
        let views = try Self.source("AmikaWatch/Views/WatchViews.swift")
        let thread = try ResilienceAuditTests.body(of: "struct ThreadDetailView", in: views)
        #expect(thread.contains("Button(WatchSendConfirm.send)") && thread.contains("Button(WatchSendConfirm.cancel, role: .cancel)"))
        #expect(!views.contains("Button(\"Yes\")") && !views.contains("Button(\"No\""))
    }

    @Test func theApprovalCardNamesItsAnswersAndCanWait() throws {
        let file = try Self.source("AmikaWatch/Views/ApprovalCard.swift")
        let card = try ResilienceAuditTests.body(of: "struct ApprovalCardView", in: file)
        #expect(card.contains("Button(ApprovalCardWords.deny) { model.tapDeny() }"))
        #expect(!card.contains("\"xmark\""), "the X that meant Deny is back")
        // Later decides nothing: the same leave as a card that timed out, so the approval stays waiting.
        #expect(card.contains("Button(ApprovalCardWords.later) { model.leaveCard() }"))
        #expect(card.contains("accessibilityIdentifier(\"approvalLater\")"))
    }

    @Test func laterLeavesTheApprovalWaiting() {
        // The card's leave (ApprovalsWatchModel.apply(.leave)) marks it left: the queue offers the next card, the
        // approval stays open for Needs you.
        let a = Approval(id: "a1", source: .bridge, title: "Run it?", detail: "x", risk: .high, createdAt: "c", expiresAt: "e")
        let b = Approval(id: "b1", source: .bridge, title: "And this?", detail: "y", risk: .low, createdAt: "c", expiresAt: "e")
        var queue = ApprovalQueue(pending: [a, b])
        #expect(queue.nextCard?.id == "a1")
        queue.markLeftScreen("a1")
        #expect(queue.nextCard?.id == "b1")
        #expect(queue.open.map(\.id).contains("a1"))
    }

    @Test func theUITestsAssertTheLabelsAndTitles() throws {
        let screens = try Self.source("AmikaWatchUITests/ScreensUITests.swift")
        for title in WatchScreenTitle.all { #expect(screens.contains("titled(\"\(title)\")"), "\(title)") }
        #expect(screens.contains("XCTAssertEqual(confirm.label, \"Send\")"))
        let reply = try Self.source("AmikaWatchUITests/WatchReplyUITests.swift")
        #expect(reply.contains("XCTAssertEqual(app.buttons[\"replyConfirmCancel\"].firstMatch.label, \"Cancel\")"))
        let approval = try Self.source("AmikaWatchUITests/WatchApprovalUITests.swift")
        #expect(approval.contains("XCTAssertEqual(deny.label, \"Deny\")") && approval.contains("XCTAssertEqual(later.label, \"Later\")"))
    }
}
