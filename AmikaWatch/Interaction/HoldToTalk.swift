// Written on Linux (docs/DECISIONS.md D-07); compiled and UI-tested by the macOS CI.
import SwiftUI
import AmikaCore

/// The Home talk area (steal list #26). Hold-to-Talk: finger down starts listening, finger up sends; a touch shorter
/// than 0.15 s, or one that turns into a scroll, is thrown away. In Tap-to-Talk and Voice Chat the same area is a tap.
/// VoiceOver users activate it like a button (a tap), which starts and sends a turn the Tap-to-Talk way.
struct HoldToTalkArea<Content: View>: View {
    @Bindable var model: WatchViewModel
    @ViewBuilder var content: () -> Content
    /// Moving the finger further than this means the user is scrolling, not talking.
    private static var scrollSlop: CGFloat { 24 }

    var body: some View {
        let mode = model.settings.talkMode
        VStack(spacing: 4) {
            content()
            Text(hint(mode))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(model.isHolding ? Color.pink : Color.secondary)
                .accessibilityIdentifier("holdToTalkLabel")
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .gesture(holdGesture, including: mode == .holdToTalk ? .all : .none)
        .onTapGesture { if mode != .holdToTalk { model.talkInput(.tap) } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(model.talk.state.isListeningState ? "Listening, double-tap to send" : "Talk to Amika")
        .accessibilityHint(mode.detail)
        .accessibilityAction { model.talkInput(.tap) }
        .accessibilityIdentifier("holdToTalkArea")
    }

    private var holdGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !model.isHolding {
                    model.talkInput(.pressDown)
                } else if hypot(value.translation.width, value.translation.height) > Self.scrollSlop {
                    model.talkInput(.pressCancelled)
                }
            }
            .onEnded { _ in model.talkInput(.release) }
    }

    private func hint(_ mode: TalkMode) -> String {
        switch model.talk.state {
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
