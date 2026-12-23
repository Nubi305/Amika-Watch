import Foundation
import Testing
@testable import AmikaCore

// review-64 (watch-alive step 3), R-022: how long a crisis card stays on the Watch.
@Suite("Watch: a crisis card stays until it is closed or a new turn's own reply is in")
struct WristCardTests {
    private let flag = CareNotice(categories: [.distress], sources: ["user"])

    private func up() -> WristCard {
        var card = WristCard()
        card.after(.turnStarted(id: "flagged"))
        card.after(.replied(turn: "flagged", care: flag, real: true))
        return card
    }

    private func still(_ moments: WristCard.Moment..., line: SourceLocation = #_sourceLocation) {
        var card = up()
        for moment in moments { card.after(moment) }
        #expect(card.care == flag, "cleared by \(moments)", sourceLocation: line)
    }

    @Test func aStartDoesNotClearIt() { still(.turnStarted(id: "next")) }

    @Test func aTimeoutDoesNotClearIt() { still(.turnStarted(id: "next"), .turnEnded) }

    @Test func aLostLinkDoesNotClearIt() { still(.turnStarted(id: "next"), .linkLost, .turnEnded) }

    @Test func idleTimeDoesNotClearIt() { still(.idle, .turnStarted(id: "next"), .idle) }

    @Test func aReplyThatIsNotHersDoesNotClearIt() {
        still(.turnStarted(id: "next"), .replied(turn: "next", care: nil, real: false))
    }

    /// The flagged turn's own later parts, and a turn already under way when a late flag came, answer nothing new.
    @Test func aReplyToAnOlderTurnDoesNotClearIt() {
        still(.replied(turn: "flagged", care: nil, real: true))
        var card = WristCard()
        card.after(.turnStarted(id: "under way"))
        card.after(.flagged(flag))
        card.after(.replied(turn: "under way", care: nil, real: true))
        #expect(card.care == flag)
    }

    @Test func aNewTurnsOwnReplyClearsIt() {
        for care in [nil, CareNotice.medicalOnly] {
            var card = up()
            card.after(.turnStarted(id: "lost"))
            card.after(.linkLost)
            card.after(.turnStarted(id: "next"))
            card.after(.replied(turn: "next", care: care, real: true))
            #expect(card.care == nil)
        }
    }

    @Test func aFlaggedReplyKeepsItWithItsOwnCare() {
        let newer = CareNotice(categories: [.harmToOthers])
        for real in [true, false] {
            var card = up()
            card.after(.turnStarted(id: "next"))
            card.after(.replied(turn: "next", care: newer, real: real))
            card.after(.replied(turn: "next", care: nil, real: true))
            #expect(card.care == newer)
        }
    }

    @Test func thePersonClosesIt() {
        var card = up()
        card.after(.closed)
        #expect(card.care == nil)
        card.after(.flagged(flag))
        #expect(card.care == flag)  // the same flag again, after a close, is a new card
    }

    /// care-after: the card comes before her words, so they may close it while she still answers. The end of that same
    /// reply does not put it up again; the next flagged turn does, and so does a late flag.
    @Test func aCardClosedWhileSheAnswersStaysClosedForThatTurn() throws {
        var card = WristCard()
        card.after(.turnStarted(id: "t1"))
        card.after(.flagged(flag))
        card.after(.closed)
        card.after(.replied(turn: "t1", care: flag, real: true))
        #expect(card.care == nil)
        var late = card
        late.after(.flagged(flag))
        #expect(late.care == flag)
        card.after(.turnStarted(id: "t2"))
        card.after(.replied(turn: "t2", care: flag, real: true))
        #expect(card.care == flag)
        #expect(try model().contains("if lastCare != receiver.care { lastCare = receiver.care }"))
    }

    @Test func aMedicalNoteIsNoCard() {
        var card = WristCard()
        card.after(.flagged(.medicalOnly))
        #expect(card.care == nil)
    }

    @Test func aRelaunchKeepsItAndDeleteAllDoesNot() throws {
        let name = "wrist-card-\(UUID().uuidString)"
        let disk = try #require(UserDefaults(suiteName: name))
        defer { disk.removePersistentDomain(forName: name) }
        #expect(WristCard.load(disk).care == nil)
        up().save(disk)
        #expect(disk.object(forKey: WristCard.key) as? Bool == true)  // that it is up; not why, not her words
        var card = WristCard.load(disk)
        #expect(card.care?.showsCard == true)
        // why is not kept, so the line for a danger to someone else is not lost
        #expect(CrisisCard.forReply(card.care, settings: AmikaSettings())?.lines.contains(CrisisCard.othersLine) == true)
        #expect(CrisisCard.forReply(flag, settings: AmikaSettings())?.lines.contains(CrisisCard.othersLine) == false)
        card.after(.replied(turn: "reopened", care: nil, real: true))  // a turn from before the relaunch
        #expect(card.care != nil)
        card.after(.deletedAll)
        card.save(disk)
        #expect(card.care == nil && WristCard.load(disk).care == nil)
        #expect(DeleteAll.keysToRemove(from: [WristCard.key]) == [WristCard.key])
    }

