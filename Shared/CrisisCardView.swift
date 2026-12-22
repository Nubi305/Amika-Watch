// Crisis care (D-31, AmikaCore Crisis.swift, docs/CRISIS.md): the card beside her reply, on the Watch and the iPhone.
// Fixed words and numbers from AmikaCore; each number is a button (tel: / sms:), so the iPhone dials with one tap.
// Runs on the macOS CI runner; not compiled in the Linux container.
import Accessibility
import SwiftUI
import AmikaCore

struct CrisisCardView: View {
    let card: CrisisCard
    /// The reply this card stands beside, for VoiceOver's one announcement of a new card (CrisisAnnouncer). nil: the
    /// card is never announced (a card the person opened themself, a queued or busy notice).
    var announceKey: String? = nil
    /// The Watch's card stays until the person closes it (AmikaCore WristCard): its Close button. nil: no button.
    var onClose: (@MainActor () -> Void)? = nil
    /// Chat's scroll target for the card's first number (first-run step 8: a flagged turn brings the numbers into
    /// view first, also at the largest text size, where the title and its lines alone fill the screen). nil: none.
    var firstRowID: String? = nil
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
                // The title alone is the heading (swiftui-pro round 1): combined with the lines, VoiceOver read the whole
                // paragraph as one heading. The lines follow as one element.
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                    ForEach(card.lines, id: \.self) { line in
                        Text(line)
                            .amikaFont(amikaOnWatch ? AmikaType.watchAmika : AmikaType.phoneBody)
                            .foregroundStyle(Color(palette.text))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            let rows = amikaOnWatch ? card.compactRows : card.rows
            ForEach(rows) { row in
                // The Watch has no browser: a web row is shown as words to read, not a button that does nothing.
                Group {
                    if amikaOnWatch, row.opensWebPage {
                        CrisisRowText(row: row)
                    } else {
                        CrisisRowButton(row: row)
                    }
                }
                .id(row.id == rows.first?.id ? firstRowID : nil)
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
            if let onClose {
                Button(action: onClose) {
                    Text("Close").frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Close the helplines")
                .accessibilityIdentifier("crisisCardClose")
            }
        }
        .accessibilityElement(children: .contain)  // each row stays its own button, with its own identifier
        .accessibilityIdentifier("crisisCard")
        // VoiceOver hears that the card came (swiftui-pro round 1): it appears under her reply and focus does not move to
        // it. Once per reply, not on every appear (the lead's review: Chat, Home and three Watch screens show it again).
        .onAppear { CrisisAnnouncer.announceOnce(card.title, key: announceKey) }
    }
}

/// VoiceOver's announcement of a new crisis card: the card's fixed title only, never words her model wrote (R-2200),
/// once per reply key for the life of the app, queued behind what VoiceOver is saying (her reply is not cut off).
@MainActor
enum CrisisAnnouncer {
    private static var announced: Set<String> = []

    static func announceOnce(_ title: String, key: String?) {
        guard let key, announced.insert(key).inserted else { return }
        Announce.queued(title)  // queued: spoken after the current speech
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
        // The country is chosen on its own screen of rows, and the row here is SwiftUI text that wraps. A menu picker's
        // value is a UIKit label that does not wrap: "United States (default)" (its old name) was clipped beside its title (run
        // 47514814572) and again on a line of its own (Settings > Privacy & Data dark, probe run 47531554516).
        NavigationLink {
            HelplineCountryList(selection: $settings.crisisCountry)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Helpline country")
                Text(CrisisCountry.settingsName(settings.crisisCountry))
                    .font(.subheadline)
                    .foregroundStyle(.amikaText)
                    .accessibilityIdentifier("crisisCountryValue")
            }
        }
        .accessibilityIdentifier("crisisCountryPicker")
    }
}

/// Settings > Privacy & Data > Helpline country: one row per country, the chosen one checked.
struct HelplineCountryList: View {
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(CrisisCountry.settingsChoices(), id: \.code) { choice in
            Button {
                selection = choice.code
                dismiss()
            } label: {
                HStack {
                    Text(choice.name).foregroundStyle(.amikaText)
                    Spacer(minLength: 8)
                    if selection == choice.code {
                        Image(systemName: "checkmark").accessibilityHidden(true)
                    }
                }
            }
            .accessibilityAddTraits(selection == choice.code ? .isSelected : [])
            .accessibilityIdentifier("helplineCountry.\(choice.code.isEmpty ? "default" : choice.code)")
        }
        .amikaScreenBackground()
        .navigationTitle("Helpline country")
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
