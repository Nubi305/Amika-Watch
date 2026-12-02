// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import AmikaCore

/// The helpers row on the iPhone home (#8): approvals to do, the jobs line, and each helper's status.
struct HelpersRow: View {
    let phone: PhoneModel
    @Bindable var sparks = SparksModel.shared
    @State private var showApprovals = false
    @State private var showBoard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Button { showApprovals = true } label: {
                    Label(sparks.summary.spoken, systemImage: "checkmark.seal")
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(.primary)  // full-contrast text (the app tint is a light pink)
                .accessibilityIdentifier("approvalsButton")
                Button { showBoard = true } label: {
                    Label(sparks.jobsSummary.line, systemImage: "sparkles")
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(.primary)
                .accessibilityIdentifier("sparksButton")
                .accessibilityHint("Opens the Sparks board")
            }
            if !sparks.helpers.isEmpty {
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
        .sheet(isPresented: $showApprovals) { ApprovalsView(sparks: sparks) }
        .sheet(isPresented: $showBoard) { SparksView(sparks: sparks) }
        .task {
            sparks.attach(phone)
            while !Task.isCancelled {
                await sparks.refresh()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }
}
