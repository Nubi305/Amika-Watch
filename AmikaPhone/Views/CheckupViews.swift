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

    func run() { start(hands: false) }

    /// Test Her Hands: her hands' rows alone.
    func runHands() { start(hands: true) }

    private func start(hands: Bool) {
        guard !running else { return }
        running = true
        progress = hands ? CheckupProgress(done: 0, total: HandsAbility.allCases.count, step: HandsAbility.alarm.title)
            : CheckupProgress(done: 0, total: CheckupRunner.steps.count, step: CheckupRunner.steps[0])
        UIApplication.shared.isIdleTimerDisabled = true  // the screen stays awake for the run
        let runner = CheckupRunner(probes: PhoneCheckupProbes(), lastCheckup: PhoneCheckupFiles.store.lastAt)
        task = Task { @MainActor in
            let step: @Sendable (CheckupProgress) -> Void = { step in
                Task { @MainActor in CheckupModel.shared.progress = step }
            }
            self.finish(hands ? await runner.runHands(progress: step) : await runner.run(progress: step))
            await DayContextRelay.shared.refresh()  // held while a made-up event was in the calendar
        }
    }

    func cancel() { task?.cancel() }

    /// The newest report with her hands in it.
    var hands: CheckupStore.Entry? { entries.first { !$0.report.hands.isEmpty } }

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
                Text("She tests herself on this iPhone and your Watch with made-up lines: her mind, her voice, the crisis screen, the Watch, the files she needs, and each thing her hands do (below). About 5 to 10 minutes; keep the app open, here and on your Watch. Nothing of yours is used, and the report holds only numbers, her model's name and the versions.")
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
            hands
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

    /// Each thing her hands do, tried with a made-up item, and how it went (AmikaCore HandsCheck's rows).
    @ViewBuilder private var hands: some View {
        Section {
            Text("Each thing she can do, tried for real with a made-up item: set, read back from iOS, and taken away again. She adds a made-up alarm, timer, reminders, two calendar events, a contact and a place far out at sea, opens a message to no one and closes it, and asks Apple Maps for coffee near you. If your calendar or contacts are shared or synced, others may see the made-up one for a moment. She asks for no permission: one that is off is named here.")
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.amikaText)
            if !model.running {
                Button("Test Her Hands") { model.runHands() }
                    .accessibilityIdentifier("handsRun")
            }
            if let entry = model.hands, !model.running {
                ForEach(entry.report.hands, id: \.ability) { proof in
                    row(proof.ability.title.prefix(1).uppercased() + proof.ability.title.dropFirst(), proof.words)
                        .accessibilityIdentifier("hands.row.\(proof.ability.rawValue)")
                }
                if let left = entry.report.results.first(where: { $0.check == .handsLeft }) {
                    row("Made-up items left behind", left.value.map { String(Int($0)) } ?? "iOS did not answer")
                        .accessibilityIdentifier("hands.left")
                }
            }
        } header: {
            Text("Her hands").foregroundStyle(.amikaText)
        } footer: {
            if let entry = model.hands, !model.running {
                Text("Tested \(entry.at.formatted(date: .abbreviated, time: .shortened)).").foregroundStyle(.amikaText)
            }
        }
    }

    private func row(_ title: String, _ words: String) -> some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            Text(title).font(.headline).fixedSize(horizontal: false, vertical: true)
            Text(words).font(.footnote).foregroundStyle(.amikaText).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
