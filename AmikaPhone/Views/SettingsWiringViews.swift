// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// phone-wiring: the Settings screens for what the Bridge client already does (spec 4.1, 16.2, 16.6, 20.2, 20.3,
// 21.4, 21.5; D-42, D-45). Rules and text: AmikaCore PhoneWiring.swift.
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import AmikaCore

/// A status line: title over value (as Settings' own rows), read as one element.
struct WiringStatusRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(value).font(.subheadline).foregroundStyle(.amikaText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// Under Settings > Bridge: the PC clock warning (spec 16.2), hints after a failed test, and "Bridge moved? Re-scan".
struct ConnectionHelpRows: View {
    let model: PhoneModel

    var body: some View {
        let wiring = model.wiring
        if let warning = wiring.clockWarning {
            Text(warning).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("clockWarning")
        }
        ForEach(wiring.trouble.hints, id: \.self) { hint in
            Text(hint).font(.footnote).foregroundStyle(.amikaText)
        }
        if let moved = wiring.movedPrompt {
            NavigationLink { PairingView(model: model) } label: { Text(moved).font(.body) }
                .accessibilityIdentifier("bridgeMovedLink")
        }
    }
}

/// Settings > Hourly: when Quiet Hours start and end (spec 4.1, US10).
struct QuietHoursLink: View {
    let model: PhoneModel

    var body: some View {
        NavigationLink { QuietHoursScreen(model: model) } label: {
            WiringStatusRow(title: "Quiet Hours times",
                            value: "\(model.settings.quietHours.start.text) to \(model.settings.quietHours.end.text)")
        }
        .accessibilityIdentifier("quietHoursLink")
    }
}

struct QuietHoursScreen: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Form {
            Section {
                Toggle("Quiet Hours", isOn: $model.settings.quietHours.enabled)
                DatePicker("Start", selection: start, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("quietHoursStart")
                DatePicker("End", selection: end, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("quietHoursEnd")
            } footer: {
                Text(model.settings.quietHours.note).foregroundStyle(.amikaText).accessibilityIdentifier("quietHoursNote")
            }
        }
        .onChange(of: model.settings) { model.pushSettings() }
        .amikaScreenBackground()
        .navigationTitle("Quiet Hours")
    }

    private var start: Binding<Date> {
        Binding(get: { model.settings.quietHours.start.date(on: Date(), calendar: .current) },
                set: { model.settings.quietHours.start = ClockTime(date: $0, calendar: .current) })
    }

    private var end: Binding<Date> {
        Binding(get: { model.settings.quietHours.end.date(on: Date(), calendar: .current) },
                set: { model.settings.quietHours.end = ClockTime(date: $0, calendar: .current) })
    }
}

/// Settings > Message sources > Accounts: each account's address and state, Reconnect, Disconnect (spec 16.6, 20.2).
struct MailAccountsScreen: View {
    let model: PhoneModel
    @State private var reconnecting: MessageSource?
    @State private var disconnecting: MessageSource?
    @State private var working = false
    @State private var note = ""
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        Form {
            ForEach(MailAccountRow.rows(model.wiring.mailSources)) { row in
                Section(amika: row.source.displayName) {
                    Text(row.detail).accessibilityIdentifier("mailAccount-\(row.source.rawValue)")
                    if row.needsReconnect {
                        Button(MailReconnect.title(row.source)) { reconnecting = row.source }
                            .accessibilityIdentifier("mailReconnect-\(row.source.rawValue)")
                    }
                    if row.canDisconnect {
                        // Palette danger on palette surface ("danger on surface", contrast-tested in AmikaCore), as
                        // Delete All: the system red on the system cell measured "Contrast nearly passed" (CI run
                        // 47076194160, wiring-mail-accounts, where the Disconnect buttons are the only coloured text).
                        Button(role: .destructive) { disconnecting = row.source } label: {
                            Text("Disconnect \(row.source.displayName)").foregroundStyle(Color(palette.danger))
                        }
                        .disabled(working)
                        .accessibilityIdentifier("mailDisconnect-\(row.source.rawValue)")
                    }
                }
                .listRowBackground(Color(palette.surface))
            }
            if let muted = model.wiring.mailSources?.mutedSenders, !muted.isEmpty {
                Section {
                    ForEach(muted, id: \.self) { sender in
                        Button(MutedSenders.unmuteTitle(sender)) { unmute(sender) }
                            .disabled(working)
                    }
                } header: {
                    Text(MutedSenders.title).foregroundStyle(.amikaText)
                } footer: {
                    Text(MutedSenders.note).foregroundStyle(.amikaText)
                }
            }
            if !note.isEmpty {
                Section { Text(note).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("mailAccountsNote") }
            }
        }
        .refreshable { await model.wiring.refreshMailSources() }
        .task { await model.wiring.refreshMailSources() }
        .amikaScreenBackground()
        .navigationTitle("Mail Accounts")
        .sheet(item: $reconnecting) { source in ReconnectSheet(model: model, source: source) }
        .alert("Disconnect \(disconnecting?.displayName ?? "")?", isPresented: asking, presenting: disconnecting) { source in
            Button("Disconnect", role: .destructive) { disconnect(source) }
            Button("Cancel", role: .cancel) {}
        } message: { source in
            Text(MailDisconnect.confirmation(source))
        }
    }

    private var asking: Binding<Bool> {
        Binding(get: { disconnecting != nil }, set: { if !$0 { disconnecting = nil } })
    }

    private func unmute(_ sender: String) {
        working = true
        Task {
            note = await model.wiring.unmute(sender)
            working = false
        }
    }

    private func disconnect(_ source: MessageSource) {
        working = true
        Task {
            note = await model.wiring.disconnect(source)
            working = false
        }
    }
}

