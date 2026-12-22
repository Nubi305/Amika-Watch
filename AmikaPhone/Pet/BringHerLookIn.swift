// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// "Bring her look in" (docs/briefs/one-look.md step 1): over the placeholder on Home while nothing of hers is
// imported. One tap to Import Her Art or Import Her 3D Model, the same imports as in Settings (ArtPackSync,
// Her3DModel). It says why when a file is refused, and goes when her look is in.
import SwiftUI
import UniformTypeIdentifiers
import AmikaCore

/// Home's place for it: over the upper part of the placeholder, held still while the glow wanders, so a touch on the
/// middle of her is still a touch on her (TouchReply). One prompt at a time: not while the art card shows
/// (HomeArtCard), and none in care. Renders nothing otherwise, so it carries no modifier outside (check_guards
/// no_modifiers_on_views_that_may_be_empty).
struct HomeBringHerLookIn: View {
    /// Her height on Home.
    let size: CGFloat
    @AppStorage(ArtCard.doneKey) private var cardDone = false

    var body: some View {
        let care = AliveCareSource.now
        let card = HomeArtCardSwitch.enabled
            && ArtCard.shows(packKept: !ArtPackSync.shared.keptTargets.isEmpty, done: cardDone, care: care)
        if BringHerLookIn.offered, !card, !care {
            BringHerLookIn().padding(.top, size * 0.14)
        }
    }
}

struct BringHerLookIn: View {
    private enum Kind { case art, model }

    @State private var kind = Kind.art
    @State private var picking = false
    private var art: ArtPackSync { .shared }
    private var model: Her3DModel { .shared }

    /// Nothing of hers is on this iPhone, or her art pack is and can't be read. (Imported but set aside after a crash:
    /// the crash shield's banner says so.)
    static var offered: Bool {
        guard HerLookSource.now(on: .home).look == .placeholder else { return false }
        return AliveArtLibrary.shared.damaged || (ArtPackSync.shared.keptTargets.isEmpty && !Her3DModel.shared.kept)
    }

    var body: some View {
        VStack(spacing: AmikaSpacing.xs) {
            Menu {
                Button(HerLookText.importArt) { pick(.art) }
                Button(HerLookText.import3D) { pick(.model) }
            } label: {
                HStack(spacing: AmikaSpacing.xs) {
                    Image(systemName: "square.and.arrow.down").accessibilityHidden(true)
                    Text(working ?? HerLookText.bringIn).fixedSize(horizontal: false, vertical: true)
                }
            }
            .buttonStyle(AmikaPrimaryButtonStyle())
            .disabled(working != nil)
            .accessibilityIdentifier("bringHerLookIn")
            if working == nil, let problem = problem ?? (AliveArtLibrary.shared.damaged ? HerLookText.damaged : nil) {
                Text(problem)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(.amikaText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("bringHerLookInProblem")
            }
        }
        .padding(.horizontal, AmikaSpacing.l)
        // One importer for both: two on one view would leave only the last working.
        .fileImporter(isPresented: $picking, allowedContentTypes: kind == .art ? [.zip] : Her3DModelTypes.all) { result in
            guard case .success(let url) = result else { return }
            let kind = kind
            Task {
                switch kind {
                case .art: await art.importPack(from: url)
                case .model: await model.importModel(from: url)
                }
            }
        }
    }

    private var working: String? { model.working ?? (art.importing ? "Importing her art…" : nil) }
    private var problem: String? { kind == .art ? art.lastProblem : model.lastResult }

    private func pick(_ kind: Kind) {
        self.kind = kind
        picking = true
    }
}
