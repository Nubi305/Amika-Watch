// AirPods lost mid-speech (spec 16.4-e, 22.4-b; docs/VOICE.md). Written on Linux; compiled by the macOS CI.
// NOT measured: what watchOS does on a real Watch when AirPods drop (the route change's timing, whether the
// engine stops). The rule is AmikaCore's SpeechRouteChange (tested).
import AVFoundation
import Foundation
import Observation
import SwiftUI
import AmikaCore

/// Watches the audio route. When headphones go away while she speaks (her Talk reply or the hour), she pauses and the
/// Watch asks "Continue on Watch speaker?". Continue resumes on the speaker; Stop, or no answer in 30 s, ends her line.
@MainActor
@Observable
final class SpeechRouteGuard {
    static let shared = SpeechRouteGuard()

    private(set) var asking = false
    @ObservationIgnored var talkVoice: (@MainActor () -> VoicePlayer?)?
    /// A Talk turn is recording, and how to end it (WatchViewModel.talkInput(.stop)).
    @ObservationIgnored var talkListening: (@MainActor () -> Bool)?
    @ObservationIgnored var endListening: (@MainActor () -> Void)?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var timeout: Task<Void, Never>?

    func start() {
        guard observer == nil else { return }
        // Posted on a secondary thread (Apple: routeChangeNotification): read the values there, decide on the main actor.
        observer = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                                          queue: nil) { @Sendable note in
            let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            let lost = raw.flatMap(AVAudioSession.RouteChangeReason.init(rawValue:)) == .oldDeviceUnavailable
            let previous = note.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription
            let outputs = previous?.outputs.map(\.portType.rawValue) ?? []
            let inputs = previous?.inputs.map(\.portType.rawValue) ?? []
            Task { @MainActor in
                SpeechRouteGuard.shared.routeChanged(oldDeviceUnavailable: lost, oldOutputs: outputs, oldInputs: inputs)
            }
        }
    }

    private var speaking: Bool { (talkVoice?()?.isSpeaking ?? false) || HourVoice.shared.isSpeaking }

    private func routeChanged(oldDeviceUnavailable: Bool, oldOutputs: [String], oldInputs: [String]) {
        switch SpeechRouteChange.action(oldDeviceUnavailable: oldDeviceUnavailable, oldOutputs: oldOutputs, speaking: speaking,
                                        oldInputs: oldInputs, listening: talkListening?() ?? false) {
        case .endListening: endListening?()
        case .pauseAndAsk: pauseAndAsk()
        case .none: break
        }
    }

    /// Pauses whatever of hers is playing and asks "Continue on Watch speaker?". The hook for the watch-interaction
    /// piece's AudioDisruptionPolicy, once the two observers are one (agreed with that session; whoever merges second).
    func pauseAndAsk() {
        guard !asking else { return }
        talkVoice?()?.pauseForRoute()
        HourVoice.shared.pauseForRoute()
        asking = true
        timeout?.cancel()
        timeout = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(SpeechRouteChange.askTimeout))
            guard let self, !Task.isCancelled, self.asking else { return }
            self.stopTapped()
        }
    }

    func continueTapped() {
        timeout?.cancel()
        asking = false
        talkVoice?()?.resumeAfterRoute()
        HourVoice.shared.resumeAfterRoute()
    }

    func stopTapped() {
        timeout?.cancel()
        asking = false
        talkVoice?()?.stop()
        HourVoice.shared.stopAfterRoute()
    }
}

private struct SpeechRouteAlert: ViewModifier {
    @State private var guardian = SpeechRouteGuard.shared

    func body(content: Content) -> some View {
        content.alert(SpeechRouteChange.prompt, isPresented: Binding(get: { guardian.asking }, set: { _ in })) {
            Button("Continue") { guardian.continueTapped() }
                .accessibilityIdentifier("continueOnSpeakerButton")
            Button("Stop", role: .cancel) { guardian.stopTapped() }
                .accessibilityIdentifier("stopSpeakingButton")
        }
    }
}

extension View {
    func speechRouteAlert() -> some View { modifier(SpeechRouteAlert()) }
}