/// Settings > Debug > Debug info (spec 21.4): statuses, times and versions, and a report to copy or share.
struct DebugScreen: View {
    let model: PhoneModel
    @State private var copied = false

    var body: some View {
        let snapshot = model.wiring.snapshot()
        let report = DebugReport.text(snapshot, now: Date())
        Form {
            Section(amika: "Status") {
                ForEach(DebugReport.rows(snapshot, now: Date())) { row in
                    WiringStatusRow(title: row.title, value: row.value)
                }
            }
            DiagnosticsSection(diagnostics: DeviceDiagnostics.shared)
            Section {
                Button("Copy Report", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = report
                    copied = true
                }
                .accessibilityIdentifier("copyReportButton")
                ShareLink("Share Report", item: report)
                    .accessibilityIdentifier("shareReportButton")
                if copied {
                    Text(DebugReport.copied).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("reportCopied")
                }
            } header: {
                Text("Report Bug").foregroundStyle(.amikaText)
            } footer: {
                Text(DebugReport.note).foregroundStyle(.amikaText)
            }
        }
        .refreshable { await model.wiring.loadDebug() }
        .task { await model.wiring.loadDebug() }
        // No bottom edge effect: with the tab bar hidden there is nothing for it to separate the list from, and it
        // faded the last rows into the background. The audit named them ('Outlook' Connected at y 783, 'Health
        // Context' at 831, 'Off' at 853 on an 874 pt screen, CI run 47269611206). Set before amikaScreenBackground's
        // hard style, so the closer modifier is this one.
        .scrollEdgeEffectHidden(true, for: .bottom)
        .amikaScreenBackground()
        .navigationTitle("Debug Info")
        // A pushed diagnostic page, as Lab: no tab bar, so no row sits under its glass. The audit failed element-less
        // contrast here with 'Outlook, Connected' across the bar's top edge (CI runs 47172303568, 47208824525).
        .toolbar(.hidden, for: .tabBar)
    }
}

/// Debug Info's crashes and hangs (task device-truth): what MetricKit handed this iPhone, in plain words. Share hands
/// the words and the payloads to the share sheet (the only way they leave); Delete removes them, as Delete All does.
struct DiagnosticsSection: View {
    let diagnostics: DeviceDiagnostics
    @State private var entries: [DiagnosticEntry] = []
    @State private var confirmDelete = false

