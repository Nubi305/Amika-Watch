// Every design token and component on one scrolling screen, for screenshots and review (docs/DESIGN.md).
// Launch either app with `-AmikaDesignShowcase` to see it (the UI tests do, and attach screenshots).
import SwiftUI
import AmikaCore

struct DesignShowcase: View {
    @Environment(\.amikaPalette) var palette
    @State var pressed = 0

    var body: some View {
        let colors = palette.colors
        ScrollView {
            VStack(alignment: .leading, spacing: amikaOnWatch ? AmikaSpacing.watchSection : AmikaSpacing.xl) {
                Text("Amika design")
                    .amikaFont(amikaOnWatch ? AmikaType.watchTitle : AmikaType.phoneTitle)
                    .foregroundStyle(colors.text)
                    .accessibilityAddTraits(.isHeader)

                AmikaSectionHeader(title: "Stage", symbol: AmikaSymbol.amika)
                Stage(art: "amika_idle", height: amikaOnWatch ? 90 : 220) {
                    EmptyStateSymbol(name: AmikaSymbol.amika)
                }

                AmikaSectionHeader(title: "Colour (contrast vs background)")
                swatches

                AmikaSectionHeader(title: "Type")
                VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                    if amikaOnWatch {
                        Text("10:00").amikaFont(AmikaType.watchTime).foregroundStyle(colors.text)
                        Text("Sarah Lee").amikaFont(AmikaType.watchDigestName).foregroundStyle(colors.text)
                        Text("Hi, I'm Amika.").amikaFont(AmikaType.watchAmika).foregroundStyle(colors.text)
                        Text("Still on for tonight?").amikaFont(AmikaType.watchSnippet).foregroundStyle(colors.textSecondary)
                    } else {
                        Text("10:00").amikaFont(AmikaType.phoneTime).foregroundStyle(colors.text)
                        Text("Good morning").amikaFont(AmikaType.phoneTitle).foregroundStyle(colors.text)
                        Text("Headline, 17 semibold").amikaFont(AmikaType.phoneHeadline).foregroundStyle(colors.text)
                        Text("Body, 17 regular, SF Rounded").amikaFont(AmikaType.phoneBody).foregroundStyle(colors.text)
                        Text("Caption, secondary").amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                    }
                }

                AmikaSectionHeader(title: "Status chips")
                ViewThatFits {
                    HStack { chips }
                    VStack(alignment: .leading) { chips }
                }

                AmikaSectionHeader(title: "Buttons")
                AmikaButton("Talk", systemImage: AmikaSymbol.talk) { pressed += 1 }
                AmikaButton("Look Now", systemImage: AmikaSymbol.look, kind: .secondary) { pressed += 1 }
                AmikaButton("Stop", systemImage: AmikaSymbol.stop, kind: .destructive) { pressed += 1 }

                AmikaSectionHeader(title: "Chat")
                ChatBubble(text: "Morning! Two people are waiting on you.", fromAmika: true)
                ChatBubble(text: "Who?", fromAmika: false)

                AmikaSectionHeader(title: "Card")
                AmikaCard {
                    HStack {
                        Text("Sarah Lee").amikaFont(amikaOnWatch ? AmikaType.watchDigestName : AmikaType.phoneHeadline)
                            .foregroundStyle(colors.text)
                        Spacer()
                        Text("5m").amikaFont(AmikaType.chip).foregroundStyle(colors.textSecondary)
                    }
                    Text("Still on for tonight?").amikaFont(amikaOnWatch ? AmikaType.watchSnippet : AmikaType.phoneCallout)
                        .foregroundStyle(colors.textSecondary)
                    StatusChip(.needsReply)
                }

                AmikaSectionHeader(title: "States")
                Banner(.error, title: "Bridge offline", message: "Check the Mac is on. Last digest 1h ago.",
                       actionTitle: "Retry") { pressed += 1 }
                Banner(.info, title: "Watch not connected")
                SkeletonRow()
                EmptyState(symbol: AmikaSymbol.done, title: "All caught up", message: "Nothing needs you.")
            }
            .padding(amikaOnWatch ? AmikaSpacing.watchPadding : AmikaSpacing.phonePadding)
        }
        .amikaScreenBackground()
        .amikaHaptic(.selection, trigger: pressed)
        .accessibilityIdentifier("designShowcase")
    }

    @ViewBuilder private var chips: some View {
        StatusChip(.needsReply)
        StatusChip(.waiting)
        StatusChip(.done)
    }

    private var swatches: some View {
        let entries: [Swatch] = [Swatch(name: "Text", rgb: palette.text), Swatch(name: "Secondary", rgb: palette.textSecondary),
                                 Swatch(name: "Accent", rgb: palette.accentText), Swatch(name: "Danger", rgb: palette.danger),
                                 Swatch(name: "Warning", rgb: palette.warning), Swatch(name: "Success", rgb: palette.success)]
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: amikaOnWatch ? 70 : 100), spacing: AmikaSpacing.s)],
                         alignment: .leading, spacing: AmikaSpacing.s) {
            ForEach(entries, id: \.name) { swatch in
                let name = swatch.name, rgb = swatch.rgb
                VStack(alignment: .leading, spacing: AmikaSpacing.xxs) {
                    Text(name).amikaFont(AmikaType.chip).foregroundStyle(Color(rgb))
                    Text(String(format: "%.1f:1", Contrast.ratio(rgb, palette.background)))
                        .amikaFont(AmikaType.chip).foregroundStyle(Color(palette.textSecondary))
                }
                .padding(AmikaSpacing.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(palette.surface), in: .amikaCard(watch: amikaOnWatch))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct Swatch {
    let name: String
    let rgb: RGB
}

#Preview("Showcase") {
    DesignShowcase()
}
