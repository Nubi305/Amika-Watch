// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import SwiftUI
import WatchKit
import AmikaCore

/// One minute of guided breathing (docs/MOMENTS.md, V15_DESIGN section 5): in 4 s, out 6 s, a haptic at each phase
/// start and a success tap at the end (AmikaCore BreathingPattern). A ring grows on the in-breath and shrinks on the
/// out-breath; under Reduce Motion the ring stays still and the words and haptics guide. Voice is never used, so it
/// works with Voice off. A WKExtendedRuntimeSession of type mindfulness keeps it running with the wrist down
/// (needs `mindfulness` in WKBackgroundModes). UI tests run the 6-second pattern and skip the runtime session.
struct BreathingView: View {
    var onFinish: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var runner = BreathingRunner()

    private let args = ProcessInfo.processInfo.arguments
    private var uiTest: Bool { args.contains("-AmikaUITest") }
    private var reduceMotion: Bool { systemReduceMotion || args.contains("-AmikaReduceMotionTest") }
    private var pattern: BreathingPattern { uiTest ? .uiTest : .standard }

    var body: some View {
        let presentation = BreathingPresentation(reduceMotion: reduceMotion, settings: MomentsWatch.shared.settings())
        VStack(spacing: AmikaSpacing.s) {
            if let start = runner.start {
                TimelineView(.animation(minimumInterval: presentation.animate ? 1.0 / 30 : 0.25, paused: runner.finished)) { context in
                    let elapsed = context.date.timeIntervalSince(start)
                    if let moment = pattern.moment(at: elapsed), !runner.finished {
                        ring(scale: presentation.animate ? moment.ringScale : 0.8)
                        Text(moment.phase.label)
                            .amikaFont(AmikaType.watchTitle)
                            .accessibilityIdentifier("breathingPhase")
                        Text("\(max(0, Int((pattern.total - elapsed).rounded(.up)))) s")
                            .amikaFont(AmikaType.watchCaption)
                            .foregroundStyle(Color(AmikaPalette.watch.textSecondary))
                    } else {
                        finished
                    }
                }
            } else {
                ring(scale: 0.5)
                AmikaButton("Begin", systemImage: "wind") { runner.begin(pattern, presentation: presentation, uiTest: uiTest) }
                    .accessibilityIdentifier("breathingBegin")
            }
        }
        .padding(.horizontal, AmikaSpacing.watchPadding)
        .navigationTitle("Breathe")
        .onAppear {
            // Opened from a moment (stress, bedtime): begin at once. From the home row it waits for Begin.
            if args.contains("-AmikaUITestBreathing") || MomentsWatch.shared.presented != nil {
                runner.begin(pattern, presentation: presentation, uiTest: uiTest)
            }
        }
        .onDisappear { runner.stop() }
    }

    private func ring(scale: Double) -> some View {
        Circle()
            .stroke(Color(AmikaPalette.watch.accentFill), lineWidth: 6)
            .scaleEffect(scale)
            .frame(width: 96, height: 96)
            .accessibilityHidden(true)
    }

    private var finished: some View {
        VStack(spacing: AmikaSpacing.s) {
            Text(MomentText.breathingDone)
                .amikaFont(AmikaType.watchAmika)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("breathingDone")
            AmikaButton("Done") {
                onFinish()
                dismiss()
            }
            .accessibilityIdentifier("breathingClose")
        }
    }
}

/// Runs the haptics on their own clock (not the view's redraws) and holds the runtime session.
@MainActor
@Observable
final class BreathingRunner: NSObject {
    private(set) var start: Date?
    private(set) var finished = false
    private var task: Task<Void, Never>?
    private var session: WKExtendedRuntimeSession?

    func begin(_ pattern: BreathingPattern, presentation: BreathingPresentation, uiTest: Bool) {
        guard start == nil else { return }
        if !uiTest {
            let s = WKExtendedRuntimeSession()
            s.delegate = self
            s.start()
            session = s
        }
        let begun = Date()
        start = begun
        let cues = pattern.cues
        task = Task { @MainActor [weak self] in
            for cue in cues {
                let wait = cue.at - Date().timeIntervalSince(begun)
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                guard !Task.isCancelled else { return }
                if presentation.haptics { WKInterfaceDevice.current().play(Self.type(cue.haptic)) }
            }
            self?.finish()
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        finish()
    }

    private func finish() {
        finished = true
        session?.invalidate()  // whatever its state (scheduled, running): never left to run out on its own
        session = nil
    }

    nonisolated static func type(_ haptic: BreathHaptic) -> WKHapticType {
        switch haptic {
        case .directionUp: .directionUp
        case .directionDown: .directionDown
        case .click: .click
        case .success: .success
        }
    }
}

extension BreathingRunner: WKExtendedRuntimeSessionDelegate {
    nonisolated func extendedRuntimeSession(_ session: WKExtendedRuntimeSession,
                                            didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
                                            error: (any Error)?) {
        // The session ended (time limit, another session, an error): the breathing goes on in the foreground.
    }

    nonisolated func extendedRuntimeSessionDidStart(_ session: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSessionWillExpire(_ session: WKExtendedRuntimeSession) {}
}