    // MARK: the app asks this rule, and only it

    private func model() throws -> String { try CrisisLateWatchTests.source("AmikaWatch/ViewModels/WatchViewModel.swift") }

    private func body(of name: String, in source: String) throws -> Substring {
        let start = try #require(source.range(of: name))
        let end = try #require(source.range(of: "\n    }\n", range: start.upperBound..<source.endIndex))
        return source[start.upperBound..<end.lowerBound]
    }

    @Test func everyCardOnTheWatchIsRaisedHere() throws {
        let model = try model()
        #expect(model.contains("if let lastCare { cardMoment(.flagged(lastCare)) }"))
        #expect(model.contains("if let lateCare { cardMoment(.flagged(lateCare)) }"))
        #expect(try body(of: "func flagged(_ notice: CareNotice) {", in: CrisisLateWatchTests.source("AmikaWatch/Interaction/QuickIdea.swift"))
            .contains("WristCardStore.shared.after(.flagged(notice))"))
        #expect(try body(of: "private func settle(_ push: ErrandResultPush) {",
                         in: CrisisLateWatchTests.source("AmikaWatch/Interaction/WristErrandWatch.swift"))
            .contains("WristCardStore.shared.after(.flagged(notice))"))
    }

    /// Her caring picture reads the card alone, and every change of the card has it read again.
    @Test func herCaringPictureGoesUpAndDownWithTheCard() throws {
        #expect(try model().contains("    var showsCare: Bool { WristCardStore.shared.care != nil }\n"))
        let app = try CrisisLateWatchTests.source("AmikaWatch/AmikaWatchApp.swift")
        #expect(app.contains("AliveCareSource.reading = { [weak model] in model?.showsCare ?? false }"))
        let after = try body(of: "func after(_ moment: WristCard.Moment) {",
                             in: CrisisLateWatchTests.source("AmikaWatch/Interaction/WristCardStore.swift"))
        let compared = try #require(after.range(of: "let changed = card.care != next.care\n"))
        let set = try #require(after.range(of: "        card = next\n"))
        let refresh = try #require(after.range(of: "        if changed { AliveCareSource.refresh() }"))
        #expect(compared.upperBound <= set.lowerBound && set.upperBound <= refresh.lowerBound)
    }

    /// The errand screen shows the one card, not a copy that its next errand would clear.
    @Test func theErrandScreenShowsTheOneCard() throws {
        let errand = try CrisisLateWatchTests.source("AmikaWatch/Interaction/WristErrandWatch.swift")
        #expect(errand.contains("if let card = model.crisisCard {") && !errand.contains("CrisisCard.forReply("))
        #expect(errand.contains("onClose: { model.closeCrisisCard() })"))
        #expect(!(try model()).contains("ErrandStore.shared.careNotice"))
    }

    @Test func onlyTheRuleTakesItDown() throws {
        let model = try model()
        #expect(model.components(separatedBy: "cardMoment(.closed)").count == 2)
        #expect(try body(of: "func closeCrisisCard() {", in: model).contains("cardMoment(.closed)"))
        #expect(model.components(separatedBy: "cardMoment(.deletedAll)").count == 2)
        #expect(try body(of: "private func wipeThisWatch() {", in: model).contains("cardMoment(.deletedAll)"))
        #expect(!model.contains("clearCare()"))  // the idea's copy goes with the card (WristCardStore)
        #expect(try body(of: "private func startListening() {", in: model).contains("newTurnForCard(talkId)"))
        #expect(try body(of: "func sendTyped(_ draft: String, keeps: Bool = false) -> Bool {", in: model).contains("beginTypedTurn(UUID().uuidString)"))
        // a turn kept from before (watch-alone) is no turn begun now: its answer takes no card down
        #expect(try body(of: "private func beginTypedTurn(_ id: String, kept: Bool = false) {", in: model)
            .contains("if kept { lastCare = nil } else { newTurnForCard(talkId) }"))
        #expect(model.contains("real: !replyFallback && r.error.isEmpty && !replyText.isEmpty))"))
        let views = try CrisisLateWatchTests.source("AmikaWatch/Views/WatchViews.swift")
        #expect(views.components(separatedBy: "onClose: { model.closeCrisisCard() })").count == 5)  // Home twice, Talk twice: also in care-after's layout under way
    }
}
