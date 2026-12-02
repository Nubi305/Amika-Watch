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
            .background(Color.yellow)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("demoModeBanner")
    }
}

extension View {
    func demoModeBanner(_ on: Bool) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            if on { DemoModeBanner() }
        }
    }
}
