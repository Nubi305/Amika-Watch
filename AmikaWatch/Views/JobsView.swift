// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import AmikaCore

/// "3 jobs, 1 needs you" on the Watch home (docs/V15_DESIGN.md section 3). Opens JobsView.
struct JobsHomeRow: View {
    @Bindable var model = ApprovalsWatchModel.shared

    var body: some View {
        NavigationLink { JobsView(model: model) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label(model.jobs.line, systemImage: "sparkles").font(.footnote)
                // needs-you: the approvals count is in the one "Needs you" row above, not counted twice here
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("jobsRow")
    }
}

/// The current helper job, with Stop (#25), plus the approvals still open.
struct JobsView: View {
    @Bindable var model: ApprovalsWatchModel

    var body: some View {
        List {
            Section {
                Text(model.jobs.line).accessibilityIdentifier("jobsLine")
                if let job = model.jobs.current {
                    VStack(alignment: .leading) {
                        Text(job.server).font(.caption2).foregroundStyle(.secondary)
                        Text(job.task).font(.footnote).lineLimit(3)
                    }
                    Button("Stop", role: .destructive) { model.stopCurrentJob() }
                        .accessibilityIdentifier("stopJob")
                }
            }
            Section("Approvals") {
                if model.queue.open.isEmpty { Text("Nothing to approve") }
                ForEach(model.queue.open) { approval in
                    // needs-you: a card that left the screen opens again from here (the card's own Hold and Deny)
                    Button { model.reopen(approval.id) } label: { Text(approval.title).font(.footnote) }
                        .accessibilityHint("Opens its card again")
                        .accessibilityIdentifier("reopen-\(approval.id)")
                }
            }
            if let note = model.note {
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .onAppear { model.refresh() }
        .overlay { ApprovalOverlay() }  // needs-you: a reopened card shows over this pushed screen
    }
}
