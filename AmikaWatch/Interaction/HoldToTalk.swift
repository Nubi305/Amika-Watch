// Written on Linux (docs/DECISIONS.md D-07); compiled and UI-tested by the macOS CI.
import SwiftUI
import AmikaCore

/// The Home talk area (steal list #26). Hold-to-Talk: finger down starts listening, finger up sends; a touch shorter
/// than 0.15 s, or one that turns into a scroll, is thrown away. In Tap-to-Talk and Voice Chat the same area is a tap.
/// VoiceOver users activate it like a button (a tap), which starts and sends a turn the Tap-to-Talk way.
struct HoldToTalkArea<Content: View>: View {
    @Bindable var model: WatchViewModel
    @ViewBuilder var content: () -> Content
    /// One touch, finger-down to finger-up (AmikaCore HoldTouch): the press starts only after the finger has stayed
    /// still for HoldTouch.pressDelay, so a scroll that begins on her never opens the mic; at most one pressDown per touch.
    @State private var touch = HoldTouch()
    /// Fires HoldTouch.tick once the delay is up: a finger held still sends no drag changes.
    @State private var pressTimer: Task<Void, Never>?
    /// True while the finger is down. SwiftUI resets it when the gesture ends OR is cancelled (onEnded is skipped on a
    /// cancel, e.g. when the system takes the touch), so the touch also ends from its change, not only from onEnded.
    @GestureState private var touching = false

    var body: some View {
        let mode = model.settings.talkMode
        VStack(spacing: 4) {
            content()
            if case .listening = model.talk.state {
                MicLevelBar(level: model.micLevel)
            }
            Text(hint(mode))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(model.isHolding ? Color.pink : Color.secondary)
                .accessibilityIdentifier("holdToTalkLabel")
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        // Simultaneous, so a swipe that starts on her still scrolls Home: with `.gesture` the zero-distance drag took
        // the touch from the ScrollView, and at 120 pt (spec 4.1) she fills the middle of a 40 mm screen, so Home
        // could not be scrolled by finger (CI run 46986745974: home-top and home-bottom identical). HoldTouch waits
        // HoldTouch.pressDelay before the press, and a finger past its slop by then gives nothing: a scroll is silent.
        .simultaneousGesture(holdGesture, including: mode == .holdToTalk ? .all : .none)
        .onChange(of: touching) { _, down in
            if !down { endTouch() }
        }
        .onTapGesture { if mode != .holdToTalk { model.talkInput(.tap) } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(AccessibilityText.label(.holdToTalk, AccessibilityContext(talk: model.talk.state)))
        .accessibilityHint(mode.voiceOverHint)  // what a VoiceOver double-tap does here (swiftui-pro round 2)
        .accessibilityAction { model.talkInput(.tap) }
        .accessibilityIdentifier("holdToTalkArea")
    }

    private var holdGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                let first = !touch.touching
                if let input = touch.moved(dx: value.translation.width, dy: value.translation.height, at: Self.now()) {
                    model.talkInput(input)
                }
                if first { startPressTimer() }
            }
            .onEnded { _ in endTouch() }
    }

    private func startPressTimer() {
        pressTimer?.cancel()
        pressTimer = Task { @MainActor in
            try? await Task.sleep(for: .seconds(HoldTouch.pressDelay))
            guard !Task.isCancelled, let input = touch.tick(at: Self.now()) else { return }
            model.talkInput(input)
        }
    }

    private func endTouch() {
        pressTimer?.cancel()
        pressTimer = nil
        // Nothing the second time or after a scroll; a quick tap gives pressDown then release, as before the delay.
        for input in touch.ended(at: Self.now()) { model.talkInput(input) }
        model.uiTestRecordTouch(touch.lastOutcome)
    }

    /// Monotonic seconds, for HoldTouch only.
    private static func now() -> TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func hint(_ mode: TalkMode) -> String {
        switch model.talk.state {
        case .listening where !model.micLive: MicWatchdog.startingLabel  // watch-real: not "Listening" before the mic is live
        case .listening: model.isHolding || mode != .holdToTalk ? "Listening..." : "Listening... tap to send"
        case .idle: mode.idleHint
        default: model.talk.state.label
        }
    }
}

/// UI tests only (-AmikaUITest): what the hold area showed while the finger was down. XCUITest's press(forDuration:)
/// blocks until the finger is up, so the test reads this afterwards. Empty, and not drawn, in normal use.
struct HoldTraceView: View {
    let model: WatchViewModel

    var body: some View {
        if !model.uiTestHoldTrace.isEmpty {
            Text(model.uiTestHoldTrace).font(.system(size: 9)).foregroundStyle(.secondary)
                .accessibilityIdentifier("holdTrace")
        }
    }
}

extension TalkState {
    var isListeningState: Bool {
        if case .listening = self { return true }
        return false
    }
}

/// The mic level while listening (VoiceActivity: still for the first second, so the start-of-turn click doesn't jump it).
struct MicLevelBar: View {
    let level: Double

    var body: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.3))
            .frame(width: 60, height: 4)
            .overlay(alignment: .leading) {
                Capsule().fill(Color.pink).frame(width: 60 * min(max(level, 0), 1), height: 4)
            }
            .animation(.linear(duration: 0.1), value: level)
            .accessibilityHidden(true)  // the hold area's label already says she is listening
    }
}
