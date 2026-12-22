import AmikaCore
import SwiftUI

/// The privacy policy: PRIVACY.md from the app's bundle, as plain text that scrolls (PrivacyText), the way
/// LicensesScreen shows the notices. Opened from the first-run disclaimer (App Review 5.1.1).
struct PrivacyPolicyScreen: View {
    private let paragraphs: [LicensesText.Paragraph] = {
        let url = Bundle.main.url(forResource: "PRIVACY", withExtension: "md")
        return PrivacyText.paragraphs(url.flatMap { try? String(contentsOf: $0, encoding: .utf8) })
    }()

    var body: some View {
        List {
            Text(PrivacyText.intro)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.amikaText)
                .accessibilityIdentifier("privacyHeadline")
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                if paragraph.heading {
                    Text(paragraph.text)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.amikaText)
                        .accessibilityAddTraits(.isHeader)
                } else {
                    Text(paragraph.text)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.amikaText)
                        .textSelection(.enabled)
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle(PrivacyText.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
