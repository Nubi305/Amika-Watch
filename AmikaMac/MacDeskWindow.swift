// Amika "on the desk" (docs/briefs/desk-life.md): a transparent borderless window with her whole figure in it. She
// lives on the screen: desk life (DeskLife in AmikaCore, driven by MacDeskLife) decides where the window goes, which
// clip plays and where she looks. Click her to talk, double-click for the full window, drag to move her, right-click
// for the menu. She steps aside in full-screen apps.
import AppKit
import SwiftUI
import AmikaCore

/// Borderless panels refuse the keyboard by default; this one accepts it so its buttons work with Full Keyboard Access.
final class MacDeskPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class MacDeskController: NSObject, NSWindowDelegate {
    private let model: MacModel
    private let defaults: UserDefaults
    private let panel: MacDeskPanel
    let life: MacDeskLife

    init(model: MacModel, defaults: UserDefaults = .standard) {
        self.model = model
        self.defaults = defaults
        life = MacDeskLife(model: model, defaults: defaults)
        panel = MacDeskPanel(contentRect: NSRect(x: 0, y: 0, width: DeskLayout.defaultSize.width, height: DeskLayout.defaultSize.height),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 60, height: 100)
        // On every desktop, but not over another app's full-screen space (no .fullScreenAuxiliary): a film, a
        // presentation or a game is left alone, and she is back when the user leaves full screen.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        // Never in a screenshot, a recording or a shared screen (her bubbles name who wrote). UI tests keep her in
        // their screenshots.
        if !model.isUITest { panel.sharingType = .none }
        panel.title = "Amika on the desk"
        panel.identifier = NSUserInterfaceItemIdentifier("amikaDesk")
        panel.setAccessibilityIdentifier("amikaDesk")
        let hosting = NSHostingController(rootView: MacDeskView(model: model, life: life, controller: self).amikaTheme())
        hosting.sizingOptions = []  // the window's size is desk life's, not the content's
        // The hosting view itself is a group the audit reads (run 47039783714: "Element has no description").
        hosting.view.setAccessibilityLabel("Amika on the desk")
        panel.contentViewController = hosting
        panel.ignoresMouseEvents = model.clickThrough
        panel.delegate = self
        life.attach(panel, saved: saved())
        model.onWipe = { [weak self] in self?.life.forgetAll() }
        model.deskLife = life
    }

    var isVisible: Bool { panel.isVisible && panel.occlusionState.contains(.visible) }

    func show(_ wanted: Bool) {
        if wanted {
            life.start()
            panel.orderFrontRegardless()
        } else {
            life.stop()
            panel.orderOut(nil)
        }
    }

    func setClickThrough(_ on: Bool) { panel.ignoresMouseEvents = on }

