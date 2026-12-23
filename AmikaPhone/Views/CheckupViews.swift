// Settings > About > Run her checkup (docs/briefs/checkup.md): she tests herself on this iPhone and the Watch with
// made-up lines, about 5 to 10 minutes, and shows a plain-text report to share with the lead. Nothing of the person's goes
// into it or comes out of it (AmikaCore Checkup*). Written on Linux; compiled by the macOS CI.
import AmikaCore
import SwiftUI
import UIKit

@MainActor
@Observable
final class CheckupModel {
    static let shared = CheckupModel()

    private(set) var running = false
    private(set) var progress: CheckupProgress?
    private(set) var entries: [CheckupStore.Entry] = []
    @ObservationIgnored private var task: Task<Void, Never>?

    private init() { entries = PhoneCheckupFiles.store.entries() }

    var latest: CheckupStore.Entry? { entries.first }

    func run() {
        guard !running else { return }
        running = true
        progress = CheckupProgress(done: 0, total: CheckupRunner.steps.count, step: CheckupRunner.steps[0])
        UIApplication.shared.isIdleTimerDisabled = true  // the screen stays awake for the run
        let runner = CheckupRunner(probes: PhoneCheckupProbes(), lastCheckup: PhoneCheckupFiles.store.lastAt)
        task = Task { @MainActor in
            let report = await runner.run { @Sendable step in
                Task { @MainActor in CheckupModel.shared.progress = step }
            }
            self.finish(report)
        }
    }

    func cancel() { task?.cancel() }

    private func finish(_ report: CheckupReport) {
        if discardRun {
            discardRun = false  // Delete All came during the run: its report is not kept
        } else {
            entries = PhoneCheckupFiles.store.add(report, at: Date())
        }
        running = false
        progress = nil
        task = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func deleteAll() {
        guard !running else { return }
        PhoneCheckupFiles.store.deleteAll()
        entries = []
    }

    /// The app's Delete All: a run in progress is cancelled and its report not kept, and the screen shows none.
    @ObservationIgnored private var discardRun = false

    func wipe() {
        if running {
            discardRun = true
            task?.cancel()
        }
        PhoneCheckupFiles.store.deleteAll()
        entries = []
    }
}

/// The row in Settings > About.
struct CheckupRow: View {
    var body: some View {
        NavigationLink("Run her checkup") { CheckupScreen() }
            .accessibilityIdentifier("checkupLink")
    }
}

struct CheckupScreen: View {
    @State private var model = CheckupModel.shared
    @State private var confirmDelete = false

    var body: some View {
        List {
            Section {
                Text("She tests herself on this iPhone and your Watch with made-up lines: her mind, her voice, the crisis screen, the Watch and the files she needs. About 5 to 10 minutes; keep the app open, here and on your Watch. Nothing of yours is used, and the report holds only numbers, her model's name and the versions.")
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.amikaText)
                if model.running {
                    if let p = model.progress {
                        ProgressView(value: Double(p.done), total: Double(max(1, p.total)))
                        Text("Checking \(p.step) (\(min(p.done + 1, p.total)) of \(p.total))")
                            .accessibilityIdentifier("checkupProgress")
                    }
                    Button("Cancel", role: .cancel) { model.cancel() }
                        .accessibilityIdentifier("checkupCancel")
                } else {
                    Button("Run her checkup") { model.run() }
                        .accessibilityIdentifier("checkupRun")
                }
            }
            if let latest = model.latest, !model.running {
                Section(amika: "Report") {
                    Text(latest.report.text)
                        .font(.footnote.monospaced())
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("checkupReport")
                    ShareLink("Share Report", item: latest.report.text)
                        .accessibilityIdentifier("checkupShare")
                }
            }
            if model.entries.count > 1 {
                Section(amika: "Earlier reports") {
                    ForEach(model.entries.dropFirst()) { entry in
                        NavigationLink(entry.at.formatted(date: .abbreviated, time: .shortened)) {
                            ScrollView {
                                Text(entry.report.text).font(.footnote.monospaced()).textSelection(.enabled).padding()
                            }
                            .toolbar { ShareLink(item: entry.report.text) }
                        }
                    }
                }
            }
            if !model.entries.isEmpty, !model.running {
                Section {
                    Button("Delete All Reports", role: .destructive) { confirmDelete = true }
                        .accessibilityIdentifier("checkupDeleteAll")
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle("Her checkup")
        // An alert, not a confirmationDialog: on iOS 26 the dialog is a popover from the button (CI run 50754007715
        // never found its button; DigestWiringViews met the same, run 47009983251), and an alert has a plain Cancel.
        .alert("Delete all checkup reports on this iPhone?", isPresented: $confirmDelete) {
            Button("Delete All Reports", role: .destructive) { model.deleteAll() }
            Button("Cancel", role: .cancel) {}
        }
    }
}
