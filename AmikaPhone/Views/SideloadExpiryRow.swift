// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Sideload expiry (spec 16.14): a free-Apple-ID install stops opening after 7 days. Settings warns in the last day.
// The date comes from this app's embedded.mobileprovision (AmikaCore ProvisioningProfile); the Simulator has none,
// so there the warning never shows and About says "No expiry".
import SwiftUI
import AmikaCore

enum InstallProfile {
    /// Read once: the file does not change while the app runs.
    static let expiresAt: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return ProvisioningProfile.parse(data)?.expirationDate
    }()
}

/// Shown at the top of Settings only in the last day before expiry (or once expired).
struct SideloadExpiryWarning: View {
    var expiresAt: Date? = InstallProfile.expiresAt

    var body: some View {
        // Worked out each time Settings is drawn. No wrapper view: when there is nothing to say, nothing is drawn
        // (an empty container would be an unlabelled element to VoiceOver).
        switch SideloadExpiry.status(expiresAt: expiresAt, now: Date()) {
        case .expiringSoon(let warning):
            banner(warning)
        case .expired:
            banner("This install has expired - Re-sideload from Xcode")
        case .ok, .unknown:
            EmptyView()
        }
    }

    private func banner(_ text: String) -> some View {
        Section {
            Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .accessibilityIdentifier("sideloadExpiryWarning")
            Text("Connect the iPhone to your Mac, open the project in Xcode and press Run. Your settings and key stay.")
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The About row: when this install stops opening.
struct SideloadExpiryRow: View {
    var expiresAt: Date? = InstallProfile.expiresAt

    var body: some View {
        if let expiresAt {
            LabeledContent("Install expires") {
                Text(expiresAt, format: .dateTime.month().day().hour().minute())
            }
        } else {
            LabeledContent("Install expires", value: "No expiry")
        }
    }
}
