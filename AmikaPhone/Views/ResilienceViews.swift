// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import SwiftUI
import AmikaCore

/// Home: what is wrong with the link, in the spec's words (SPEC_STATUS 2.9). Only the states nothing else on Home
/// already shows: a Bridge that is simply offline is the digest's own error banner there.
struct LinkBanners: View {
    /// A Mac was ever paired (PhoneModel.macPaired). Without one, no link banner: she runs on the iPhone.
    let macPaired: Bool
    private var resilience = PhoneResilience.shared
    private var herMind = PhoneHerMind.shared

    init(macPaired: Bool) { self.macPaired = macPaired }

    var body: some View {
        VStack(spacing: AmikaSpacing.s) {
            // The gap check's item 7 (PhoneOnlyWording): nothing for a person with no Mac; with one, "she answers on
            // this iPhone" while her mind is made, else "Airplane Mode - Amika offline", "No internet", "PC asleep".
            if let line = PhoneOnlyWording.linkBanner(resilience.bridgeDown, macPaired: macPaired,
                                                      herMindReady: herMind.ready) {
                Banner(.warning, title: line)
                    .accessibilityIdentifier("linkBanner")
            }
            if resilience.wifi == .publicWiFi {
                Banner(.error, title: PublicWiFi.warning)
                    .accessibilityIdentifier("publicWiFiBanner")
            }
            if resilience.storageFull {
                // Spec 23.5: "Storage full - Delete old chats" + [Delete All]; the button opens Settings > Privacy &
                // Data, where Delete All My Amika Data asks for its confirmation.
                Banner(.error, title: PhoneLinkText.storageFull, actionTitle: PhoneLinkText.storageFullButton) {
                    AppNavigator.shared.openDeleteAll()
                }
                .accessibilityIdentifier("storageFullBanner")
            }
            if resilience.lowPower {
                Banner(.info, title: PhoneLinkText.lowPower)
                    .accessibilityIdentifier("lowPowerBanner")
            }
        }
    }
}

/// Settings > Bridge: the public Wi-Fi warning with its way out.
struct PublicWiFiNote: View {
    private var resilience = PhoneResilience.shared

    var body: some View {
        if resilience.wifi == .publicWiFi {
            VStack(alignment: .leading, spacing: 2) {
                Text(PublicWiFi.warning)
                Text(PublicWiFi.newRouterHint).font(.subheadline).foregroundStyle(.amikaText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("publicWiFiNote")
        }
    }
}

/// Settings > Debug: WatchConnectivity as the iPhone sees it (spec 17.6 "Session Activation", 22.1).
struct WatchLinkRows: View {
    private var resilience = PhoneResilience.shared

    var body: some View {
        let status = resilience.watchLink
        if let problem = status.problem {
            Text(problem).accessibilityIdentifier("watchLinkProblem")
        }
        ForEach(status.rows, id: \.title) { row in
            // Title over value, like the Bridge rows: nothing is squeezed at large text sizes.
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                Text(row.value).font(.subheadline).foregroundStyle(.amikaText)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// "Amika crashed last time - Send report?" [Send] [Dismiss] (spec 21.1).
private struct PhoneCrashPrompt: ViewModifier {
    @Bindable var resilience = PhoneResilience.shared

    func body(content: Content) -> some View {
        content.alert(CrashMarker.prompt, isPresented: $resilience.crashOffer) {
            Button(CrashMarker.sendButton) { resilience.sendCrashReport() }
            Button(CrashMarker.dismissButton, role: .cancel) { resilience.dismissCrash() }
        } message: {
            Text("The report holds the app and iOS versions only.")
        }
    }
}

extension View {
    func crashPrompt() -> some View { modifier(PhoneCrashPrompt()) }
}
