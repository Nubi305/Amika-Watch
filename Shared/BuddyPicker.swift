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
    var onChoose: @MainActor @Sendable (HerLook) -> Void = { _ in }
    /// Called after an idle animation is chosen (the iPhone stores it in its settings and sends it to the Watch).
    var onChooseIdle: @MainActor @Sendable (BuddyIdle) -> Void = { _ in }
    var tile: CGFloat = 92

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// "A buddy" picked before any buddy is: the tiles show, her look stays hers until one is tapped.
    @State private var wantsBuddy = false
    /// The tile bouncing now: it grows, then springs back past its size and settles (an underdamped spring).
    @State private var bouncing: String?

    private var store: HerLookStore { HerLookStore.shared }
    private var showsBuddies: Bool { wantsBuddy || store.look != .amika }

    var body: some View {
        content.task(id: bouncing) { await settle() }
    }

    private var content: some View {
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
                idlePicker
            }
        }
    }

    /// Idle animation: Full, Gentle or Still (how often the buddy plays an idle beat, and its frame rate).
    private var idlePicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(BuddyIdle.settingTitle).font(.subheadline.weight(.semibold))
            Picker(BuddyIdle.settingTitle, selection: Binding(get: { store.idle }, set: { idle in
                store.chooseIdle(idle)
                onChooseIdle(idle)
            })) {
                ForEach(BuddyIdle.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("buddyIdlePicker")
            Text(BuddyIdle.footer).font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func tileView(_ buddy: Buddy) -> some View {
        let chosen = store.look.buddy == buddy
        Button {
            choose(.buddy(buddy))
            if !reduceMotion { bouncing = buddy.id }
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
                    .scaleEffect(bouncing == buddy.id ? 1.14 : 1)
                    .animation(.spring(response: 0.22, dampingFraction: 0.45), value: bouncing)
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

    /// Ends a bounce: the grown tile springs back (the spring's overshoot is the bounce). Main actor, as the view.
    private func settle() async {
        guard bouncing != nil else { return }
        try? await Task.sleep(for: .milliseconds(170))
        if !Task.isCancelled { bouncing = nil }
    }

    private func choose(_ look: HerLook) {
        store.choose(look)
        onChoose(look)
    }
}