    /// Her menu from the menu button or VoiceOver, at the pointer.
    func showOptions() {
        optionsMenu().popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    /// Her menu (right-click on her, the menu button, VoiceOver): open Amika, size, wandering, quiet, what she checks,
    /// off the desk.
    func optionsMenu() -> NSMenu {
        let menu = NSMenu(title: "Desk options")
        menu.addItem(MacMenuAction.item("Open Amika") { [weak self] in self?.model.showMain?(nil) })
        menu.addItem(.separator())
        let size = NSMenu(title: "Size")
        for (title, share) in MacDeskLife.sizes {
            let item = MacMenuAction.item(title) { [weak self] in self?.life.setHeight(share) }
            item.state = abs(life.heightShare - share) < 0.001 ? .on : .off
            size.addItem(item)
        }
        menu.addItem(Self.submenu("Size", size))
        let wander = MacMenuAction.item(life.settings.wander ? "Stop wandering" : "Wander") { [weak self] in
            self?.life.update { $0.wander.toggle() }
        }
        menu.addItem(wander)
        let pace = NSMenu(title: "Pace")
        for (title, value) in [("Calm", DeskPace.calm), ("Lively", .lively)] {
            let item = MacMenuAction.item(title) { [weak self] in self?.life.update { $0.pace = value } }
            item.state = life.settings.pace == value ? .on : .off
            pace.addItem(item)
        }
        menu.addItem(Self.submenu("Pace", pace))
        menu.addItem(model.isQuiet
            ? MacMenuAction.item("End quiet") { [weak self] in self?.model.endQuiet() }
            : MacMenuAction.item("Quiet until tomorrow") { [weak self] in self?.model.quietUntilTomorrow() })
        let checks = NSMenu(title: "What she checks")
        for source in DeskSource.allCases {
            let item: NSMenuItem
            if DeskChecks.followsExisting(source) {
                // Calendar and Reminders follow switches that already exist; the Mac only reads them.
                item = NSMenuItem(title: DeskChecks.title(source) + " (" + (DeskChecks.note(source) ?? "") + ")", action: nil,
                                  keyEquivalent: "")
                item.state = DeskChecks.isOn(source, desk: life.settings, shared: model.shared) ? .on : .off
            } else {
                item = MacMenuAction.item(DeskChecks.title(source)) { [weak self] in
                    self?.life.update { s in if s.checks.contains(source) { s.checks.remove(source) } else { s.checks.insert(source) } }
                }
                item.state = life.settings.checks(source) ? .on : .off
            }
            checks.addItem(item)
        }
        menu.addItem(Self.submenu("What she checks", checks))
        menu.addItem(.separator())
        menu.addItem(MacMenuAction.item("Take her off the desk") { [weak self] in self?.model.setOnDesk(false) })
        return menu
    }

    /// A click on what is new: hear it (her voice, because they asked), reply (Mail and Messages), open the app, or
    /// later. Each choice puts the bubble away. From VoiceOver, at the pointer; a click shows it from the bubble itself.
    func showGlance(_ bubble: DeskBubble) {
        glanceMenu(bubble).popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    func glanceMenu(_ bubble: DeskBubble) -> NSMenu {
        let menu = NSMenu(title: "What's new")
        let line = bubble.glances.map(DeskBubbleText.line).joined(separator: ". ")
        menu.addItem(MacMenuAction.item("Hear it") { [weak self] in
            self?.life.dismissBubble()
            Task { await self?.model.sayDeskLine(line) }
        })
        if let talk = bubble.glances.first(where: { $0.source == .messages || $0.source == .mail }) {
            menu.addItem(MacMenuAction.item("Reply") { [weak self] in
                self?.life.dismissBubble()
                self?.model.replyFromDesk(to: talk.names.first)
            })
        }
        var listed: Set<DeskSource> = []
        for glance in bubble.glances where listed.insert(glance.source).inserted {
            menu.addItem(MacMenuAction.item("Open " + MacDeskOpen.title(glance.source)) { [weak self] in
                self?.life.dismissBubble()
                if self?.model.isUITest == false { MacDeskOpen.open(glance.source) }
            })
        }
        menu.addItem(MacMenuAction.item("Later") { [weak self] in self?.life.dismissBubble() })
        return menu
    }

    private static func submenu(_ title: String, _ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    /// She floats above other apps' windows, but not above her own full window while the user works in it: on a
    /// small screen the desk window would cover its buttons (the first Mac UI run, on a 1024x768 runner, could not
    /// click Delete All under her).
    /// Now that she is a third of the display tall, the full window and she often overlap: while they work in it she
    /// also goes behind it, so she never covers its text or takes its clicks (Mac UI run 50603124624: a right-click
    /// meant for her and the crisis card's contrast both met the other window).
    func setAboveOtherWindows(_ above: Bool) {
        panel.level = above ? .floating : .normal
        if !above, panel.isVisible, let key = NSApp.keyWindow, key !== panel {
            panel.order(.below, relativeTo: key.windowNumber)
        }
    }

    private func saved() -> DeskRect? {
        guard let data = defaults.data(forKey: MacDefaults.deskFrame) else { return nil }
        return try? JSONDecoder().decode(DeskRect.self, from: data)
    }

    private func save() {
        let frame = panel.frame
        let rect = DeskRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
        if let data = try? JSONEncoder().encode(rect) { defaults.set(data, forKey: MacDefaults.deskFrame) }
    }

    /// The person dragged her: she stays where they put her (desk life's moves are not theirs).
    func windowDidMove(_ notification: Notification) {
        guard !life.moving else { return }
        let frame = panel.frame
        life.placed(DeskRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height))
        save()
    }
}

/// The app each desk source opens (by bundle id; Updates: Software Update in System Settings).
enum MacDeskOpen {
    static func title(_ source: DeskSource) -> String {
        switch source {
        case .mail: return "Mail"
        case .messages: return "Messages"
        case .calendar: return "Calendar"
        case .reminders: return "Reminders"
        case .updates: return "Software Update"
        }
    }

    @MainActor
    static func open(_ source: DeskSource) {
        let ids: [DeskSource: String] = [.mail: "com.apple.mail", .messages: "com.apple.MobileSMS", .calendar: "com.apple.iCal",
                                         .reminders: "com.apple.reminders"]
        if let id = ids[source], let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        } else if source == .updates, let url = URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// A menu item that runs a closure (NSMenuItem wants a target and a selector).
@MainActor
final class MacMenuAction: NSObject {
    private let run: () -> Void
    private init(_ run: @escaping () -> Void) { self.run = run }

    @objc private func fire() { run() }

    static func item(_ title: String, _ run: @escaping () -> Void) -> NSMenuItem {
        let action = MacMenuAction(run)
        let item = NSMenuItem(title: title, action: #selector(fire), keyEquivalent: "")
        item.target = action
        item.representedObject = action  // the item keeps its target alive (target is weak)
        return item
    }
}

/// What the desk window shows: her whole figure, a bubble above her head (her words, or what is new), and two small
/// buttons for keyboards and VoiceOver (Talk and her menu). Everything else is transparent.
struct MacDeskView: View {
    @Bindable var model: MacModel
    let life: MacDeskLife
    let controller: MacDeskController
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let f = life.frame
        GeometryReader { geo in
            VStack(spacing: AmikaSpacing.xs) {
                if let glance = f?.bubble {
                    // What is new (step 3): silent; a click offers Hear it, Reply, Open and Later, as a context menu
                    // shown from the click itself (a menu popped at the pointer never showed in Mac UI run 50606139730).
                    MacDeskBubble(text: DeskBubbleText.text(glance))
                        .overlay(MacMenuArea(menu: { controller.glanceMenu(glance) }))
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { controller.showGlance(glance) }
                        .accessibilityLabel(DeskBubbleText.text(glance))
                    .accessibilityHint("Click to hear it, reply, open it or leave it for later.")
                    .accessibilityIdentifier("deskGlance")
                } else if !caption.isEmpty {
                    MacDeskBubble(text: caption)
                        .accessibilityIdentifier("deskCaption")
                }
                GeometryReader { room in
                    figure(f, room: room.size)
                        .frame(width: room.size.width, height: room.size.height, alignment: .bottom)
                }
                .frame(minHeight: 60)
                HStack(spacing: AmikaSpacing.s) {
                    MacTalkButton(model: model, compact: true)
                    // A plain button that opens a native menu, not a SwiftUI Menu: the audit found that one with no
                    // description and no action despite its label (Mac UI run 47044805705).
                    Button {
                        controller.showOptions()
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color(palette.accentText))
                            .frame(minWidth: 28, minHeight: 28)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("Desk options")
                    .accessibilityLabel("Desk options")
                    .accessibilityIdentifier("deskMenu")
                    if model.isUITest, ProcessInfo.processInfo.arguments.contains("-AmikaDeskCPUProbe") {
                        MacCPUProbe().frame(width: 1, height: 1)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        // One named place for VoiceOver and the UI tests (a borderless panel is not always listed as a window).
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Amika on the desk")
        .accessibilityIdentifier("amikaDeskContent")
    }

    /// Her whole figure as tall as the room allows at the pack's (or the drawn body's) aspect, leaning the way she goes,
    /// mirrored only for her walk clip to the left, bobbing, dimmed asleep.
    @ViewBuilder
    private func figure(_ f: DeskFrame?, room: CGSize) -> some View {
        let aspect = CGFloat(AliveBodyView.aspect(framing: .full))
        let height = max(1, min(room.height, room.width / max(aspect, 0.01)))
        let facingLeft = f?.facing == .left
        let mirrored = f?.mirrored ?? false  // her walk clip only: it is drawn facing right
        let lean = (f?.lean ?? 0) * (facingLeft ? -1 : 1)
        let dim = f?.dim ?? 0
        let looking = f.map { $0.state == .look || $0.state == .peek } ?? false
        let look: (x: Double, y: Double)? = looking ? f.map { (x: $0.gaze.eyeX, y: -$0.gaze.eyeY) } : nil
        // Energy (step 4): her body draws no faster than desk life's rate, and not at all while her window is covered;
        // while she talks her mouth keeps its own rate.
        let cap: Int? = model.phase == .idle ? (life.covered ? 0 : f?.fps) : nil
        AliveBodyView(state: state(f), framing: .full, height: height, walking: f?.clip == .walk, look: look, maxFps: cap)
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .rotationEffect(.degrees(lean), anchor: .bottom)
            .offset(y: -(f?.bob ?? 0))
            .brightness(-dim * 0.5)
            .saturation(1 - dim)
            .overlay(MacDeskDragArea(onClick: click, onDoubleClick: { model.showMain?(nil) },
                                     menu: { controller.optionsMenu() }))
            .accessibilityAction(named: "Talk") { click() }
            .accessibilityAction(named: "Open Amika") { model.showMain?(nil) }
            .accessibilityHint("Click her to talk. Double-click to open Amika. Drag to move her.")
    }

    /// Asleep on the desk she looks asleep, unless something of hers is going on.
    private func state(_ f: DeskFrame?) -> PetState {
        if f?.state == .sleep, model.phase == .idle { return .sleeping }
        return model.pet
    }

    /// A click on her is the Talk button: once to start listening, once more to send.
    private func click() {
        let listening = model.phase == .listening
        Task { if listening { await model.talkReleased() } else { await model.talkPressed() } }
    }

    private var caption: String {
        model.phase.caption.isEmpty ? model.lastLine : model.phase.caption
    }
}

/// A small speech bubble above her head.
struct MacDeskBubble: View {
    let text: String
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        Text(text)
            .amikaFont(AmikaType.phoneCaption)
            .foregroundStyle(Color(palette.text))
            .lineLimit(3)
            .multilineTextAlignment(.center)
            .padding(.horizontal, AmikaSpacing.s)
            .padding(.vertical, AmikaSpacing.xs)
            .background(Color(palette.surface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Her figure as the mouse sees it: a click talks (after the double-click interval, so a double-click does not also
/// start listening), a double-click opens the full window, a drag moves her (the window delegate tells desk life she
/// was placed), a right-click opens her menu.
struct MacDeskDragArea: NSViewRepresentable {
    var onClick: () -> Void
    var onDoubleClick: () -> Void
    var menu: () -> NSMenu

    func makeNSView(context: Context) -> DragView {
        let view = DragView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: DragView, context: Context) {
        view.onClick = onClick
        view.onDoubleClick = onDoubleClick
        view.makeMenu = menu
    }

    final class DragView: NSView {
        var onClick: (() -> Void)?
        var onDoubleClick: (() -> Void)?
        var makeMenu: (() -> NSMenu)?
        /// Where the press started, in screen points, and the window's origin then.
        private var pressAt: NSPoint?
        private var originAt: NSPoint?
        private var dragged = false
        /// Bumped by every press: a waiting single click acts only if no other press came.
        private var presses = 0

        override func mouseDown(with event: NSEvent) {
            presses += 1
            if event.modifierFlags.contains(.control), let menu = makeMenu?() {
                NSMenu.popUpContextMenu(menu, with: event, for: self)
                return
            }
            if event.clickCount >= 2 {
                pressAt = nil
                onDoubleClick?()
                return
            }
            pressAt = NSEvent.mouseLocation
            originAt = window?.frame.origin
            dragged = false
        }

        override func mouseDragged(with event: NSEvent) {
            guard let pressAt, let originAt, let window else { return }
            let now = NSEvent.mouseLocation
            let dx = now.x - pressAt.x, dy = now.y - pressAt.y
            // A few points of wobble are still a click.
            if !dragged, dx * dx + dy * dy < 9 { return }
            dragged = true
            window.setFrameOrigin(NSPoint(x: originAt.x + dx, y: originAt.y + dy))
        }

        override func mouseUp(with event: NSEvent) {
            guard pressAt != nil else { return }
            pressAt = nil
            guard !dragged else { return }
            // A click talks once the double-click interval has passed with no second press.
            let mine = presses
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(NSEvent.doubleClickInterval * 1_000_000_000))
                guard let self, self.presses == mine else { return }
                self.onClick?()
            }
        }

        /// Right-click: AppKit's own context menu path (rightMouseDown asks this).
        override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
}

/// A place that shows a menu when clicked (or right-clicked), from the click itself: the desk bubble's choices.
struct MacMenuArea: NSViewRepresentable {
    var menu: () -> NSMenu

    func makeNSView(context: Context) -> PressView {
        let view = PressView()
        view.makeMenu = menu
        return view
    }

    func updateNSView(_ view: PressView, context: Context) { view.makeMenu = menu }

    final class PressView: NSView {
        var makeMenu: (() -> NSMenu)?

        override func mouseDown(with event: NSEvent) {
            guard let menu = makeMenu?() else { return }
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }

        override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
}

/// UI tests only (-AmikaUITest with -AmikaDeskCPUProbe): the app's own CPU time, read when asked. The test runner is
/// sandboxed and may not read another process (Mac UI run 50615791338: proc_pid_rusage and ps both "Operation not
/// permitted"), so the app answers through accessibility. Computed on each read: no timer, nothing drawn, no cost
/// between the test's two reads.
struct MacCPUProbe: NSViewRepresentable {
    func makeNSView(context: Context) -> ProbeView { ProbeView() }
    func updateNSView(_ view: ProbeView, context: Context) {}

    final class ProbeView: NSView {
        override func isAccessibilityElement() -> Bool { true }
        override func accessibilityRole() -> NSAccessibility.Role? { .staticText }
        override func accessibilityIdentifier() -> String { "deskCPU" }
        override func accessibilityLabel() -> String? { "CPU time" }
        /// Seconds of CPU (user and system) the app has used so far, as "12.345".
        override func accessibilityValue() -> Any? {
            var usage = rusage()
            guard getrusage(RUSAGE_SELF, &usage) == 0 else { return "" }
            let seconds = Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
                + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1e6
            return String(format: "%.3f", seconds)
        }
    }
}
