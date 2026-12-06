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

    /// INTERIM, not for the freeze: phone-turn is building the public entry (`turn(text:pcm:source:)`) that gives the
    /// turn's own verdict first and this turn's own line after, with whether it was kept as a plain turn. Until then:
    /// the verdict from the turn screen (turnVerdict, the screen every turn asks), then Send (sendTyped, the one door
    /// Send and the Talk button share: phoneTurns) and her first line after this turn's own line in Chat. `kept` is
    /// false here (Chat can't tell), so Tell says her line, never "Got it.".
    func intentTurn(_ text: String) async -> IntentTurnStart? {
        guard let words = ChatQueue.clean(text) else { return nil }
        let verdict = await turnVerdict("intent-" + UUID().uuidString, words)
        let draft = streaming.input
        let before = Set(chat.map(\.id))
        streaming.input = words
        sendTyped()
        streaming.input = draft
        return IntentTurnStart(verdict: verdict) { [weak self] in
            let clock = ContinuousClock(), deadline = clock.now + Self.intentTurnWait
            while clock.now < deadline {
                guard let self else { return nil }
                let newer = self.chat.filter { !before.contains($0.id) }
                if let mine = newer.firstIndex(where: { !$0.fromAmika && $0.text == words }),
                   let hers = newer[newer.index(after: mine)...].first(where: \.fromAmika) {
                    return IntentTurnLine(text: hers.text, care: hers.care, lineId: hers.id.uuidString, kept: false)
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
            return nil
        }
    }
}
