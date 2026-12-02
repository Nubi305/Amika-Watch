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
                if let badge = model.summary.badge {
                    Text("\(badge) to approve").font(.caption2).foregroundStyle(.orange)
                }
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
                    Text(approval.title).font(.footnote)
                }
            }
            if let note = model.note {
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .onAppear { model.refresh() }
    }
}
