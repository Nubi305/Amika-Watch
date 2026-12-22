// Amika on the Mac (decision D-52, docs/MAC_APP.md): a native companion for a Mac that also runs the Bridge.
// Three faces: a small window on the desk, the full window, and the menu bar. This file wires them together;
// the rules are in AmikaCore (MacCompanion.swift), the state in MacModel.
import AppKit
import SwiftUI
import AmikaCore

@main
struct AmikaMacApp: App {
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("Amika", systemImage: "heart.fill") {
            MacMenu(model: MacAppDelegate.model)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The menu bar extra: Show, On the desk, Talk, Quiet until tomorrow, Settings, Quit.
struct MacMenu: View {
    @Bindable var model: MacModel

    var body: some View {
        Button("Show Amika") { model.showMain?(nil) }
        Toggle("On the desk", isOn: Binding(get: { model.onDesk }, set: { model.setOnDesk($0) }))
        if model.clickThrough {
            Button("Stop letting clicks pass through her") { model.setClickThrough(false) }
        }
        Button(model.phase == .listening ? "Send what I said" : "Talk") {
            Task {
                if model.phase == .listening { await model.talkReleased() } else { await model.talkPressed() }
            }
        }
        Divider()
        if model.isQuiet {
            Button("End quiet now") { model.endQuiet() }
        } else {
            Button("Quiet until tomorrow") { model.quietUntilTomorrow() }
        }
        Text(model.status.line)
        Divider()
        Button("Settings…") { model.showMain?(.settings) }
        Button("Quit Amika") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}

@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static let model = MacModel()

    private var mainWindow: NSWindow?
    private var desk: MacDeskController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = Self.model
        // Care for her face and body: a reply that came with a care notice, until one without (AliveCareSource).
        // care-after M5: from the moment the card is up, before her line.
        AliveCareSource.reading = { [weak model] in model?.earlyCard != nil || model?.chat.last { $0.fromAmika }?.care != nil }
        let desk = MacDeskController(model: model)
        self.desk = desk

        model.showMain = { [weak self] section in self?.showMain(section) }
        model.onDeskChanged = { [weak desk] on in desk?.show(on) }
        model.onClickThroughChanged = { [weak desk] on in desk?.setClickThrough(on) }
        model.anyWindowVisible = { [weak self] in self?.anyWindowVisible ?? false }
        model.fullWindowVisible = { [weak self] in self?.mainWindowVisible ?? false }

        if !model.isUITest {
            MacNotifier.shared.start()
            MacNotifier.shared.onOpen = { [weak self] route in self?.showMain(MacSection(route)) }
            MacHotkeyCenter.shared.onPress = { Task { await model.talkPressed() } }
            MacHotkeyCenter.shared.onRelease = { Task { await model.talkReleased() } }
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
                                                              name: NSWorkspace.didWakeNotification, object: nil)
        }
        model.registerHotkey()
        desk.show(model.onDesk)
        // The full window opens by itself when there is something to set up, when she is not on the desk, and in
        // UI tests; otherwise she just sits on the desk until asked.
        if model.isUITest || !model.isPaired || !model.onDesk {
            showMain(model.isPaired ? nil : .status)
        }
        model.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMain(nil)
        return true
    }

    private var mainWindowVisible: Bool {
        mainWindow.map { $0.isVisible && !$0.isMiniaturized && $0.occlusionState.contains(.visible) } ?? false
    }

    private var anyWindowVisible: Bool { mainWindowVisible || (desk?.isVisible ?? false) }

    private func showMain(_ section: MacSection?) {
        if let section { Self.model.section = section }
        let window = mainWindow ?? makeMainWindow()
        mainWindow = window
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeMainWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 920, height: 640),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Amika"
        window.identifier = NSUserInterfaceItemIdentifier("amikaMain")
        window.setAccessibilityIdentifier("amikaMain")
        window.isReleasedWhenClosed = false
        let hosting = NSHostingController(rootView: MacMainView(model: Self.model).amikaTheme())
        // The window's size is the user's, never the content's: measured at no width, a long banner made the content's
        // least height about 2,700 points, and the content was laid out centred around the window (Mac UI runs
        // 46990581324 to 47030663261: the sidebar at y = -1045 inside a 640-point window). The least size is fixed.
        hosting.sizingOptions = []
        hosting.view.setAccessibilityLabel("Amika")
        window.contentViewController = hosting
        window.contentMinSize = NSSize(width: 760, height: 520)
        window.delegate = self
        if Self.model.isUITest, let area = NSScreen.main?.visibleFrame {
            // UI tests: on screen whatever the runner's display, at the top left, nothing remembered between tests.
            let size = NSSize(width: min(920, area.width), height: min(640, area.height))
            window.setFrame(NSRect(x: area.minX, y: area.maxY - size.height, width: size.width, height: size.height), display: false)
        } else {
            window.setContentSize(NSSize(width: 920, height: 640))
            window.center()
            window.setFrameAutosaveName("AmikaMain")
        }
        return window
    }

    func windowDidBecomeKey(_ notification: Notification) { desk?.setAboveOtherWindows(false) }

    /// Her title bar stays on the screen whatever the content asks: two UI runs found the window's top above it.
    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, let screen = window.screen ?? NSScreen.main else { return }
        let kept = window.constrainFrameRect(window.frame, to: screen)
        if kept != window.frame { window.setFrame(kept, display: true) }
    }
    func windowDidResignKey(_ notification: Notification) { desk?.setAboveOtherWindows(true) }
    func windowWillClose(_ notification: Notification) { desk?.setAboveOtherWindows(true) }

    @objc private func woke() {
        Task { await Self.model.woke() }
    }
}
