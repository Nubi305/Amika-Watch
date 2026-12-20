// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Her look (docs/briefs/first-run.md): one Files picker, .zip only, for every way in (the setup step, Home's card,
// Settings > Appearance > Import Her Art), each running the same import: ArtPackSync.importPack, which runs AmikaCore
// ArtPackImport with all of its checks off the main thread. The zip is data: nothing here reads it. Every word is
// AmikaCore HerLookText; nothing names or describes the private art (D-009). On a device: not measured here (the
// picker's look, an import of a real pack).
import SwiftUI
import AmikaCore

extension View {
    /// The Files picker for her art pack, .zip only. A picked file goes through ArtPackSync.importPack, the one
    /// import; `done` hears whether a pack is kept from it (false: refused or failed, `ArtPackSync.lastProblem` says
    /// why in the importer's own sentence).
    func herLookPicker(isPresented: Binding<Bool>, done: @escaping @MainActor (Bool) -> Void = { _ in }) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: [.zip]) { result in
            guard case .success(let url) = result else { return }
            Task { @MainActor in done(await ArtPackSync.shared.importPack(from: url)) }
        }
    }
}

/// Home: "This is the stand-in look." with Add her look, while no pack is kept. Don't show again hides it for good
/// (until Delete All); a kept pack takes it away.
struct HerLookHomeCard: View {
    @AppStorage(HerLookCard.dismissedKey) private var dismissed = false
    @State private var picking = false
    private var sync: ArtPackSync { .shared }
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        if HerLookCard.shows(packKept: !sync.keptTargets.isEmpty, dismissed: dismissed,
                             firstRunOnScreen: PhoneOnboarding.shared.isOnScreen) {
            AmikaCard {
                AmikaSectionHeader(title: HerLookText.title, symbol: "paintpalette")
                Text(HerLookText.homeCard)
                    .amikaFont(AmikaType.phoneHeadline)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("herLookCardLine")
                Text(HerLookText.homeCardDetail)
                    .amikaFont(AmikaType.phoneCallout)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                if sync.importing {
                    Text(HerLookText.adding)
                        .amikaFont(AmikaType.phoneCallout)
                        .foregroundStyle(palette.colors.text)
                        .accessibilityIdentifier("herLookCardAdding")
                } else if let problem = sync.lastProblem {
                    Text(problem)  // the importer's own sentence
                        .amikaFont(AmikaType.phoneCallout)
                        .foregroundStyle(palette.colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("herLookCardProblem")
                }
                AmikaButton(HerLookText.add, systemImage: "folder") { picking = true }
                    .disabled(sync.syncing)
                    .accessibilityIdentifier("herLookCardAdd")
                CardSecondaryButton(title: HerLookText.dismiss, fullWidth: true) { dismissed = true }
                    .accessibilityIdentifier("herLookCardDismiss")
            }
            // A container of its own: the card's id on the stack alone was given to every text and button in it
            // (probe run 50571298163: herLookCardLine not found, every text read id='herLookCard').
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("herLookCard")
            .herLookPicker(isPresented: $picking)
        }
    }
}

/// Settings > Appearance: where her look comes from, Import Her Art and removing it (ArtPackRow), and the Live2D
/// switch. First in the group: people look for her look under Appearance.
struct HerLookSettingsSection: View {
    var body: some View {
        Section {
            ArtPackRow()
            Live2DToggle()
        } header: {
            Text(HerLookText.title)
        } footer: {
            Text(HerLookText.settingsFooter)
                .foregroundStyle(.amikaText)
        }
    }
}
