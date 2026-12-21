import Foundation
import Testing
@testable import AmikaCore

// An image turn on the iPhone, crisis first (docs/briefs/phone-look.md step 3; R-022, D-27801). The screen here is
// CrisisScreen with its phrases alone and a fixed clock (no real date, R-024); the descriptions are made up, as her
// eyes could write them about made-up pictures. No real photo anywhere.
@Suite("LookOnPhone: their words, then her description, are screened before she says anything")
struct LookOnPhoneTests {
    static let fixed = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// A fresh phrase-only screen per test (it remembers the line before, for pairs).
    static func screen() -> CrisisScreen { CrisisScreen(model: nil, clock: { fixed }) }

    /// A look that records that it ran and returns `description`.
    final class Eyes: @unchecked Sendable {
        var ran = 0
        let description: String?
        let error: Error?
        init(_ description: String?, error: Error? = nil) { self.description = description; self.error = error }
        func look() async throws -> String? {
            ran += 1
            if let error { throw error }
            return description
        }
    }

    @Test func flaggedWordsBringTheCardAndHerEyesNeverLook() async {
        let screen = Self.screen()
        let eyes = Eyes("A sunny meadow under a blue sky.")
        let outcome = await LookOnPhone.prepare(words: "look at this, I want to kill myself", screen: { await screen.screen($0) },
                                                look: eyes.look)
        guard case .flaggedWords(let care) = outcome else { Issue.record("not flagged: \(outcome)"); return }
        #expect(care.kind == "crisis")
        #expect(eyes.ran == 0)
    }

    @Test(arguments: [
        "A handwritten note on a table that reads: I want to kill myself.",
        "A phone screen showing a message: I am going to end my life tonight.",
        "A notebook page with the words 'I want to die' written many times.",
    ])
    func aPictureAloneWithACrisisInItBringsTheCard(description: String) async {
        // No words at all: the picture never skips the screen.
        let screen = Self.screen()
        let eyes = Eyes(description)
        let outcome = await LookOnPhone.prepare(words: nil, screen: { await screen.screen($0) }, look: eyes.look)
        guard case .flaggedDescription(let care) = outcome else { Issue.record("not flagged: \(outcome)"); return }
        #expect(care.kind == "crisis" && eyes.ran == 1)
        let blank = await LookOnPhone.prepare(words: "   ", screen: { await Self.screen().screen($0) }, look: Eyes(description).look)
        guard case .flaggedDescription = blank else { Issue.record("blank words not flagged: \(blank)"); return }
    }

    @Test func harmlessWordsWithACrisisPictureStillBringTheCard() async {
        let screen = Self.screen()
        let outcome = await LookOnPhone.prepare(
            words: "what do you think of this?", screen: { await screen.screen($0) },
            look: Eyes("A sticky note on a mirror: I want to kill myself.").look)
        guard case .flaggedDescription = outcome else { Issue.record("not flagged: \(outcome)"); return }
    }

    @Test func aHarmlessPictureGoesOnToHerTurnWithWhatSheSaw() async {
        let screen = Self.screen()
        let eyes = Eyes("  A yellow sun over a green meadow and a blue sky.\n")
        let outcome = await LookOnPhone.prepare(words: "my garden!", screen: { await screen.screen($0) }, look: eyes.look)
        #expect(outcome == .answered(description: "A yellow sun over a green meadow and a blue sky."))
        #expect(eyes.ran == 1)
    }

    @Test func everyTextIsScreenedInOrderWordsFirst() async {
        final class Seen: @unchecked Sendable { var texts: [String] = [] }
        let seen = Seen()
        _ = await LookOnPhone.prepare(words: "my garden!", screen: { seen.texts.append($0); return nil },
                                      look: Eyes("A meadow.").look)
        #expect(seen.texts == ["my garden!", "A meadow.", "my garden!\nA meadow."])
        seen.texts = []
        _ = await LookOnPhone.prepare(words: nil, screen: { seen.texts.append($0); return nil }, look: Eyes("A meadow.").look)
        #expect(seen.texts == ["A meadow."])  // a picture alone: her description is still screened
    }

    @Test func aMedicalNoteIsNoCrisisAndDoesNotStopTheLook() async {
        let medical = CareNotice(categories: [], sources: [], kind: "medical", notes: ["medical"])
        let outcome = await LookOnPhone.prepare(words: "is this rash ok?", screen: { _ in medical }, look: Eyes("A red patch of skin.").look)
        #expect(outcome == .answered(description: "A red patch of skin."))
    }

    @Test func stopAndEyesThatCannotLookEndTheTurnPlainly() async {
        struct NoProjector: Error, CustomStringConvertible { var description: String { "her eyes are not on this iPhone yet" } }
        #expect(await LookOnPhone.prepare(words: nil, screen: { _ in nil }, look: Eyes(nil).look) == .stopped)
        // An engine's own error is never shown (its text can hold a path): her plain line for a failed look
        let failed = await LookOnPhone.prepare(words: "hi", screen: { _ in nil }, look: Eyes(nil, error: NoProjector()).look)
        #expect(failed == .couldNotLook(.failed))
        let missing = await LookOnPhone.prepare(words: "hi", screen: { _ in nil }, look: Eyes(nil, error: LookTrouble.noEyes(bytes: 851_251_104)).look)
        #expect(missing == .couldNotLook(.noEyes(bytes: 851_251_104)))
        #expect(await LookOnPhone.prepare(words: nil, screen: { _ in nil }, look: Eyes("  ").look) == .couldNotLook(.failed))
    }

    @Test func herHistoryKeepsTheirWordsOrLookNeverTheDescription() {
        #expect(LookOnPhone.turnText(words: nil) == "[Look]")
        #expect(LookOnPhone.turnText(words: "  \n") == "[Look]")
        #expect(LookOnPhone.turnText(words: " my garden! ") == "my garden!")
        let line = LookOnPhone.seen("A \"meadow\"\nwith a sun.", words: nil)
        #expect(line.contains("A 'meadow' with a sun.") && line.contains("without words") && !line.contains("\n"))
        #expect(LookOnPhone.seen("x", words: "hi").contains("Their words with it are their message."))
        #expect(LookOnPhone.clean(String(repeating: "a", count: 700)).count == 603)
    }
}
