// Amika "on the desk": a small borderless window that floats above the other windows, can be dragged anywhere,
// remembers its place and size, and steps aside in full-screen apps. Where it goes is DeskLayout's decision (AmikaCore).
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
    private var placing = false

    init(model: MacModel, defaults: UserDefaults = .standard) {
        self.model = model
        self.defaults = defaults
        panel = MacDeskPanel(contentRect: NSRect(x: 0, y: 0, width: DeskLayout.defaultSize.width, height: DeskLayout.defaultSize.height),
                             styleMask: [.borderless, .nonactivatingPanel, .resizable], backing: .buffered, defer: false)
        super.init()
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: DeskLayout.minSide, height: DeskLayout.minSide)
        panel.maxSize = NSSize(width: DeskLayout.maxSide, height: DeskLayout.maxSide)
        // On every desktop, but not over another app's full-screen space (no .fullScreenAuxiliary): a film, a
        // presentation or a game is left alone, and she is back when the user leaves full screen.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.title = "Amika on the desk"
        panel.identifier = NSUserInterfaceItemIdentifier("amikaDesk")
        panel.setAccessibilityIdentifier("amikaDesk")
        let hosting = NSHostingController(rootView: MacDeskView(model: model, controller: self).amikaTheme())
        hosting.sizingOptions = []  // the window's size is the user's (DeskLayout), not the content's
        // The hosting view itself is a group the audit reads (run 47039783714: "Element has no description").
        hosting.view.setAccessibilityLabel("Amika on the desk")
        panel.contentViewController = hosting
        panel.ignoresMouseEvents = model.clickThrough
        panel.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    var isVisible: Bool { panel.isVisible && panel.occlusionState.contains(.visible) }

    func show(_ wanted: Bool) {
        if wanted {
            place()
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }

    func setClickThrough(_ on: Bool) { panel.ignoresMouseEvents = on }

    /// The desk window's small menu: open Amika, size, corner, take her off the desk.
    func showOptions() {
        let menu = NSMenu(title: "Desk options")
        menu.addItem(MacMenuAction.item("Open Amika") { [weak self] in self?.model.showMain?(nil) })
        let size = NSMenu(title: "Size")
        for (title, side) in [("Small", 160.0), ("Medium", 240.0), ("Large", 360.0)] {
            size.addItem(MacMenuAction.item(title) { [weak self] in self?.resize(to: side) })
        }
        let sizeItem = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = size
        menu.addItem(sizeItem)
        let corner = NSMenu(title: "Corner")
        for (title, where_) in [("Top left", DeskCorner.topLeft), ("Top right", .topRight),
                                ("Bottom left", .bottomLeft), ("Bottom right", .bottomRight)] {
            corner.addItem(MacMenuAction.item(title) { [weak self] in self?.move(to: where_) })
        }
        let cornerItem = NSMenuItem(title: "Corner", action: nil, keyEquivalent: "")
        cornerItem.submenu = corner
        menu.addItem(cornerItem)
        menu.addItem(MacMenuAction.item("Take her off the desk") { [weak self] in self?.model.setOnDesk(false) })
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    /// She floats above other apps' windows, but not above her own full window while the user works in it: on a
    /// small screen the desk window would cover its buttons (the first Mac UI run, on a 1024x768 runner, could not
    /// click Delete All under her).
    func setAboveOtherWindows(_ above: Bool) { panel.level = above ? .floating : .normal }

    func move(to corner: DeskCorner) {
        guard let area = areas().first else { return }
        apply(DeskLayout.inCorner(corner, width: panel.frame.width, height: panel.frame.height, of: area))
        save()
    }

    func resize(to side: Double) {
        let frame = panel.frame
        let wanted = DeskRect(x: frame.maxX - side, y: frame.minY, width: side, height: side * 1.25)
        apply(DeskLayout.restore(saved: wanted, areas: areas()))
        save()
    }

    /// The screens' visible areas (without the menu bar and the Dock), the main screen first.
    private func areas() -> [DeskRect] {
        var screens = NSScreen.screens
        if let main = NSScreen.main, let index = screens.firstIndex(of: main) { screens.swapAt(0, index) }
        return screens.map { DeskRect(x: $0.visibleFrame.minX, y: $0.visibleFrame.minY, width: $0.visibleFrame.width, height: $0.visibleFrame.height) }
    }

    private func saved() -> DeskRect? {
        guard let data = defaults.data(forKey: MacDefaults.deskFrame) else { return nil }
        return try? JSONDecoder().decode(DeskRect.self, from: data)
    }

    private func place() { apply(DeskLayout.restore(saved: saved(), areas: areas())) }

    private func apply(_ rect: DeskRect) {
        placing = true
        panel.setFrame(NSRect(x: rect.x, y: rect.y, width: rect.width, height: rect.height), display: true)
        placing = false
    }

    private func save() {
        let frame = panel.frame
        let rect = DeskRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
        if let data = try? JSONEncoder().encode(rect) { defaults.set(data, forKey: MacDefaults.deskFrame) }
    }

    @objc private func screensChanged() {
        if panel.isVisible { place() }
    }

    func windowDidMove(_ notification: Notification) {
        if !placing { save() }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        save()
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

/// What the desk window shows: her, her last words, a Talk button and a small menu.
struct MacDeskView: View {
    @Bindable var model: MacModel
    let controller: MacDeskController
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: AmikaSpacing.xs) {
                if !caption.isEmpty {
                    Text(caption)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(Color(palette.text))
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AmikaSpacing.s)
                        .padding(.vertical, AmikaSpacing.xs)
                        .background(Color(palette.surface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityIdentifier("deskCaption")
                }
                // Her face takes the room left after her words and the buttons, so a caption never pushes her head
                // out of the window (it did: the face was sized as if no caption were shown).
                GeometryReader { room in
                    let face = CGFloat(MacCompanionLayout.deskFaceSize(width: Double(room.size.width), height: Double(room.size.height)))
                    MacFace(state: model.pet, size: face)
                        .overlay(MacDeskDragArea { model.showMain?(nil) })
                        .accessibilityAction(named: "Open Amika") { model.showMain?(nil) }
                        .accessibilityHint("Double-click to open Amika. Drag to move her.")
                        .frame(width: room.size.width, height: room.size.height, alignment: .bottom)
                }
                .frame(minHeight: CGFloat(MacCompanionLayout.deskFaceMinimum))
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
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        // One named place for VoiceOver and the UI tests (a borderless panel is not always listed as a window).
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Amika on the desk")
        .accessibilityIdentifier("amikaDeskContent")
    }

    private var caption: String {
        model.phase.caption.isEmpty ? model.lastLine : model.phase.caption
    }
}

/// The part of the desk window that moves it: drag to move, double-click to open the full window.
struct MacDeskDragArea: NSViewRepresentable {
    var onDoubleClick: () -> Void

    func makeNSView(context: Context) -> DragView {
        let view = DragView()
        view.onDoubleClick = onDoubleClick
        return view
    }

    func updateNSView(_ view: DragView, context: Context) {
        view.onDoubleClick = onDoubleClick
    }

    final class DragView: NSView {
        var onDoubleClick: (() -> Void)?

        override func mouseDown(with event: NSEvent) {
            if event.clickCount >= 2 {
                onDoubleClick?()
            } else {
                window?.performDrag(with: event)
            }
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
}
