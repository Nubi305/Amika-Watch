// Crisis care (D-31, AmikaCore Crisis.swift, docs/CRISIS.md): the card beside her reply, on the Watch and the iPhone.
// Fixed words and numbers from AmikaCore; each number is a button (tel: / sms:), so the iPhone dials with one tap.
// Runs on the macOS CI runner; not compiled in the Linux container.
import SwiftUI
import AmikaCore

struct CrisisCardView: View {
    let card: CrisisCard
    @Environment(\.amikaPalette) var palette

    var body: some View {
        AmikaCard {
            VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                Label {
                    Text(card.title)
                        .amikaFont(amikaOnWatch ? AmikaType.watchTitle : AmikaType.phoneHeadline)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "heart.fill").accessibilityHidden(true)
                }
                .foregroundStyle(Color(palette.text))
                .accessibilityAddTraits(.isHeader)
                ForEach(card.lines, id: \.self) { line in
                    Text(line)
                        .amikaFont(amikaOnWatch ? AmikaType.watchAmika : AmikaType.phoneBody)
                        .foregroundStyle(Color(palette.text))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            ForEach(amikaOnWatch ? card.compactRows : card.rows) { row in
                // The Watch has no browser: a web row is shown as words to read, not a button that does nothing.
                if amikaOnWatch, row.opensWebPage {
                    CrisisRowText(row: row)
                } else {
                    CrisisRowButton(row: row)
                }
            }
            #if DEBUG
            // UI-test probe only (D-76): one line that fails contrast on purpose, so CrisisUITests can prove that a
            // failure on the card's own text is still counted. Debug builds with -AmikaUITestLowContrastProbe only.
            if ProcessInfo.processInfo.arguments.contains("-AmikaUITestLowContrastProbe") {
                Text("Contrast probe")
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(Color(palette.text).opacity(0.12))
                    .accessibilityIdentifier("crisisContrastProbe")
            }
            #endif
            Text(card.countryNote)
                .amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
                .foregroundStyle(Color(palette.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)  // each row stays its own button, with its own identifier
        .accessibilityIdentifier("crisisCard")
    }
}

private struct CrisisRowButton: View {
    let row: CrisisCard.Row
    @Environment(\.openURL) private var openURL
    @Environment(\.amikaPalette) var palette

    var body: some View {
        Button {
            if let url = row.url { openURL(url) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
                    .foregroundStyle(Color(palette.text))
                Text(row.detail)
                    .amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
                    .foregroundStyle(Color(palette.textSecondary))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap, alignment: .leading)
            .contentShape(.rect)
        }
        #if os(watchOS)
        .buttonStyle(.bordered)
        #else
        // Not .bordered: its fill is the tint at a system opacity, a text/ground pair no contrast proof covers. The
        // accent wash over the card's surface is in the palette proof (Palette.contrastPairs, CrisisContrastTests),
        // for her text and the detail's secondary text, in every palette, light and dark.
        .buttonStyle(.plain)
        .padding(.horizontal, AmikaSpacing.s)
        .background(palette.colors.wash(over: palette.surface), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        #endif
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("crisisRow-\(row.id)")
    }
}

private struct CrisisRowText: View {
    let row: CrisisCard.Row
    @Environment(\.amikaPalette) var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(row.title)
                .amikaFont(AmikaType.watchDigestName)
                .foregroundStyle(Color(palette.text))
            Text(row.watchDetail)
                .amikaFont(AmikaType.watchCaption)
                .foregroundStyle(Color(palette.textSecondary))
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(row.watchAccessibilityLabel)
        .accessibilityIdentifier("crisisRowText-\(row.id)")
    }
}

/// The Settings rows (iPhone): the switch and the country, with where the country came from.
struct CrisisSettingsRows: View {
    @Binding var settings: AmikaSettings

    var body: some View {
        Toggle("Crisis support card", isOn: $settings.crisisCard)
            .accessibilityIdentifier("crisisCardToggle")
        // Title over the choice, the choice on the row's full width: beside its title, "United States (default)" had
        // 172 pt and was cut short at the default text size (Text clipped, Settings > Privacy & Data, run 47514814572).
        // The picker keeps "Helpline country" as its VoiceOver label; the title above is not read twice.
        VStack(alignment: .leading, spacing: 4) {
            Text("Helpline country").accessibilityHidden(true)
            Picker("Helpline country", selection: $settings.crisisCountry) {
                Text("\(HelplineTable.lookup(CrisisCountry.defaultCode).country) (default)").tag("")
                ForEach(CrisisCountry.choices.map { $0.code }, id: \.self) { code in
                    Text(HelplineTable.lookup(code).country).tag(code)
                }
            }
            .labelsHidden()
            .accessibilityIdentifier("crisisCountryPicker")
        }
    }
}

/// Spec 18.2 "Medical": fixed words under her reply when the Bridge marked a medical question (`care.notes`).
struct MedicalNoteView: View {
    @Environment(\.amikaPalette) var palette

    var body: some View {
        Label {
            Text(CareNotice.medicalNote)
                .amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "stethoscope").accessibilityHidden(true)
        }
        .foregroundStyle(Color(Self.ink(palette)))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("medicalNote")
    }

    /// On the Mac the note is in primary text: measured from Mac UI run 47039783714's screenshot, secondary grey at
    /// caption size gave 4.08:1 on her background (under 4.5). The iPhone and Watch audits pass it as it is.
    static func ink(_ palette: Palette) -> RGB {
        #if os(macOS)
        palette.text
        #else
        palette.textSecondary
        #endif
    }
}
