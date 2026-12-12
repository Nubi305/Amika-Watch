// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// The crisis card, over everything (ways-in, reviewer rounds 42-3, 43-3, 49-5). The app's sheets hang off many views
// (the memory sheets on the root, Settings' and Journal's own); a second sheet from the root waits until the one already
// up closes, so amika://crisis could show its card only after that. The card is presented full screen from the screen
// in front, whatever it is (a sheet, first run, the tabs), so it is on screen at once; Done dismisses it and only it,
// and what was under it is as it was. (Round 43-3's first try, a window of its own above the app's,
// showed the card, but once it closed the test found no sheet under it: Compile 47768291697.) It shows AppNavigator.crisisCard: a link, a flagged intent turn's verdict, or a
// flagged turn the door dropped. Over the keyboard and with VoiceOver: WaysInUITests measures what the simulator
// shows; over a system alert: not measured (docs/KNOWN_ISSUES.md).
import SwiftUI
import UIKit
import AmikaCore

@MainActor
final class CrisisCardCover {
    static let shared = CrisisCardCover()

    private weak var shownController: UIViewController?
    private var shownId: UUID?

    /// Puts `shown` on screen (nil takes the card away). With no scene in front yet (the app started in the background
    /// for an intent) it shows on the next call, made when the app comes to the front.
    func show(_ shown: ShownCrisisCard?) {
        guard let shown else { return hide() }
        if let current = shownController, current.presentingViewController != nil, !current.isBeingDismissed {
            guard shown.id != shownId else { return }
            (current as? UIHostingController<AnyView>)?.rootView = Self.view(shown)  // a newer card replaces it
            shownId = shown.id
            return
        }
        guard let top = Self.front() else { return }
        // The keyboard goes down first (round 49-5): nothing typed is lost, and the card's rows are not under it.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        let host = UIHostingController(rootView: Self.view(shown))
        host.modalPresentationStyle = .fullScreen
        top.present(host, animated: true)
        shownController = host
        shownId = shown.id
    }

    func hide() {
        if let current = shownController, current.presentingViewController != nil { current.dismiss(animated: true) }
        shownController = nil
        shownId = nil
    }

    private static func view(_ shown: ShownCrisisCard) -> AnyView {
        AnyView(CrisisLinkSheet(card: shown.card) { AppNavigator.shared.crisisCard = nil }.amikaTheme())
    }

    /// The screen in front: the key window's last presented controller that is not on its way out.
    private static func front() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive })
                ?? scenes.first(where: { $0.activationState == .foregroundInactive }),
              var top = (scene.keyWindow ?? scene.windows.first)?.rootViewController else { return nil }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }
}

/// Keeps the cover in step with AppNavigator.crisisCard while the app's root is on screen (a view's body follows the
/// navigator's changes).
struct CrisisCardPresenter: ViewModifier {
    func body(content: Content) -> some View {
        content.onChange(of: AppNavigator.shared.crisisCard?.id, initial: true) {
            CrisisCardCover.shared.show(AppNavigator.shared.crisisCard)
        }
    }
}

/// Round 42-3: the door's global hook (PhoneModel.onScreened) feeds the card. A flagged turn the door dropped before
/// its card showed beside her line (Send's queue full, Delete All while it waited) gets the card on the cover; one
/// still held, or with its card in Chat, does not (AmikaCore CrisisSheetRule). A listener set before is kept and
/// called first.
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
