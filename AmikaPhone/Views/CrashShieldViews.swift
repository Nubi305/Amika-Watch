// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// crash-shield's screens on the iPhone (docs/briefs/crash-shield.md steps 3 and 6):
// - the card at the next launch after a bad ending: what happened in one line, the whole report on request, and
//   Send report (the share sheet: it leaves the iPhone only where the person sends it) or Not now;
// - Safe Mode's banner above Home and Chat: what happened, "Try everything again", "Send report";
// - the reports list on Settings > About > Crashes and Hangs, each one viewable and sendable.
// Every word comes from AmikaCore (SafeMode, ShieldReportText, ShieldReport.summary/text).
import SwiftUI
import AmikaCore

/// The card, as a sheet over whatever is on screen.
struct CrashReportCard: View {
    let report: ShieldReport
    let fromTestFlight: Bool
    /// Done or Not now: the card closes. Never on Send's tap: that would close the sheet the share sheet is shown
    /// from in the same tap (review).
    let answered: () -> Void
    @State private var showsText = false
    /// The report with Apple's crash and hang payloads attached, read off the main thread once the card is up.
    @State private var attached: ShieldReport?
    /// Send report was tapped: the share sheet opened (whether it was sent there is the person's, unseen here).
    @State private var shareOpened = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(report.app == "Apple Watch" ? "On your Apple Watch: " + report.summary : report.summary)
                        .foregroundStyle(.amikaText)
                        .accessibilityIdentifier("crashCardSummary")
                } footer: {
                    Text(ShieldReportText.cardNote).foregroundStyle(.amikaText)
                }
                Section {
                    // A plain button and a row of its own (CI run 50728165119: a tap on a DisclosureGroup row in a
                    // Form never opened it under XCUITest).
                    Button {
                        withAnimation { showsText.toggle() }
                    } label: {
                        Label(ShieldReportText.reviewButton, systemImage: showsText ? "chevron.down" : "chevron.right")
                    }
                    .accessibilityIdentifier("crashCardReview")
                    if showsText {
                        Text((attached ?? report).text)
                            .font(.caption.monospaced())
                            .foregroundStyle(.amikaText)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("crashCardReportText")
                    }
                    ShareLink(item: (attached ?? report).text, subject: Text("Amika crash report"), preview: SharePreview("Amika crash report")) {
                        Label(ShieldReportText.sendButton, systemImage: "square.and.arrow.up")
                    }
                    .simultaneousGesture(TapGesture().onEnded {
                        shareOpened = true
                        PhoneCrashShield.shared.markSent(report.id)
                    })
                    .accessibilityIdentifier("crashCardSend")
                    Button(shareOpened ? ShieldReportText.doneButton : ShieldReportText.notNowButton, role: .cancel) { answered() }
                        .accessibilityIdentifier("crashCardNotNow")
                }
                if fromTestFlight {
                    Section { Text(ShieldReportText.testFlightNote).foregroundStyle(.amikaText) }
                }
            }
            .amikaScreenBackground()
            .navigationTitle(ShieldReportText.cardTitle)
            .navigationBarTitleDisplayMode(.inline)
        }
        .amikaTheme()
        .accessibilityIdentifier("crashReportCard")
        // Again when KSCrash's cause arrives for the same report (NativeCrashCatcher reads it just after launch).
        .task(id: "\(report.id) \(report.native?.pattern.rawValue ?? "-")") {
            attached = await PhoneCrashShield.shared.reportForSending(report)
        }
    }
}

/// `.crashShieldCard()`: the card while PhoneCrashShield offers a report.
private struct CrashShieldCardPresenter: ViewModifier {
    @Bindable var shield = PhoneCrashShield.shared
    /// The report the card on screen shows (for the swipe down, which says no more than "dismissed").
    @State private var shown: String?

    func body(content: Content) -> some View {
        // A swipe down answers it as Not now does (re-review: otherwise the card came back at every launch).
        content.sheet(item: $shield.offer, onDismiss: { shield.answered(shown) }) { report in
            CrashReportCard(report: report, fromTestFlight: shield.fromTestFlight) {
                shield.answered(report.id)
            }
            .onAppear { shown = report.id }
        }
    }
}

/// Safe Mode's banner, and a step-down said once (a guard set a subsystem aside after a crash in it).
struct SafeModeBanner: View {
    @Bindable var shield = PhoneCrashShield.shared

