// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import UIKit
import AmikaCore

/// Settings > About & Debug > Lab > Device day (docs/LAB.md, "Device day"). Three steps on the user's own iPhone, with no
/// Mac and no Bridge: the scripted run, the pocket day, and "Copy report": numbers and codes only, pasted back to be
/// read by tools/device_day_report.py into the phone's bars (docs/PHONE_FIRST.md B6-B10).
struct DeviceDayView: View {
    @State private var progress = PhoneDeviceDay.shared.progress
    @State private var running = PhoneDeviceDay.shared.running
    @State private var pocketRunning = PhonePocket.shared.dayRunning
    @State private var report = ""
    @State private var copied: String?

    var body: some View {
        List {
            Section {
                Text("Measured on: \(PhoneDeviceDay.simulator ? "simulator, not the phone" : "this iPhone")")
                    .accessibilityIdentifier("deviceWhere")
                Text("Her speed, battery, heat and memory on this phone, as numbers only: never your words or hers.")
                    .font(.footnote)
            }
            Section(amika: "1. Scripted run") {
                Text("Ten made-up lines go through her mind, her voice and the crisis screen. It takes a few minutes: "
                     + "keep this screen open and the phone unlocked.")
                    .font(.footnote)
                Button(running ? "Running..." : "Run the 10 scripted turns") { start() }
                    .disabled(running)
                    .accessibilityIdentifier("deviceRunStart")
                Text(progress).accessibilityIdentifier("deviceRunProgress")
            }
            Section(amika: "2. Pocket day") {
                Text(pocketRunning ? "The pocket day is running" : "The pocket day is off")
                    .accessibilityIdentifier("devicePocketState")
                Text("Start it in the morning. Then lock the phone, keep it in your pocket and talk to her on the Watch "
                     + "through the day, at least 60 times, some of them hours apart. Come back here in the evening.")
                    .font(.footnote)
                if !pocketRunning {
                    Button("Start the pocket day") {
                        PhonePocket.shared.startDay()
                        pocketRunning = PhonePocket.shared.dayRunning
                    }
                    .accessibilityIdentifier("devicePocketStart")
                }
            }
            Section(amika: "3. Report") {
                Button("Copy report") { copy() }
                    .accessibilityIdentifier("deviceCopy")
                if let copied {
                    Text(copied).accessibilityIdentifier("deviceCopied")
                }
                Text("Paste it back in your message. It holds the app's build, her model's checksum, timings, counts, "
                     + "battery, heat and memory.")
                    .font(.footnote)
                if !report.isEmpty {
                    Text(report).font(.caption.monospaced()).lineLimit(24)
                        .accessibilityIdentifier("deviceReport")
                }
            }
        }
        .headerProminence(.increased)
        .navigationTitle("Device day")
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            PhonePocket.shared.sampleIfDue()
            pocketRunning = PhonePocket.shared.dayRunning
            progress = PhoneDeviceDay.shared.progress
        }
    }

    private func start() {
        running = true
        Task { @MainActor in
            await PhoneDeviceDay.shared.runScript { progress = PhoneDeviceDay.shared.progress }
            running = false
            progress = PhoneDeviceDay.shared.progress
        }
    }

    /// Copies the report and reads it back: the line says what the clipboard holds now, not what was meant to go in.
    private func copy() {
        PhonePocket.shared.sampleIfDue()
        let text = PhoneDeviceDay.shared.report()
        UIPasteboard.general.string = text
        report = text
        let back = UIPasteboard.general.string ?? ""
        let lines = back.split(separator: "\n").count
        copied = back == text ? "Copied: \(lines) lines, ready to paste" : "The copy did not work: try again"
    }
}
