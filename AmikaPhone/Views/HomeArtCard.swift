// No art pack? (docs/briefs/alive-phone.md, step 5; AmikaCore ArtCard.) Home shows a gentle card once, "Bring her to
// life: import her art", with the steps and the import itself (the same as Settings' Import Her Art). Not Now, or a
// pack kept, ends it for good. Nothing shows in a care episode. She wanders, greets and answers touch with the drawn
// body either way.
import SwiftUI
import UniformTypeIdentifiers
import AmikaCore

/// Whether Home may show the card. UI tests keep Home as it was unless they pass `-AmikaArtCard` (HomeArtCardUITests):
/// the layout and audit tests measure Home without it.
@MainActor
enum HomeArtCardSwitch {
    static let enabled: Bool = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-AmikaArtCard") { return true }
        return !args.contains("-AmikaUITest")
    }()
}

/// Renders nothing unless the card shows (so it carries no modifier outside: check_guards
/// no_modifiers_on_views_that_may_be_empty).
struct HomeArtCard: View {
    @State private var sync = ArtPackSync.shared
    @AppStorage(ArtCard.doneKey) private var stored = false
    /// Dismissed in this launch (a launch argument's value for the key would hide a write until the next launch).
    @State private var dismissed = false
    @State private var picking = false
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let kept = !sync.keptTargets.isEmpty
        let done = ArtCard.done(dismissed: dismissed, packKept: kept, wasDone: stored)
        // A kept pack also ends it for good in ArtPackSync (it does not come back if the pack is removed later).
        if HomeArtCardSwitch.enabled, ArtCard.shows(packKept: kept, done: done, care: AliveCareSource.now) {
            card
        }
    }

    private var card: some View {
        let colors = palette.colors
        return VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            VStack(alignment: .leading, spacing: AmikaSpacing.xxs) {
                Text(ArtCard.title).amikaFont(AmikaType.phoneHeadline).foregroundStyle(colors.text)
                    .accessibilityAddTraits(.isHeader)
                Text(ArtCard.message).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: AmikaSpacing.xxs) {
                ForEach(Array(ArtCard.steps.enumerated()), id: \.offset) { index, step in
                    Text("\(index + 1). \(step)").amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("artCardSteps")
            Text(PackState.cardLine).amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("artCardStates")
            // Side by side, or one under the other at the accessibility sizes (one copy: no ViewThatFits).
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: AmikaSpacing.s) { buttons }
            } else {
                HStack(spacing: AmikaSpacing.s) { buttons }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AmikaSpacing.m)
        .background(Color(palette.surface), in: .amikaCard(watch: false))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("artCard")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.zip]) { result in
            guard case .success(let url) = result else { return }
            Task { await sync.importPack(from: url) }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button(ArtCard.importTitle) { picking = true }
            .amikaGlassButton()
            .disabled(sync.syncing)
            .accessibilityIdentifier("artCardImport")
        Button(ArtCard.dismissTitle) {
            dismissed = true
            stored = true
        }
        .frame(minHeight: AmikaSpacing.minTap)
        .accessibilityIdentifier("artCardDismiss")
    }
}
