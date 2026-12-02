// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import SwiftUI
import AmikaCore

/// Heart & rituals on the iPhone (docs/MOMENTS.md): a relay, nothing more. moment_request from the Watch goes to the
/// Bridge (POST /moments/claim, whose scheduler holds the only proactive count; or GET /moments/morning on demand)
/// and comes back as one moment_push. health_update goes on to /health-context only with Health Context on.
/// The decisions are AmikaCore MomentRelay's (tested).
@MainActor
enum HeartRelay {
    /// PhoneModel's relay hands every message it does not handle itself. True when it was a heart message.
    @discardableResult
    static func handle(_ message: WCMessage, model: PhoneModel) -> Bool {
        switch message {
        case .momentRequest(let ask):
            Task {
                let client = try? model.client()
                let push = await MomentRelay.answer(ask, now: Date(), settings: model.settings, claim: { request in
                    guard let client else { throw BridgeError.unreachable("no Bridge set up") }
                    return try await client.claimMoment(request)
                }, morning: {
                    guard let client else { throw BridgeError.unreachable("no Bridge set up") }
                    return try await client.morningBrief(sleepMinutes: ask.sleepMinutes)
                })
                PhoneConnectivityManager.shared.sendOrQueue(.momentPush(push))
            }
            return true
        case .healthUpdate(let update):
            guard let request = MomentRelay.healthContext(update, settings: model.settings) else { return true }
            Task { _ = try? await model.client().sendHealthContext(request) }
            return true
        default:
            return false
        }
    }
}

/// Settings: one toggle per moment (default on). Synced to the Watch and the Bridge with the rest of the settings.
struct MomentsSettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section {
            Toggle("Morning greeting", isOn: $model.settings.momentMorning)
                .accessibilityIdentifier("momentMorningToggle")
            Toggle("Heart check-in", isOn: $model.settings.momentStress)
                .accessibilityIdentifier("momentStressToggle")
            Toggle("Bedtime wind-down", isOn: $model.settings.momentBedtime)
                .accessibilityIdentifier("momentBedtimeToggle")
        } header: {
            Text("Moments")
        } footer: {
            Text("At most 2 a day in all, never in quiet hours (bedtime comes as they start), Focus or a workout. The heart check-in says what Amika noticed and offers a minute of breathing. It is not medical advice.")
        }
    }
}
