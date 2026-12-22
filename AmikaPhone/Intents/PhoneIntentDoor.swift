// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// The app's side of the ways in (docs/briefs/ways-in.md): an intent's words to the one turn door, and a Talk asked
// from outside (a control, Siri, the Action Button, an amika://talk link) to the Talk button's own path.
import Foundation
import SwiftUI
import AmikaCore

@MainActor
enum PhoneIntentDoor {
    /// Set once at launch (AmikaPhoneApp.init): an intent run in the app's process uses the app's one model.
    static weak var model: PhoneModel?

    /// Review 52 (Delete All races): Delete All is running, or one the app was killed in has not finished. A pass that
    /// awaited (PhoneHands.rewritePending, PhoneLeaveTime.refresh) checks this after every await, books nothing more
    /// and takes back what it booked meanwhile.
    static var deleting: Bool { (model?.isWipingAll ?? false) || DeleteAll.Unfinished.pending(.standard) }

    /// Said when an intent runs before the app has made its model (not expected: init sets it first).
    static let notReady = "Amika is still starting. Open Amika, then ask again."

    static func run(_ kind: AmikaIntentKind, words: String?, list: String? = nil, when: String? = nil) async -> IntentAnswer {
        guard let model else { return IntentAnswer(spoken: notReady, open: .home, flagged: false) }
        return await IntentDoor.run(kind, words: words, list: list, when: when, door: { await model.intentTurn($0, freeWords: kind.freeWords) },
                                    card: { CrisisCard.forReply($0, settings: model.settings) },
                                    screen: { await model.intentScreen($0) },  // crisis-late: uncut, before any ask back
                                    flaggedDoor: { said, care in  // the lead: a flagged turn from the start, not waited for
                                        Task { _ = await model.intentTurn(said, carried: care) }
                                    })
    }

    /// An App Intent's whole perform() (ways-in take 4: AmikaCore SiriToolRun, tested there with no app): its values
    /// read again, one turn through the one door, the answer shown by AppNavigator (the tab, or the crisis card), the
    /// app brought to the front only when the answer asks (`IntentAnswer.foreground`: never on a flagged turn, reviewer
    /// round 38-2), and the spoken line, which makes no claim that it opened when the system did not allow it.
    static func perform(_ tool: SiriTool, foreground: () async throws -> Void) async -> IntentAnswer {
        let show: (AmikaLink, CareNotice?) -> Void = { AppNavigator.shared.open($0, care: $1) }
        guard let model else {
            let answer = IntentAnswer(spoken: notReady, open: .home, flagged: false)
            let opened = await SiriToolRun.open(answer, show: show) { try await front(foreground) }
            return IntentDoor.afterOpening(answer, opened: opened)
        }
        return await SiriToolRun.perform(tool, ledger: PhoneHands.shared.ledger.items,
                                         door: { await model.intentTurn($0, freeWords: tool.kind.freeWords) },
                                         card: { CrisisCard.forReply($0, settings: model.settings) },
                                         screen: { await model.intentScreen($0) },
                                         flaggedDoor: { said, care in  // the lead: a flagged turn from the start, not waited for
                                             Task { _ = await model.intentTurn(said, carried: care) }
                                         }, show: show, foreground: { try await front(foreground) })
    }

    /// The system's continueInForeground, logged when it does not bring the app.
    private static func front(_ foreground: () async throws -> Void) async throws {
        do { try await foreground() } catch {
            AmikaLog.app.info("intent: app not brought to the front")
            throw error
        }
    }

    /// A Talk asked from outside the app, taken once, when the app is in front: the Talk button's own path.
    /// Not before first run is finished (the request waits, and goes stale after TalkRequestMailbox.freshFor). A Talk
    /// asked while she is already listening keeps listening (reviewer round 38-7: the Talk button's tap would cancel).
    static func takeTalk() {
        guard let model, PhoneOnboarding.shared.firstRunDone, let defaults = PetStore.shared,
              TalkRequestMailbox(defaults: defaults).take() else { return }
        AppNavigator.shared.tab = .amika
        guard !model.streaming.recording else { return }
        model.phoneTalkTapped()
    }
}

#if DEBUG && targetEnvironment(simulator)
/// The Compile probe (AmikaCore IntentProbe; AmikaPhoneUITests WaysInUITests): `-AmikaUITestAsk <words>` runs Ask's
/// route, `-AmikaUITestIntent "<kind>|<words>|<extra>"` any intent's, once through the one door, a few seconds after
/// launch, and shows its summary and its snippet card. DEBUG simulator builds only.
@MainActor @Observable
final class IntentProbeRun {
    static let shared = IntentProbeRun()
    private(set) var result: String?
    private var started = false

    func startIfAsked() {
        guard !started, let run = IntentProbe.run(in: ProcessInfo.processInfo.arguments) else { return }
        started = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))  // the model and its door are set up at launch
            let answer = await PhoneIntentDoor.run(run.kind, words: run.words, list: run.list, when: run.when)
            ReminderIndex.refresh()
            result = IntentProbe.summary(answer)
        }
    }
}

