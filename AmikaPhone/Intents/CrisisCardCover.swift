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

    /// The card owed (AppNavigator.crisisCard): until Done clears it, it is on screen or about to be.
    private var wanted: ShownCrisisCard?
    private var host: CardHost?
    /// Set only once the host is seen on screen (round 51-1), never on the present call alone.
    private(set) var shownId: UUID?
    private var retryPending = false
    private var retryDelay: Duration = .zero

    /// Puts `shown` on screen (nil takes the card away). With no scene in front (the app started in the background for
    /// an intent) it waits for the next call, made when the app comes to the front.
    func show(_ shown: ShownCrisisCard?) {
        wanted = shown
        reconcile()
    }

    /// Round 51-1: UIKit drops or undoes a presentation while the screen in front is still coming in, while a sheet or
    /// alert is on its way out, and when the app closes a sheet the card is over (it takes the card with it). So the
    /// card is never taken as shown on the present call: each pass looks at where the host really is, and while the card
    /// is owed and not on screen it tries again at the front's transition end, else on the next run loop turns (a short
    /// wait that grows to half a second and never gives up while the card is owed and the app is in front).
    private func reconcile() {
        guard let wanted else {
            if let host, host.presentingViewController != nil, !host.isBeingDismissed { host.dismiss(animated: true) }
            host = nil
            shownId = nil
            retryDelay = .zero
            return
        }
        if let host, host.presentingViewController != nil, !host.isBeingDismissed {
            guard !host.isBeingPresented, host.viewIfLoaded?.window != nil else { return retry(after: host) }
            if shownId != wanted.id { host.rootView = Self.view(wanted) }  // a newer card replaces the one up
            shownId = wanted.id  // confirmed on screen
            retryDelay = .zero
            return
        }
        shownId = nil
        guard let front = Self.front() else { return }  // no scene in front: shown when the app comes to the front
        guard !front.isBeingPresented, !front.isBeingDismissed, front.presentedViewController == nil,
              front.transitionCoordinator == nil else { return retry(after: front) }
        // The keyboard goes down first (round 49-5): nothing typed is lost, and the card's rows are not under it.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        let card = CardHost(rootView: Self.view(wanted))
        card.modalPresentationStyle = .fullScreen
        host = card
        front.present(card, animated: true) { [weak self] in self?.reconcile() }  // confirmed, or tried again
        if card.presentingViewController == nil { retry(after: nil) }  // refused at once
    }

    /// One more pass: at the end of `controller`'s transition when it has one, else after a short wait.
    private func retry(after controller: UIViewController?) {
        guard !retryPending else { return }
        retryPending = true
        if let coordinator = controller?.transitionCoordinator {
            coordinator.animate(alongsideTransition: nil) { _ in
                Task { @MainActor in CrisisCardCover.shared.retried() }
            }
            return
        }
        let delay = retryDelay
        retryDelay = min(retryDelay == .zero ? .milliseconds(20) : retryDelay * 2, .milliseconds(500))
        Task { @MainActor in
            try? await Task.sleep(for: delay)
            CrisisCardCover.shared.retried()
        }
    }

    private func retried() {
        retryPending = false
        reconcile()
    }

    /// The host left the screen. Done clears the card first, so a card still owed was taken by something else (the app
    /// closed the sheet under it): it comes back (round 51-1 c).
    fileprivate func hostLeft(_ left: CardHost) {
        guard left === host, wanted != nil else { return }
        retry(after: nil)
    }

    private static func view(_ shown: ShownCrisisCard) -> AnyView {
        AnyView(CrisisLinkSheet(card: shown.card) { AppNavigator.shared.showCrisis(nil) }.amikaTheme())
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

/// The card's controller: it tells the cover when it leaves the screen, whoever took it away.
final class CardHost: UIHostingController<AnyView> {
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        CrisisCardCover.shared.hostLeft(self)
    }
}

/// Keeps the cover in step with AppNavigator.crisisCard while the app's root is on screen. Every change goes through
/// AppNavigator.showCrisis, which tells the cover itself; this is a second way in, not the only one.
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
                AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
            }
        }
    }
}
