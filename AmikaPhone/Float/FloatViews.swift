// docs/briefs/float.md step 2: letting her out. The person's switch in Settings > Appearance (R-016), Home's one-time
// offer with one sentence saying what it does, and a DEBUG probe line for the UI test (FloatUITests).
import SwiftUI
import AmikaCore

/// Settings > Appearance: "Let her float over your screen".
struct FloatSettingsSection: View {
    @AppStorage(FloatSwitch.key) private var on = false

    var body: some View {
        Section {
            Toggle(FloatSwitchText.title, isOn: $on)
                .accessibilityIdentifier("floatSwitch")
                .onChange(of: on) { _, _ in AmikaFloat.shared.switchChanged() }
        } footer: {
            Text(FloatSwitchText.footer).foregroundStyle(.amikaText)
        }
    }
}

/// Home's offer, shown once: "Let her out" turns the switch on; "Not now" leaves it off. Either way it is not shown
/// again (Settings keeps the switch). UI tests see it only when they ask (`-AmikaUITestFloatOffer`), so no other
/// test's Home changes.
struct FloatOfferCard: View {
    @AppStorage(FloatSwitch.offeredKey) private var offered = false
    @AppStorage(FloatSwitch.key) private var on = false
    @Environment(\.amikaPalette) private var palette

    private static var shown: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return !arguments.contains("-AmikaUITest") || arguments.contains("-AmikaUITestFloatOffer")
    }

    var body: some View {
        if Self.shown, !offered, !on {
            AmikaCard {
                Text(FloatSwitchText.offer)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: AmikaSpacing.s) {
                    Button(FloatSwitchText.offerYes) {
                        offered = true
                        FloatSwitch.set(true)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("floatOfferYes")
                    Button(FloatSwitchText.offerNo) { offered = true }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("floatOfferNo")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("floatOffer")
        }
    }
}

/// DEBUG, with `-AmikaFloatProbe` only: whether her window's frames are drawn ("float on frames N floating no").
struct FloatProbeLine: View {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-AmikaFloatProbe")
    #else
    static let enabled = false
    #endif

    var body: some View {
        if Self.enabled {
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                let float = AmikaFloat.shared
                Text("float \(FloatSwitch.on ? "on" : "off") frames \(float.framesDrawn) floating \(float.floating ? "yes" : "no")")
                    .font(.caption2)
                    .accessibilityIdentifier("floatProbe")
            }
        }
    }
}
