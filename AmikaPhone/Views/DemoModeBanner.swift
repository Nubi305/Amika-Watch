// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Spec 16.2: with no Bridge, the app still opens, with the banner "Demo Mode - Connect Bridge in Settings".
import SwiftUI
import AmikaCore

struct DemoModeBanner: View {
    var body: some View {
        Label { Text(DemoMode.banner).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "info.circle.fill") }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(Color.yellow.ignoresSafeArea(edges: .top))  // yellow behind the status bar too
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("demoModeBanner")
    }
}

extension View {
    /// The banner above this view, taking its own room: put it on a tab's root, outside its NavigationStack, so the
    /// navigation bar and its title lay out below the banner, not under it (a safe-area inset inside the stack was
    /// drawn over the bar, CI run 47091853132).
    func demoModeBanner(_ on: Bool) -> some View {
        VStack(spacing: 0) {
            if on { DemoModeBanner() }
            self
        }
    }
}
