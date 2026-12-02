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
            ForEach(card.rows) { row in
                CrisisRowButton(row: row)
            }
            Text(card.countryNote)
                .amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
                .foregroundStyle(Color(palette.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
        }
        // A container of its own, so its identifier does not replace the rows' own (CI run 46913066775: with the
        // identifier on the bare stack, no button kept "crisisRow-…").
        .accessibilityElement(children: .contain)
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
        .buttonStyle(.bordered)
        .accessibilityLabel(row.accessibilityLabel)
        .accessibilityIdentifier("crisisRow-\(row.id)")
    }
}

/// The medical note (AmikaCore MedicalNote): fixed words under her reply when the turn asked about health. It sits
/// beside what she said and never replaces it.
struct MedicalNoteView: View {
    @Environment(\.amikaPalette) var palette

    var body: some View {
        Label {
            Text(MedicalNote.text)
                .amikaFont(amikaOnWatch ? AmikaType.watchCaption : AmikaType.phoneCaption)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "cross.case").accessibilityHidden(true)
        }
        .foregroundStyle(Color(palette.textSecondary))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("medicalNote")
    }
}

/// The Settings rows (iPhone): the switch and the country (the United States until the user picks another).
struct CrisisSettingsRows: View {
    @Binding var settings: AmikaSettings

    var body: some View {
        Toggle("Crisis support card", isOn: $settings.crisisCard)
            .accessibilityIdentifier("crisisCardToggle")
        Picker("Helpline country", selection: $settings.crisisCountry) {
            Text("United States (default)").tag("")
            ForEach(CrisisCountry.choices.map { $0.code }, id: \.self) { code in
                Text(HelplineTable.lookup(code).country).tag(code)
            }
        }
        .accessibilityIdentifier("crisisCountryPicker")
    }
}
