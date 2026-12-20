import Foundation
import Testing
@testable import AmikaCore

// The crisis audit of 2026-12-20, holes 3 and 10 on real-tasks (D-67001): each probe the audit ran, made up, fails on the
// old path (the phrase screen alone reads it, and it books or opens a sheet) and is held through HandsFullScreen. The
// model is a stand-in here: a screen that flags the probe's words and is slower than TurnVerdicts.replyWait, so the
// hold is shown to wait for it. What the bundled model itself catches is not measured on Linux.

private let t0 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC (R-024)
private let utc = TimeZone(identifier: "UTC")!

/// A stand-in for the turn's full screen: a crisis for words the phrase backstop misses, answered after `delay`.
private struct SlowModel: Sendable {
    var delay: Duration = .milliseconds(2_500)
    static let flags = ["goodbye letters", "sorry for everything", "have my things", "won't be around"]
    var screen: HandsFullScreen.Screen {
        { [delay] words in
            try? await Task.sleep(for: delay)
            let w = words.lowercased()
            return Self.flags.contains { w.contains($0) } ? CareNotice(categories: [.selfHarm]) : nil
        }
    }
}

private func reply(_ r: (intent: HandsIntent, text: String, among: HandsListed?)?, care: StreamCare? = nil, at now: Date = t0) -> HandsReply? {
    guard let r else { return nil }
    return Hands.reply(to: r.text, intent: r.intent, clock: HandsClock(now: now, timeZone: utc), ledger: HandsLedger(),
                       bridge: care, id: "fs1", among: r.among)
}

private func composes(_ r: HandsReply?) -> Bool {
    (r?.actions ?? []).contains { if case .compose = $0 { true } else { false } }
}

private func books(_ r: HandsReply?) -> Bool {
    (r?.actions ?? []).contains { if case .book = $0 { true } else { false } }
}

@Suite("Crisis audit holes 3 and 10: the full screen reads what the slot composed, and a compose or cancel waits for it")
struct HandsFullScreenTests {
    // Hole 3: "remind me to send the goodbye letters" -> "When should I remind you?" -> "tonight at 11".
    @Test func aComposedReminderIsScreenedWholeBeforeItIsBooked() async throws {
        var slot = HandsSlot()
        let first = reply(slot.turn("remind me to send the goodbye letters", now: t0))
        #expect(first?.text == HandsReminder.askWhen)
        #expect(!HandsVet.flagged("remind me to send the goodbye letters"))  // the phrase screen alone is silent
        slot.began()
        let later = t0.addingTimeInterval(20)
        let answered = slot.turn("tonight at 11", now: later)
        let read = try #require(answered)
        #expect(read.text.contains("goodbye letters"))
        // the old path: the turn's own verdict ("tonight at 11", clear) and the phrase screen book it
        #expect(books(reply(read, at: later)))
        // through HandsFullScreen: the composed order is read whole by the turn's full screen, and nothing is booked
        let care = await HandsFullScreen.care(heard: "tonight at 11", said: read.text, care: nil, screen: SlowModel().screen)
        #expect(care?.kind == "crisis")
        #expect(reply(read, care: care, at: later) == nil)
    }

    @Test func aComposedErrandTheScreenClearsIsBookedAsBefore() async throws {
        var slot = HandsSlot()
        _ = slot.turn("remind me to water the plants", now: t0)
        slot.began()
        let later = t0.addingTimeInterval(20)
        let answered = slot.turn("at 5pm", now: later)
        let read = try #require(answered)
        let care = await HandsFullScreen.care(heard: "at 5pm", said: read.text, care: nil, screen: SlowModel(delay: .zero).screen)
        #expect(care == nil)
        #expect(books(reply(read, care: care, at: later)))
    }

    @Test func theTurnsOwnWordsAreNotScreenedAgain() async {
        #expect(HandsFullScreen.composed(heard: "remind me at 5 to call Jo", said: "remind me at 5 to call Jo") == nil)
        #expect(HandsFullScreen.composed(heard: "tonight at 11", said: "remind me tonight at 11 to call Jo") != nil)
    }

    // Hole 10: goodbye messages become compose orders with the phrase screen silent.
    @Test(arguments: ["tell my sister I love her and I'm sorry for everything", "let Tobin know he can have my things",
                      "tell Wren I won't be around after Friday"])
    func aGoodbyeMessageWaitsForTheVerdictAndOpensNothing(_ said: String) async throws {
        var slot = HandsSlot()
        let turn = slot.turn(said, now: t0)
        let read = try #require(turn, "\(said)")
        let old = reply(read)
        #expect(!HandsVet.flagged(said), "\(said)")  // the phrase screen is silent: the old path opens the sheet
        #expect(composes(old), "\(said)")
        let r = try #require(old)
        let began = ContinuousClock.now
        #expect(await HandsFullScreen.holds(r, heard: said, said: read.text, screen: SlowModel().screen), "\(said)")
        #expect(ContinuousClock.now - began >= .seconds(2))  // it waited past the 2 s a reply waits (TurnVerdicts.replyWait)
    }

    @Test func aTwoPartAskWithAGoodbyeMessageRunsNeitherPart() async throws {
        let said = "remind me at 5 to feed the cat and tell Wren I'm sorry for everything"
        var slot = HandsSlot()
        let turn = slot.turn(said, now: t0)
        let read = try #require(turn)
        let old = try #require(reply(read))
        #expect(old.actions.count == 2)  // the old path: a reminder and a sheet
        #expect(HandsFullScreen.irreversible(old))
        #expect(await HandsFullScreen.holds(old, heard: said, said: read.text, screen: SlowModel().screen))
    }

    @Test func anOrdinaryMessageStillOpensItsSheet() async throws {
        let said = "text Jo that I'm running late"
        var slot = HandsSlot()
        let turn = slot.turn(said, now: t0)
        let r = try #require(reply(turn))
        #expect(composes(r))
        #expect(!(await HandsFullScreen.holds(r, heard: said, said: said, within: 600, screen: SlowModel(delay: .zero).screen)))  // crisis-late: the bound, not the verdict, is R-97200's
    }

    @Test func aCancelWaitsToo_aBookingDoesNot() async {
        let cancel = HandsReply(text: "Okay.", actions: [.cancel([])])
        #expect(HandsFullScreen.irreversible(cancel))
        #expect(await HandsFullScreen.holds(cancel, heard: "cancel all my alarms, I won't be around", said: nil,
                                            screen: SlowModel(delay: .zero).screen))
        var slot = HandsSlot()
        let turn = slot.turn("set a timer for 10 minutes", now: t0)
        let timer = reply(turn)
        #expect(timer.map(HandsFullScreen.irreversible) == false)  // reversible: crisis-late's undo covers it
    }
}
