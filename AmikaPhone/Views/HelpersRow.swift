// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import AmikaCore

/// The helpers row on the iPhone home (#8): what needs them, the jobs line, and each helper's status.
/// needs-you: one "Needs you: N" row replaces "N things to approve" (absent at 0); approvals answer in its list.
struct HelpersRow: View {
    let phone: PhoneModel
    @Bindable var sparks = SparksModel.shared
    @Bindable var navigator = AppNavigator.shared
    let needs = PhoneNeedsYou.shared
    @State private var showBoard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                if !HomeBisect.hides("approvals") {
                    NeedsYouRowButton(needs: needs)  // palette text on palette surface, contrast-tested (r2 B3)
                }
                if !HomeBisect.hides("sparks") {
                    Button { showBoard = true } label: {
                        Label(sparks.jobsSummary.line, systemImage: "sparkles")
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(AmikaCardButtonStyle())
                    .accessibilityIdentifier("sparksButton")
                    .accessibilityHint("Opens the Sparks board")
                }
            }
            if !sparks.helpers.isEmpty, !HomeBisect.hides("helpers") {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(sparks.helpers) { helper in
                        Label("\(helper.name): \(helper.status)",
                              systemImage: helper.connected && helper.enabled ? "circle.fill" : "circle")
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .sheet(isPresented: $navigator.needsYouShown) { NeedsYouView(needs: needs) }
        .sheet(isPresented: $showBoard) { SparksView(sparks: sparks) }
        .task {
            sparks.attach(phone)
            while !Task.isCancelled {
                await sparks.refresh()
                needs.refresh()  // the approvals as fetched, and reminders that came due, read now
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }
}
