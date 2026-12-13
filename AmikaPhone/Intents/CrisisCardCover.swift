// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// The crisis card, over everything (ways-in, reviewer rounds 42-3, 43-3, 49-5, 51-1). The card has a window of its
// own above the app's (an alert's level and one more), whose root is the card itself: nothing is presented, so none of
// UIKit's presentation rules can drop it, undo it or take it with something else. Compile 49023911059 measured the
// other way, the card presented full screen from the screen in front: Done took the import sheet under it away too,
// and when the app replaced that sheet the card went with it and never came back. The app's windows, sheets and first
// run stay as they are under it; Done hides the window alone. It shows AppNavigator.crisisCard (set through
// showCrisis only): a link, a flagged intent turn's verdict, or a flagged turn the door dropped. Over the keyboard:
// it goes down first; WaysInUITests measures that, a sheet coming in and going, and Apple's audit. A window the scene
// shows while the card is up is hidden from accessibility too and given back at Done (reviewer round 57-3). Over a
// system alert and with VoiceOver speaking: not measured (docs/KNOWN_ISSUES.md).
import SwiftUI
import UIKit
import AmikaCore

@MainActor
final class CrisisCardCover {
    static let shared = CrisisCardCover()

    /// The card owed (AppNavigator.crisisCard): until Done clears it, it is on screen, or will be the moment the app
    /// has a scene in front.
    private var wanted: ShownCrisisCard?
    private var window: UIWindow?
    private weak var keyBefore: UIWindow?
    /// The scene's other windows, hidden from VoiceOver while the card is up (round 54-1): nothing under it is reachable.
    private var quieted: [UIWindow] = []
    /// While the card is up, a window the scene shows after it (reviewer round 57-3) is hidden too; nil once it is gone.
    private var watch: WindowWatch?
    /// Set only once the card's window is seen on screen (round 51-1), never on the call alone.
    private(set) var shownId: UUID?

    /// Puts `shown` on screen (nil takes the card away). With no scene yet (the app started in the background for an
    /// intent) it waits for the next call, made when the app comes to the front.
    func show(_ shown: ShownCrisisCard?) {
        wanted = shown
        reconcile()
    }

    private func reconcile() {
        guard let wanted else {
            if let window {
                window.isHidden = true
                self.window = nil
                watch = nil  // no more windows to hide
                for other in quieted { other.accessibilityElementsHidden = false }
                quieted = []
                keyBefore?.makeKey()  // the app's own window is key again; the keyboard can come back in its field
                UIAccessibility.post(notification: .screenChanged, argument: nil)  // VoiceOver back in the app
            }
            shownId = nil
            return
        }
        guard let scene = Self.scene() else { shownId = nil; return }  // no scene: shown when the app comes to the front
        if let window, window.windowScene === scene, !window.isHidden {
            if shownId != wanted.id { window.rootViewController = Self.host(wanted) }  // a newer card replaces it
        } else {
            // The keyboard goes down first (round 49-5): nothing typed is lost, and the card's rows are not under it.
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            if window == nil { keyBefore = scene.keyWindow }
            let cover = UIWindow(windowScene: scene)
            cover.windowLevel = .alert + 1  // above the app's window, its sheets and its alerts
            cover.rootViewController = Self.host(wanted)
            window?.isHidden = true
            window = cover
            for other in scene.windows where other !== cover { quiet(other) }
            if watch == nil { watch = WindowWatch { CrisisCardCover.shared.quiet($0) } }
            cover.makeKeyAndVisible()  // VoiceOver moves to the card
        }
        shownId = window.map { !$0.isHidden && $0.windowScene != nil } == true ? wanted.id : nil  // seen on screen
    }

    /// Hides `other` from VoiceOver while the card is up and keeps it to give back at Done: a window of the card's
    /// scene that is not the card's own and not hidden already (by the app, or by an earlier call).
    private func quiet(_ other: UIWindow) {
        guard let window, other !== window, other.windowScene === window.windowScene,
              !other.accessibilityElementsHidden else { return }
        other.accessibilityElementsHidden = true
        quieted.append(other)
    }

    private static func host(_ shown: ShownCrisisCard) -> UIViewController {
        let host = UIHostingController(rootView: CrisisLinkSheet(card: shown.card) { AppNavigator.shared.showCrisis(nil) }
            .amikaTheme())
        host.view.accessibilityViewIsModal = true  // VoiceOver reads the card alone, not the app under it
        return host
    }

    /// The scene in front, or one coming to the front.
    private static func scene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first { $0.activationState == .foregroundInactive }
    }
}

/// Tells the cover of each window that becomes visible while the card is up (UIWindow.didBecomeVisibleNotification,
/// posted on the main thread). Released at Done; a selector observer goes with its object.
@MainActor
private final class WindowWatch: NSObject {
    private let seen: @MainActor (UIWindow) -> Void

    init(seen: @escaping @MainActor (UIWindow) -> Void) {
        self.seen = seen
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(visible(_:)),
                                               name: UIWindow.didBecomeVisibleNotification, object: nil)
    }

    @objc private func visible(_ note: Notification) {
        if let window = note.object as? UIWindow { seen(window) }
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
