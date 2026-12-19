// D-422's class rule for the transfer verbs (the lead, after fable-review round 10): send, forward, reply, respond,
// write to and write back take a turn for mail only when the clause names a thing of mail, a recipient after "to" or an
// address, or the object is "this", "that" or "it" right after a turn about mail. Every sentence is made up.
import Foundation
import Testing
@testable import AmikaCore

@Suite struct MacNeedTransferVerbTests {
    @Test(arguments: ["Would you send me away too", "Could you send me to sleep with a story", "Please send me some good vibes",
                      "Can you forward me some of your courage", "Would you respond to that with a hug",
                      "Please send it", "Could you forward that"])
    func aTransferVerbWithNoMailIsTalk(_ words: String) {
        #expect(MacNeed.of(words) == nil, "\(words)")
    }

    @Test(arguments: ["Please forward the receipt to my accountant", "Could you send the photos to Dana",
                      "Reply to my landlord and say the rent is coming", "Send the flight details to jamie@example.com",
                      "Would you send my dad a message that I landed", "Can you write back to Priya for me",
                      "Forward the invite to the team"])
    func aTransferVerbWithMailIsMail(_ words: String) {
        #expect(MacNeed.of(words) == .mail, "\(words)")
    }

    @Test(arguments: ["Send it", "Forward that to him", "Please reply to this", "Could you send this"])
    func thisThatOrItAfterATurnAboutMailIsMail(_ words: String) {
        #expect(MacNeed.of(words, afterMail: true) == .mail, "\(words)")
    }

    @Test func thisThatOrItWithNoMailBeforeIsTalk() {
        #expect(MacNeed.of("Send it", afterMail: false) == nil)
        #expect(MacNeed.of("Please respond to this", afterMail: false) == nil)
    }

    @Test func aMailTurnCarriesOnOnlyInsideItsWindow() {
        var turns = MailTurnMemory()
        #expect(!turns.afterMail(now: 100))
        turns.saw(.mail, at: 100)
        #expect(turns.afterMail(now: 100 + MailTurnMemory.window - 1))
        #expect(!turns.afterMail(now: 100 + MailTurnMemory.window + 1))
        turns.saw(nil, at: 200)
        #expect(!turns.afterMail(now: 201), "a turn about something else ends it")
        turns.saw(.mail, at: 300)
        turns.wipe()
        #expect(!turns.afterMail(now: 301), "Delete All forgets it")
    }
}

@Suite struct MailTurnMemoryWiring {
    @Test func thePhoneBrainReadsAndForgetsTheMailTurn() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let brain = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneBrain.swift"), encoding: .utf8)
        #expect(brain.contains("MacNeed.of($0, afterMail: mailTurns.afterMail(now: Date().timeIntervalSince1970), policy: PhoneSoul.policy())"))
        #expect(brain.contains("need: need(text)"))
        #expect(!brain.contains("text.flatMap(MacNeed.of)"), "every need goes through the mail-turn memory")
        let wipe = try #require(brain.range(of: "func wipe(settingToo: Bool = false) {"))
        #expect(brain[wipe.upperBound...].contains("mailTurns.wipe()"), "Delete All forgets the mail turn")
    }
}
