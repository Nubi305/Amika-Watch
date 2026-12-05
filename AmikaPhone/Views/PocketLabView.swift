// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import UIKit
import AmikaCore

/// Settings > Debug > Lab > Pocket day (docs/LAB.md, "Pocket day"; docs/briefs/phone-pocket.md). While it runs,
/// every Watch Talk adds one record of numbers (PhonePocket); this screen shows B7-B10 from them and exports the day
/// as JSON: numbers and fixed codes only, never his words or her replies (AmikaCore PocketLabTests).
struct PocketLabView: View {
    @State private var summary = PhonePocket.shared.day?.summary()
    @State private var running = PhonePocket.shared.dayRunning
    @State private var exported: ExportFile?

    var body: some View {
        List {
            Section {
                Text(running ? "The pocket day is running" : "The pocket day is off")
                    .accessibilityIdentifier("pocketHeadline")
                Text("Talk to her on the Watch through the day: phone locked in your pocket, unlocked, after hours "
                     + "away. Each Talk records timings, the engine, heat, battery and memory. Never your words or hers.")
                    .font(.footnote)
                if running {
                    Button("Stop and clear the day", role: .destructive) {
                        PhonePocket.shared.stopDay()
                        refresh()
                    }
                    .accessibilityIdentifier("pocketStop")
                } else {
                    Button("Start the pocket day") {
                        PhonePocket.shared.startDay()
                        refresh()
                    }
                    .accessibilityIdentifier("pocketStart")
                }
            }
            Section("B7-B10") {
                ForEach(PocketDayText.lines(summary ?? PocketDay(startedAt: 0).summary()), id: \.id) { line in
                    Text(line.text).font(.body).accessibilityIdentifier(line.id)
                }
            }
            Section("Export") {
                Button("Export the day as JSON") { exported = makeExport() }
                    .disabled(!running)
                    .accessibilityIdentifier("pocketExport")
                if let exported {
                    ShareLink(item: exported.url) {
                        Text("Share pocket-day.json").fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityIdentifier("pocketShare")
                    // The file's own text, for the UI test that no word of his is in it (numbers and codes only).
                    Text(exported.text).font(.caption.monospaced()).lineLimit(12)
                        .accessibilityIdentifier("pocketJSON")
                }
            }
            Section("This build") {
                Text(engineLine()).font(.footnote).accessibilityIdentifier("pocketPlan")
                Text(entitlementLine()).font(.footnote).accessibilityIdentifier("pocketEntitlements")
                Text(PhonePocket.shared.uiTestLine).font(.footnote).accessibilityIdentifier("pocketTasks")
            }
        }
        .headerProminence(.increased)
        .navigationTitle("Pocket day")
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            PhonePocket.shared.sampleIfDue()
            refresh()
        }
    }

    private struct ExportFile {
        var url: URL
        var text: String
    }

    private func refresh() {
        running = PhonePocket.shared.dayRunning
        summary = PhonePocket.shared.day?.summary()
    }

    private func makeExport() -> ExportFile? {
        guard let data = PhonePocket.shared.exportJSON() else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pocket-day.json")
        // Readable while the phone is locked after its first unlock, like the rest of the app's files.
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return ExportFile(url: url, text: String(decoding: data, as: UTF8.self))
    }

    private func engineLine() -> String {
        let plan = PocketPolicy.plan(PhonePocket.shared.conditions())
        return "If a Talk came now: \(plan.engine.rawValue), \(plan.threads) threads (\(plan.why.joined(separator: ", ")))"
    }

    private func entitlementLine() -> String {
        let e = PhonePocket.entitlements
        let memory = e.contains(.increasedMemoryLimit) ? "signed" : "not signed"
        let inference = e.contains(.backgroundInference) ? "signed" : "not signed"
        return "Increased memory limit: \(memory). Background inference: \(inference)."
    }
}
