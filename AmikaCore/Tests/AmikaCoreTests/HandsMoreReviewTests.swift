import Foundation
import Testing
@testable import AmikaCore

// The lead's review of hands-more 5-6, SHOULDs: a shortcut is held in a care episode (a shortcut can run anything),
// and an App Intent's turn never creates an ask-first hold. Made-up names; a fixed clock (R-024). They/them (R-2201).

private let utc = TimeZone(identifier: "UTC")!
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)  // 2027-01-15 08:00 UTC

private func say(_ text: String, careEpisode: Bool) -> HandsReply? {
    guard let intent = Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: HandsClock(now: t0, timeZone: utc), ledger: HandsLedger(),
                       careEpisode: careEpisode, id: "m1")
}

@Suite("hands-more review: shortcuts in a care episode, App Intent turns hold nothing")
struct HandsMoreReviewTests {
    @Test func aShortcutIsHeldInACareEpisode() throws {
        let held = try #require(say("run my Morning shortcut", careEpisode: true))
        #expect(held.actions.isEmpty && held.careHeld && held.text == HandsVet.shortcutHeldLine)
        #expect(held.text.hasSuffix(CrisisCard.line))
        #expect(HandsVet.episodeHeld(intent: .shortcuts, careEpisode: true))
        let ordinary = try #require(say("run my Morning shortcut", careEpisode: false))
        #expect(ordinary.actions == [.shortcut(ShortcutOrder(name: "Morning"))] && !ordinary.careHeld)
    }

    /// Held for ask first before the episode, answered yes during it: nothing runs.
    @Test func aHeldShortcutsYesInAnEpisodeRunsNothing() throws {
        let reply = try #require(say("run my Morning shortcut", careEpisode: false))
        var held = AgentHeld()
        held.hold(reply, now: t0)
        let yes = try #require(held.answer("yes", now: t0.addingTimeInterval(5)).reply)
        let got = try #require(AgentHands.episodeHeld(yes, careEpisode: true))
        #expect(got.actions.isEmpty && got.careHeld && got.text == HandsVet.shortcutHeldLine)
        #expect(AgentHands.episodeHeld(yes, careEpisode: false) == nil)
        // a reminder held for ask first is not the episode's to hold
        let reminder = try #require(say("remind me to water the made-up fern at 4pm", careEpisode: false))
        #expect(AgentHands.episodeHeld(reminder, careEpisode: true) == nil)
    }

    @Test func anAppIntentsTurnLeavesNoHold() throws {
        let reply = try #require(say("run my Morning shortcut", careEpisode: false))
        let theirs = AgentHands.gate(reply, intent: .shortcuts, policy: AgentPolicy())
        #expect(theirs.held == reply)
        let intent = AgentHands.gate(reply, intent: .shortcuts, policy: AgentPolicy(), notTheirs: true)
        #expect(intent.held == nil && intent.now.actions.isEmpty && intent.now.text == AgentHands.askInAmikaLine)
        // off is still off; run still runs
        let off = AgentPolicy(settings: ["shortcuts.run": AgentPolicy.off])
        #expect(AgentHands.gate(reply, intent: .shortcuts, policy: off, notTheirs: true).now.text == AgentPolicy.offReply)
        let run = AgentPolicy(settings: ["shortcuts.run": AgentPolicy.on])
        #expect(AgentHands.gate(reply, intent: .shortcuts, policy: run, notTheirs: true).now == reply)
    }

    /// The app's order, read from source: an intent's turn passes notTheirs to the gate, and a calendar read on one is
    /// not held either; the episode check runs before a held reply acts.
    @Test func theAppPassesTheIntentTurnToTheGate() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let src = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(src.contains("notTheirs: notTheirsTurn)"))
        let intentLine = try #require(src.range(of: "if notTheirsTurn { return AgentHands.askInAmikaLine }"))
        let holdRead = try #require(src.range(of: "agentHeld.holdRead(text, now: Date())"))
        #expect(intentLine.lowerBound < holdRead.lowerBound)
        let episode = try #require(src.range(of: "AgentHands.episodeHeld(reply, careEpisode:"))
        let acts = try #require(src.range(of: "return finish(acted, reply, intent: nil, turnId: turnId)"))  // crisis-late: acted, then the late-flag check
        #expect(episode.lowerBound < acts.lowerBound)
    }

    /// The Share extension never decodes the whole photo: ImageIO's thumbnail at photoSide (2048 px), read from source.
    @Test func theShareExtensionMakesAThumbnailNotAFullDecode() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let src = try String(contentsOf: root.appendingPathComponent("AmikaShare/ShareViewController.swift"), encoding: .utf8)
        #expect(src.contains("CGImageSourceCreateThumbnailAtIndex(") && src.contains("kCGImageSourceThumbnailMaxPixelSize: Int(photoSide)"))
        #expect(src.contains("static let photoSide: CGFloat = 2048"))
        #expect(!src.contains("UIImage(data:") && !src.contains("UIGraphicsImageRenderer"))
    }

    /// The re-review of c61a7a5: an App Intent's reply never leaves a read-back, a confirm or a "which one?" waiting
    /// for the next bare "yes"; a reply that leaves nothing waiting goes as it is.
    @Test func anAppIntentsReplyLeavesNothingWaiting() throws {
        let add = try #require(say("add lunch with Sam to my calendar tomorrow at noon", careEpisode: false))
        #expect(add.proposes != nil, "a calendar add is read back for their yes")
        let got = try #require(AgentHands.intentWaitsForNothing(add))
        #expect(got.text == AgentHands.askInAmikaLine && got.actions.isEmpty && got.proposes == nil)
        var asks = HandsReply(text: "Which one should I cancel?")
        asks.asksWhich = .reminder
        #expect(AgentHands.intentWaitsForNothing(asks)?.text == AgentHands.askInAmikaLine)
        let timer = try #require(say("set a timer for 5 minutes", careEpisode: false))
        #expect(AgentHands.intentWaitsForNothing(timer) == nil)
    }

    /// The app, read from source: an intent's turn is marked at entry (so Lite's path knows it too), answers nothing
    /// that waits, and leaves nothing waiting.
    @Test func theAppMarksAnIntentsTurnAtEntry() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let entry = try #require(model.range(of: "if source == .intent { PhoneHands.shared.notTheirs.insert(id) }"))
        // phoneTurn marks it, then runs its steps (answerOnIPhone, and Lite's liteText -> PhoneHands.line)
        let turn = try #require(model.range(of: "private func phoneTurn(text: String?, pcm: Data?, id: String"))
        let steps = try #require(model.range(of: "phoneTurnSteps(text: text, pcm: pcm, id: id)", range: entry.upperBound..<model.endIndex))
        #expect(turn.lowerBound < entry.lowerBound && entry.lowerBound < steps.lowerBound)
        #expect(model.contains("defer { intentTurns[id] = nil; PhoneHands.shared.notTheirs.remove(id) }"))
        let hands = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(hands.contains("let waited = notTheirsTurn ? nil : after.reply(to: text"))
        #expect(hands.contains("if notTheirsTurn, let nothing = AgentHands.intentWaitsForNothing(reply) { reply = nothing }"))
    }
}
