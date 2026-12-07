// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// The crisis card, over everything (ways-in, reviewer rounds 42-3 and 43-3). The app's sheets hang off many views (the
// memory sheets on the root, Settings' and Journal's own); a second sheet from the root waits until the one already up
// closes, so amika://crisis could show its card only after that. Here the card gets a window of its own, above the
// app's window and its sheets and alerts, and is on screen at once; Done closes it and leaves what was under it as it
// was. It shows AppNavigator.crisisCard: a link, a flagged intent turn's verdict, or a flagged turn the door dropped.
import SwiftUI
import UIKit
import AmikaCore

@MainActor
final class CrisisCardWindow {
    static let shared = CrisisCardWindow()

    private var window: UIWindow?
    private var shownId: UUID?
    private weak var keyBefore: UIWindow?

    /// Puts `shown` on screen (or takes the card away for nil). With no scene yet (the app started in the background
    /// for an intent), it shows on the next call, made when the app comes to the front.
    func show(_ shown: ShownCrisisCard?) {
        guard let shown else { return hide() }
        guard shown.id != shownId || window == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        let host = UIHostingController(rootView: CrisisLinkSheet(card: shown.card) {
            AppNavigator.shared.crisisCard = nil
            CrisisCardWindow.shared.hide()
        }.amikaTheme())
        let cover = window ?? UIWindow(windowScene: scene)
        if window == nil { keyBefore = scene.keyWindow }
        cover.windowLevel = .alert + 1  // above the app's sheets and its alerts
        cover.rootViewController = host
        cover.makeKeyAndVisible()  // VoiceOver moves to the card
        window = cover
        shownId = shown.id
    }

    func hide() {
        guard let window else { return }
        window.isHidden = true
        self.window = nil
        shownId = nil
        keyBefore?.makeKey()
    }
}

/// Keeps the card's window in step with AppNavigator.crisisCard while the app's root is on screen (a view's body
/// follows the navigator's changes).
struct CrisisCardPresenter: ViewModifier {
    func body(content: Content) -> some View {
        content.onChange(of: AppNavigator.shared.crisisCard?.id, initial: true) {
            CrisisCardWindow.shared.show(AppNavigator.shared.crisisCard)
        }
    }
}

/// Round 42-3: the door's global hook (PhoneModel.onScreened) feeds the card. A flagged turn the door dropped before
/// its card showed anywhere (Send's queue full, Delete All while it waited) gets the card as the sheet; one still held
/// or with its card on screen does not (AmikaCore CrisisSheetRule). Any listener set before is kept and called first.
@MainActor
enum CrisisCardHook {
    static func listen(to model: PhoneModel) {
        let before = model.onScreened
        model.onScreened = { [weak model] id, source, screened in
            before?(id, source, screened)
            guard screened.flagged, source != .intent, let model else { return }
            // One step later: a turn the door drops is closed right after its tell (TurnDoor.Reports.dropped).
            Task { @MainActor in
                let state = model.crisisCardState(turn: id)
                guard let care = CrisisSheetRule.sheet(for: screened, source: source, turnOpen: state.turnOpen,
                                                       cardShown: state.cardShown),
                      let card = CrisisCard.forReply(care, settings: model.settings) else { return }
                AppNavigator.shared.crisisCard = ShownCrisisCard(card: card)
            }
        }
    }
}
