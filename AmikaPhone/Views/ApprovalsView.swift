// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import AmikaCore

/// The approvals inbox on the iPhone (#3). Approve and Deny are explicit taps; nothing is ever approved for the user.
struct ApprovalsView: View {
    @Bindable var sparks: SparksModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let error = sparks.error { Text(error).foregroundStyle(.orange) }
                if sparks.openamika == "down" { Text("Amika's brain is offline - only Bridge approvals are listed") }
                if let note = sparks.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                if sparks.approvals.isEmpty { Text("Nothing to approve") }
                ForEach(sparks.approvals) { approval in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(approval.title).font(.headline)
                        Text(approval.detail).font(.footnote).foregroundStyle(.secondary)
                        HStack {
                            Button("Approve") { Task { _ = await sparks.decide(approval, .approve) } }
                                .buttonStyle(.borderedProminent)
                                .accessibilityIdentifier("approve-\(approval.id)")
                            Button("Deny", role: .destructive) { Task { _ = await sparks.decide(approval, .deny) } }
                                .buttonStyle(.bordered)
                                .accessibilityIdentifier("deny-\(approval.id)")
                        }
                        .disabled(sparks.busy.contains(approval.id))
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Approvals")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .refreshable { await sparks.refresh() }
            .task { await sparks.refresh() }
        }
    }
}
