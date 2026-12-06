// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// The app's side of the ways in (docs/briefs/ways-in.md): an intent's words to the one turn door, and a Talk asked
// from outside (a control, Siri, the Action Button, an amika://talk link) to the Talk button's own path.
import Foundation
import AmikaCore

@MainActor
enum PhoneIntentDoor {
    /// Set once at launch (AmikaPhoneApp.init): an intent run in the app's process uses the app's one model.
    static weak var model: PhoneModel?

    /// Said when an intent runs before the app has made its model (not expected: init sets it first).
    static let notReady = "Amika is still starting. Open Amika, then ask again."

    static func run(_ kind: AmikaIntentKind, words: String?) async -> IntentAnswer {
        guard let model else { return IntentAnswer(spoken: notReady, open: .home, flagged: false) }
        return await IntentDoor.run(kind, words: words, door: { await model.intentTurn($0) },
                                    card: { CrisisCard.forReply($0, settings: model.settings) })
    }

    /// A flagged turn (or no line back) opens the app where the answer says. `foreground` is the intent's
    /// continueInForeground; if the system does not allow it, the spoken answer still stands.
    static func openIfNeeded(_ answer: IntentAnswer, foreground: () async throws -> Void) async throws {
        guard let link = answer.open else { return }
        AppNavigator.shared.open(link)  // the tab is chosen first, so the app comes up on it
        do { try await foreground() } catch { AmikaLog.app.info("intent: app not brought to the front") }
    }

    /// A Talk asked from outside the app, taken once, when the app is in front: the Talk button's own path.
    static func takeTalk() {
        guard let model, let defaults = PetStore.shared, TalkRequestMailbox(defaults: defaults).take() else { return }
        AppNavigator.shared.tab = .amika
        model.phoneTalkTapped()
    }
}

// MARK: - The turn entry

extension PhoneModel {
    /// How long an intent waits for her line. NOT MEASURED: how long Siri waits for an intent on a real iPhone.
    static let intentTurnWait: Duration = .seconds(25)

    /// One typed turn from an intent, through the composer's Send (sendTyped, the one door Send and the Talk button
    /// share: phoneTurns). The person's draft is put back after. Her first line after this turn's own line is the reply,
    /// with the turn's crisis verdict on it (ChatLine.care).
    /// Asked of phone-turn: a public entry that returns this turn's line; this calls Send until it lands.
    func intentTurn(_ text: String) async -> IntentTurnReply? {
        guard let words = ChatQueue.clean(text) else { return nil }
        let draft = streaming.input
        let before = chat.map(\.id)
        streaming.input = words
        sendTyped()
        streaming.input = draft
        let clock = ContinuousClock(), deadline = clock.now + Self.intentTurnWait
        while clock.now < deadline {
            let seen = Set(before)
            let newer = chat.filter { !seen.contains($0.id) }
            if let mine = newer.firstIndex(where: { !$0.fromAmika && $0.text == words }),
               let hers = newer[newer.index(after: mine)...].first(where: \.fromAmika) {
                return IntentTurnReply(text: hers.text, care: hers.care, lineId: hers.id.uuidString)
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }
}