    var body: some View {
        if shield.safeMode {
            VStack(alignment: .leading, spacing: 8) {
                Label { Text(SafeMode.banner).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "shield.lefthalf.filled") }
                    .accessibilityIdentifier("safeModeText")
                HStack {
                    Button(SafeMode.tryAgainButton) { shield.tryEverythingAgain() }
                        .accessibilityIdentifier("safeModeTryAgain")
                    Spacer()
                    Button(SafeMode.sendReportButton) { shield.offerLastReport() }
                        .accessibilityIdentifier("safeModeSendReport")
                }
                .buttonStyle(.bordered)
                .tint(.black)
            }
            .font(.footnote.weight(.semibold))
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.black)
            .background(Color.yellow.ignoresSafeArea(edges: .top))  // as Demo Mode's banner: its contrast is audited
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("safeModeBanner")
        } else if let line = shield.announcements.first {
            HStack(alignment: .top) {
                Text(line).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("OK") { shield.dismissAnnouncements() }
            }
            .font(.footnote)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .foregroundStyle(.black)
            .background(Color.yellow.ignoresSafeArea(edges: .top))  // as Demo Mode's banner: its contrast is audited
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("stepDownNote")
        }
    }
}

extension View {
    /// The report card (step 6), on the app's root.
    func crashShieldCard() -> some View { modifier(CrashShieldCardPresenter()) }

    /// Safe Mode's banner above a tab's root, taking its own room (as demoModeBanner does).
    func safeModeBanner() -> some View {
        VStack(spacing: 0) {
            SafeModeBanner()
            self
        }
    }
}

/// Settings > About > Crashes and Hangs: every report kept on this iPhone (its own and the Watch's), newest first.
struct ShieldReportsSection: View {
    @Bindable var shield = PhoneCrashShield.shared
    @State private var reports: [ShieldReport] = []

    var body: some View {
        Section(amika: ShieldReportText.listTitle) {
            if reports.isEmpty {
                Text(ShieldReportText.none).foregroundStyle(.amikaText).accessibilityIdentifier("shieldReportsNone")
            }
            ForEach(reports) { report in
                NavigationLink {
                    ShieldReportScreen(stored: report)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(report.app) \(report.kind == .crash ? "crash" : "hang")" + (report.sent ? " (share opened)" : ""))
                        Text(report.summary).font(.caption).foregroundStyle(.amikaText)
                    }
                }
                .accessibilityIdentifier("shieldReport-\(report.id)")
            }
        }
        .task(id: shield.shelfRevision) { reports = shield.reports() }
    }
}

/// One report, whole, with Send report. Apple's payloads are attached when the screen opens (not per list row).
struct ShieldReportScreen: View {
    let stored: ShieldReport
    @State private var attached: ShieldReport?

    private var report: ShieldReport { attached ?? stored }

    var body: some View {
        Form {
            Section {
                ShareLink(item: report.text, subject: Text("Amika crash report"), preview: SharePreview("Amika crash report")) {
                    Label(ShieldReportText.sendButton, systemImage: "square.and.arrow.up")
                }
                .simultaneousGesture(TapGesture().onEnded { PhoneCrashShield.shared.markSent(report.id) })
                .accessibilityIdentifier("shieldReportSend")
            } footer: {
                Text(ShieldReportText.cardNote).foregroundStyle(.amikaText)
            }
            Section {
                Text(report.text)
                    .font(.caption.monospaced())
                    .foregroundStyle(.amikaText)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("shieldReportText")
            }
        }
        .amikaScreenBackground()
        .task { attached = await PhoneCrashShield.shared.reportForSending(stored) }
        .navigationTitle(report.summary)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Settings > About > Crashes and Hangs: each subsystem a crash stepped down on this build, in plain words, with Try
/// again (a crash in it again steps it down again). It comes back now, except her mind from the CPU rung: PhoneMind
/// reads where she may run once, at launch, so the graphics chip comes back at the next launch (review-59; the line
/// under it says so). Hidden while everything runs as usual.
struct ShieldStepDownSection: View {
    @State private var steps = ShieldStepDownSection.current()

    static func current() -> [ShieldReport.Step] {
        AppCrashShield.shared.guards.steppedDown.map { ShieldReport.Step(subsystem: $0.subsystem, level: $0.level) }
    }

    var body: some View {
        if !steps.isEmpty {
            Section {
                ForEach(steps, id: \.subsystem) { step in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(step.subsystem.stepDownNote(step.level) ?? "")
                            .foregroundStyle(.amikaText)
                            // her mind's line keeps crash-hunt's identifier
                            .accessibilityIdentifier(step.subsystem == .mind ? "mindCrashNote" : "stepDown-\(step.subsystem.rawValue)")
                        Button("Try again") {
                            AppCrashShield.shared.guards.tryAgain(step.subsystem)
                            if step.subsystem == .artPack { AliveArtLibrary.shared.reload() }
                            steps = ShieldStepDownSection.current()
                        }
                        .accessibilityIdentifier("tryAgain-\(step.subsystem.rawValue)")
                        if step.subsystem == .mind && step.level == .reduced {
                            Text("Her mind uses the graphics chip again from the next time you open Amika.")
                                .font(.footnote).foregroundStyle(.secondary)
                                .accessibilityIdentifier("tryAgainMindNextLaunch")
                        }
                    }
                }
            }
        }
    }
}
