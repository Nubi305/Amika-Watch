// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import SwiftUI
import AmikaCore

/// The morning greeting (docs/MOMENTS.md, V15_DESIGN section 6): the time, last night's sleep (only with Health
/// Context on), what needs a reply and the first approval, in her words when her brain is up, else a fixed line.
/// Opened from the home row it is on demand and not counted; the first wrist raise after quiet hours end brings it
/// as a moment (counted by the Bridge's scheduler). No Bridge: the time alone, from the Watch.
struct MorningView: View {
    @Bindable var moments = MomentsWatch.shared
    @State private var confirmingForget = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                if let text = moments.morningText {
                    AmikaCard {
                        Text(text)
                            .amikaFont(AmikaType.watchAmika)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("morningText")
                    }
                } else {
                    SkeletonRow()
                        .accessibilityElement()
                        .accessibilityLabel("Loading the morning")
                }
                NavigationLink { BreathingView() } label: {
                    Label("Breathe", systemImage: "wind").frame(maxWidth: .infinity)
                }
                .buttonStyle(AmikaPrimaryButtonStyle())
                .accessibilityIdentifier("morningBreathe")
                // The moments alone (the Watch's Delete All, WatchViewModel.wipeThisWatch, clears them with everything
                // else): when moments were shown, asks still out and the health note's "seen" flag.
                Button("Forget moments", role: .destructive) { confirmingForget = true }
                    .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                    .accessibilityIdentifier("forgetMoments")
            }
            .padding(.horizontal, AmikaSpacing.watchPadding)
        }
        .navigationTitle("Morning")
        .confirmationDialog("Forget when moments were shown, and that you saw the health note?",
                            isPresented: $confirmingForget, titleVisibility: .visible) {
            Button("Forget", role: .destructive) { moments.wipe(); moments.openMorning() }
        }
        .onAppear { moments.openMorning() }
    }
}

/// Breathe and Morning on the Watch home, plus the sheet for a moment that arrives (stress, bedtime, morning).
struct MomentsHomeRow: View {
    @Bindable var moments = MomentsWatch.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HStack(spacing: AmikaSpacing.s) {
            NavigationLink { BreathingView() } label: {
                Label("Breathe", systemImage: "wind").frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
            }
            .accessibilityIdentifier("breatheRow")
            NavigationLink { MorningView() } label: {
                Label("Morning", systemImage: "sun.max").frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
            }
            .accessibilityIdentifier("morningRow")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { moments.wristRaised() }
        }
        // `item:` keeps the moment on the sheet while it slides away; an `if let` inside went blank (swiftui-pro round 3).
        .sheet(item: Binding(get: { moments.presented }, set: { if $0 == nil { moments.dismiss() } })) { push in
            NavigationStack { MomentSheet(push: push) }
        }
    }
}

/// A moment on screen: the disclaimer first (once, before the first stress check-in), then her line and Breathe.
struct MomentSheet: View {
    let push: MomentPush
    @Bindable var moments = MomentsWatch.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                if moments.showingDisclaimer {
                    AmikaCard {
                        Text(MomentText.healthDisclaimer)
                            .amikaFont(AmikaType.watchSnippet)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("healthDisclaimer")
                    }
                    AmikaButton("OK") { moments.acknowledgeDisclaimer() }
                        .accessibilityIdentifier("disclaimerOK")
                } else {
                    Text(push.text)
                        .amikaFont(AmikaType.watchAmika)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("momentText")
                    if push.kind == .morning {
                        AmikaButton("OK") { moments.dismiss() }
                    } else {
                        NavigationLink { BreathingView { moments.dismiss() } } label: {
                            Label("Breathe", systemImage: "wind").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(AmikaPrimaryButtonStyle())
                        .accessibilityIdentifier("momentBreathe")
                        AmikaButton("Not now", kind: .secondary) { moments.dismiss() }
                            .accessibilityIdentifier("momentNotNow")
                    }
                }
            }
            .padding(.horizontal, AmikaSpacing.watchPadding)
        }
    }
}