struct IntentProbeLine: View {
    let probe = IntentProbeRun.shared
    var body: some View {
        if let result = probe.result {
            VStack(spacing: 4) {
                Text(result).font(.caption2).accessibilityIdentifier(IntentProbe.resultId)
                // The snippet card Siri would show for it (SiriSnippetCard), for the screenshot.
                SiriSnippetCard(title: "Siri", symbol: "sparkles", line: result.components(separatedBy: " spoken=").dropFirst().joined())
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}
#endif

// MARK: - The turn entry

extension PhoneModel {
    /// How long an intent waits for her line once the screen was clear. NOT MEASURED: how long Siri waits for an
    /// intent on a real iPhone.
    static let intentTurnWait: Duration = .seconds(25)

    /// Needs the turn door (TurnDoor.swift and PhoneModel.turn, phone-turn's), which the lead brings onto its branch.
    /// One turn through the iPhone's one door (`turn(text:pcm:source:onScreened:)`: the steps the Talk button and Send
    /// take), source `.intent`. The turn's crisis screen comes back as soon as it has run, before her mind answers; her
    /// line (this turn's own, by ChatLine.turnId) and its kind come after. IntentDoor waits for her line only on `clear`.
    /// nil when the door took no turn (it returned nil before any screen, as for a caller past its time): the intent
    /// says so once and never retries. The intent's cancellation reaches the turn's task.
    /// `carried` (crisis-late, the lead's ruling): the intent's own pre-check flagged these words: the turn is flagged
    /// from the start with that verdict (TurnDoor.Reports.beforeQueue, TurnVerdicts.carry).
    /// `freeWords` (inject-guard): Ask's or Tell's, any text a Shortcut may fill with someone else's (IntentWords): while
    /// it runs her hands do nothing that acts, and once it has ended nothing of it is learned as theirs. A flagged
    /// turn (`carried`) is the care rules' alone.
    func intentTurn(_ text: String, carried: CareNotice? = nil, freeWords: Bool = false) async -> IntentTurnStart? {
        guard let words = ChatQueue.clean(text) else { return nil }
        let box = IntentTurnBox()
        if freeWords { IntentWords.shared.begin() }
        let task = Task { @MainActor [weak self] in
            defer { if freeWords { IntentWords.shared.end() } }
            // onLate (review-53): the screen's own late verdict, as the trailing closure.
            let done = await self?.turn(text: words, pcm: nil, source: .intent, carried: carried, onScreened: { box.screened($0) }) {
                box.late($0)
            }
            if freeWords, let id = done?.line.turnId {
                await IntentWords.unlearn(id, store: PhoneHerMind.shared.memory(), learner: PhoneHerMind.shared.learner)
            }
            box.finished(done.map { IntentTurnLine(text: $0.line.text, care: $0.line.care, lineId: $0.line.turnId,
                                                   kept: $0.kind == .kept) })
        }
        let screened = await withTaskCancellationHandler { await box.firstScreen() } onCancel: { task.cancel() }
        guard let screened else { return nil }
        return IntentTurnStart(screen: screened, line: {
            let clock = ContinuousClock(), deadline = clock.now + Self.intentTurnWait
            while !box.done, clock.now < deadline, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            return box.line
        }, late: {
            // review-53: an unknown first screen waits for its late verdict (TurnDoor.lateWait at most); a turn that
            // closed with none coming says so at once (PhoneModel.turn tells `unknown`).
            let clock = ContinuousClock(), deadline = clock.now + .seconds(TurnDoor.lateWait)
            while !box.lateTold, clock.now < deadline, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            return box.lateResult
        })
    }
}

/// One intent turn's results as the door hands them over: its screen once, then its line. A turn that ended with no
/// screen told: `unknown` if it left a line, nil (no turn ran) if it left none.
@MainActor
final class IntentTurnBox {
    private var screen: TurnDoor.Screened?
    private var ended = false
    private var waiting: CheckedContinuation<TurnDoor.Screened?, Never>?
    private(set) var done = false
    private(set) var line: IntentTurnLine?
    private(set) var lateTold = false
    private(set) var lateResult: TurnDoor.Screened?

    /// The screen's late verdict after an `unknown`, or `unknown` when the turn closed with none coming.
    func late(_ result: TurnDoor.Screened) {
        guard !lateTold else { return }
        (lateTold, lateResult) = (true, result)
    }

    /// The first screen decides what the intent says. After `unknown` the door may tell once more (round 32: the screen
    /// finished late); the intent has already answered with the unscreened line, so nothing more is spoken: the app
    /// shows the turn, and a card if it flagged, in Chat.
    func screened(_ result: TurnDoor.Screened) {
        guard screen == nil, !ended else { return }  // the first tell only
        screen = result
        waiting?.resume(returning: result)
        waiting = nil
    }

    func finished(_ line: IntentTurnLine?) {
        self.line = line
        done = true
        if screen == nil, line != nil { screened(.unknown) }  // a turn that never reported its screen: not clear
        ended = true
        waiting?.resume(returning: screen)  // nil: the door took no turn
        waiting = nil
    }

    func firstScreen() async -> TurnDoor.Screened? {
        if screen != nil || ended { return screen }
        return await withCheckedContinuation { waiting = $0 }
    }
}