    var body: some View {
        Section {
            ForEach(DiagnosticsText.rows(entries, now: Date())) { row in
                WiringStatusRow(title: row.title, value: row.value)
            }
            .accessibilityIdentifier("diagnosticsRow")
            if !entries.isEmpty {
                ShareLink(DiagnosticsText.shareButton, item: diagnostics.shareText())
                    .accessibilityIdentifier("shareDiagnosticsButton")
                Button(DiagnosticsText.deleteButton, systemImage: "trash", role: .destructive) { confirmDelete = true }
                    .accessibilityIdentifier("deleteDiagnosticsButton")
                    .confirmationDialog(DiagnosticsText.deleteButton, isPresented: $confirmDelete) {
                        Button(DiagnosticsText.deleteButton, role: .destructive) {
                            diagnostics.deleteAll()
                            entries = diagnostics.entries()
                        }
                    }
            }
        } header: {
            Text(DiagnosticsText.section).foregroundStyle(.amikaText)
        } footer: {
            Text(DiagnosticsText.note + " " + DiagnosticsText.watchNote).foregroundStyle(.amikaText)
        }
        .task { entries = diagnostics.entries() }
    }
}

/// What Export My Data hands to the share sheet: the Bridge's bytes, never written to disk by this app.
struct ExportFile: Transferable {
    let data: Data
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation<ExportFile>(exportedContentType: .data) { file in file.data }
            .suggestedFileName { file in file.name }
    }
}

/// Settings > Debug > Feedback & My Data (spec 21.5, 20.3). Export shows only when the Bridge says it can
/// (GET /debug `capabilities`): never a button that does nothing.
struct FeedbackScreen: View {
    let model: PhoneModel
    @State private var said = ""
    @State private var shouldSay = ""
    @State private var status = ""
    @State private var sending = false
    @State private var exporting = false
    @State private var exported: ExportFile?
    @State private var exportNote = ""

    var body: some View {
        Form {
            Section {
                TextField("What Amika said", text: $said, axis: .vertical)
                    .lineLimit(2...6)
                    .accessibilityIdentifier("feedbackSaid")
                TextField("What she should have said (optional)", text: $shouldSay, axis: .vertical)
                    .lineLimit(2...6)
                    .accessibilityIdentifier("feedbackShouldSay")
                // The pink primary button, not a plain Form button: disabled (nothing typed yet), the system button's
                // grey text failed Apple's contrast audit (CI run 47040633621); this one keeps onAccent text.
                AmikaButton("Send Feedback") { send() }
                    .disabled(sending || FeedbackForm.request(said: said, shouldSay: shouldSay) == nil)
                    .accessibilityIdentifier("sendFeedbackButton")
                    .listRowBackground(Color.clear)
                if !status.isEmpty {
                    Text(status).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("feedbackStatus")
                }
            } header: {
                Text("Send Feedback").foregroundStyle(.amikaText)
            } footer: {
                Text(FeedbackForm.intro).foregroundStyle(.amikaText)
            }
            if ExportData.isAvailable(model.wiring.debug) {
                Section {
                    Button(exporting ? "Exporting..." : ExportData.title) { export() }
                        .disabled(exporting)
                        .accessibilityIdentifier("exportDataButton")
                    if let exported {
                        ShareLink(item: exported, preview: SharePreview(exported.name)) { Text("Save or share \(exported.name)") }
                            .accessibilityIdentifier("exportShareLink")
                    }
                    if !exportNote.isEmpty {
                        Text(exportNote).font(.footnote).foregroundStyle(.amikaText)
                    }
                } footer: {
                    Text(ExportData.note).foregroundStyle(.amikaText)
                }
            }
        }
        .task { await model.wiring.loadCapabilities() }  // no connection test: only what the Bridge can do
        .amikaScreenBackground()
        .navigationTitle("Feedback & My Data")
    }

    private func send() {
        sending = true
        Task {
            let result = await model.wiring.sendFeedback(said: said, shouldSay: shouldSay)
            status = result.line
            if result.sent {
                said = ""
                shouldSay = ""
            }
            sending = false
        }
    }

    private func export() {
        exporting = true
        Task {
            let result = await model.wiring.export()
            exported = result.file.map { ExportFile(data: $0.data, name: $0.filename) }
            exportNote = result.line ?? ""
            exporting = false
        }
    }
}
