// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Settings > Her look (docs/briefs/buddies.md step 2): "Amika" (the default, her own look) or "A buddy", then the
// buddies as big tiles with their names. Choosing one gives it a little bounce (none under Reduce Motion) and changes
// her look everywhere at once (HerLookStore). VoiceOver reads each buddy's name and a short description, and which
// one is chosen. Used by the iPhone's Settings and the Mac's.
import SwiftUI
import AmikaCore

struct HerLookPicker: View {
    /// Called after the choice is stored (the iPhone sends it to the Watch).
    var onChoose: @MainActor (HerLook) -> Void = { _ in }
    var tile: CGFloat = 92

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// "A buddy" picked before any buddy is: the tiles show, her look stays hers until one is tapped.
    @State private var wantsBuddy = false
    /// Each tile's bounces so far (a tap on a tile bounces it once).
    @State private var bounces: [String: Int] = [:]

    private var store: HerLookStore { HerLookStore.shared }
    private var showsBuddies: Bool { wantsBuddy || store.look != .amika }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker(HerLookText.title, selection: Binding(get: { showsBuddies }, set: { buddy in
                wantsBuddy = buddy
                if !buddy { choose(.amika) }
            })) {
                Text(HerLookText.amika).tag(false)
                Text(HerLookText.aBuddy).tag(true)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("herLookPicker")
            if showsBuddies {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tile + 8), spacing: 12)], spacing: 14) {
                    ForEach(BuddyCatalog.all) { buddy in
                        tileView(buddy)
                    }
                }
                .accessibilityIdentifier("buddyGrid")
            }
        }
    }

    @ViewBuilder
    private func tileView(_ buddy: Buddy) -> some View {
        let chosen = store.look.buddy == buddy
        Button {
            choose(.buddy(buddy))
            if !reduceMotion { bounces[buddy.id, default: 0] += 1 }
        } label: {
            VStack(spacing: 6) {
                BuddyDrawing(buddy: buddy, frame: BuddyMotion.still(.happy), size: tile)
                    .overlay {
                        RoundedRectangle(cornerRadius: tile * 0.24, style: .continuous)
                            .strokeBorder(chosen ? Color.accentColor : .clear, lineWidth: 3)
                    }
                    .overlay(alignment: .topTrailing) {
                        if chosen {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.accentColor)
                                .padding(4)
                        }
                    }
                    .phaseAnimator([1.0, 1.14, 0.96], trigger: bounces[buddy.id, default: 0]) { @Sendable content, scale in
                        content.scaleEffect(scale)
                    } animation: { @Sendable _ in
                        .spring(response: 0.18, dampingFraction: 0.55)
                    }
                Text(buddy.name)
                    .font(.system(.headline, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(buddy.spoken)
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("buddy_\(buddy.id)")
    }

    private func choose(_ look: HerLook) {
        store.choose(look)
        onChoose(look)
    }
}
