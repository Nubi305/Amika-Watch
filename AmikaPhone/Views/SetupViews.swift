// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// The Setup card (docs/briefs/easy-setup.md): one source of truth, AmikaCore SetupStatus, read through PhoneSetup.
// Rows: Her mind, Apple Watch, Mac (optional), and for a sideloaded build the expiry. Each row is a state in words plus
// at most one action. On Home until her mind and the Watch are done or it is hidden; Settings > Setup always has it.
// Every text wraps at the largest text size (one column, no fixed heights).
import SwiftUI
import UIKit
import AmikaCore

extension PhoneSetup {
    /// What a row's action does. The sheets (her mind's card, the Mac, renewing) are shown by the view holding them.
    func perform(_ action: SetupAction) {
        switch action {
        case .downloadMind, .resumeMind, .allowCellular:
            sheet = .mind  // size and licence on her mind's own card (D-290), then its Download / Resume / cellular
        case .retryMind:
            // A full disk stopped it: look at the space again first, and retry only when it fits (review E2).
            refreshFreeSpace()
            if case .failed(.disk) = mind, inputs.spaceShortBy != nil { return }
            MindDownload.shared.retry()
        case .checkSpace:
            refreshFreeSpace()
        case .pairWatch, .installOnWatch:
            // The iPhone's Watch app (pairing, and Available Apps for installing Amika on the Watch).
            if let url = URL(string: SetupWatchInstall.appURL) { UIApplication.shared.open(url) }
        case .helloAgain:
            sayHello(again: true)
        case .addMac:
            sheet = .mac
        case .renewInstall:
            sheet = .renew
        case .turnOnEverything:
            sheet = .abilities  // real tasks step 3: the same screen as Settings > What she can do, its walk started
        }
    }
}

enum SetupSheet: String, Identifiable {
    /// `all`: Home's short card's Show all, the whole card (at accessibility text sizes). `memory`: Bring her memory
    /// from a file (KeepMemoryViews.swift), its file picker and passphrase inside.
    case mind, mac, renew, all, memory, abilities
    var id: String { rawValue }
}

/// The card: a header, one block per row, and on Home a Hide button.
struct SetupCard: View {
    let model: PhoneModel
    var onHome = false
    @Bindable private var setup = PhoneSetup.shared
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Home's card stays alive in its tab while Settings > Setup shows another: both bound to `setup.sheet`, the
    /// hidden tab's card presented too and Settings' Add my Mac opened nothing (probe 47610355484). Only the card in
    /// the selected tab shows the sheet.
    private var shownSheet: Binding<SetupSheet?> {
        let mine: PhoneTab = onHome ? .amika : .settings
        return Binding(get: { AppNavigator.shared.tab == mine ? setup.sheet : nil },
                       set: { setup.sheet = $0 })
    }

    var body: some View {
        let status = setup.status
        // ship-fix 9: once her mind is ready, what is left (the Watch) is one line on Home that opens the whole card,
        // where its row can be acted on; the card itself no longer fills half of Home for days.
        let folded = onHome ? status.homeLine : nil
        AmikaCard {
            if let folded {
                foldedLine(folded)
            } else {
            AmikaSectionHeader(title: "Setup", symbol: "checklist")
            // At accessibility sizes Home shows a short card: the row the user is on and Show all (about 2100 pt for
            // the whole card at the largest size, run 1035cf2). Settings > Setup always shows every row.
            let short = onHome && typeSize.isAccessibilitySize
            let rows = short ? status.firstUnfinished.map { [$0] } ?? [] : status.rows
            ForEach(rows, id: \.id) { row in
                SetupRowView(row: row, primary: status.primary == row.action && row.action != nil)
            }
            if !short { KeepMemorySetupRow() }  // only while her memory is empty: a fresh install
            if short {
                CardSecondaryButton(title: "Show all") { setup.sheet = .all }
                    .accessibilityIdentifier("setupCardShowAll")
            }
            if onHome {
                CardSecondaryButton(title: "Hide") { setup.dismissedFromHome = true }
                    .accessibilityHint("Settings, Setup still has it")
                    .accessibilityIdentifier("setupCardHide")
            }
            }  // not folded
        }
        .sheet(item: shownSheet) { sheet in
            NavigationStack {
                Group {
                    switch sheet {
                    case .mind: MindDownloadScreen()
                    case .mac: MacAddScreen(model: model)
                    case .renew: Form { SideloadExpiryWarning(); SideloadExpiryRow() }.amikaScreenBackground()
                    case .all: SetupScreen(model: model)  // its card shows no sheet of its own here (not the tab's)
                    case .memory: KeepMemoryImportScreen(opened: nil)
                    case .abilities: AgentToolsScreen(startsWalk: true)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { setup.sheet = nil }.accessibilityIdentifier("setupSheetDone")
                    }
                }
            }
        }
    }
}

extension SetupCard {
    /// ship-fix 9: Home's one line once her mind is ready: what is left, a tap away from the whole card, and Hide.
    fileprivate func foldedLine(_ line: String) -> some View {
        HStack(alignment: .center, spacing: AmikaSpacing.s) {
            Button { PhoneSetup.shared.sheet = .all } label: {
                Label(line, systemImage: "applewatch")
                    .amikaFont(AmikaType.phoneBody)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityHint("Opens Setup")
            .accessibilityIdentifier("setupCardShowAll")
            Button("Hide") { PhoneSetup.shared.dismissedFromHome = true }
                .amikaFont(AmikaType.phoneBody)
                .frame(minHeight: 44)
                .accessibilityHint("Settings, Setup still has it")
                .accessibilityIdentifier("setupCardHide")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("setupHomeLine")
    }
}

private struct SetupRowView: View {
    let row: SetupRow
    let primary: Bool
    @Environment(\.amikaPalette) private var palette

    private var symbol: String {
        switch row.state {
        case .done: AmikaSymbol.done
        case .inProgress, .waiting: AmikaSymbol.waiting
        case .needsAction: "exclamationmark.circle"
        case .optional, .notApplicable: "minus.circle"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            Label {
                Text(row.title)
                    .amikaFont(AmikaType.phoneHeadline)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: symbol).foregroundStyle(palette.colors.text).accessibilityHidden(true)
            }
            .accessibilityAddTraits(.isHeader)
            Text(row.line)
                .amikaFont(AmikaType.phoneBody)
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("setupLine-\(row.id.rawValue)")
            if row.id == .mind { MindProgressBar() }
            if let action = row.action {
                Group {
                    if primary {
                        AmikaButton(action.title, fullWidth: false) { PhoneSetup.shared.perform(action) }
                    } else {
                        CardSecondaryButton(title: action.title) { PhoneSetup.shared.perform(action) }
                    }
                }
                .accessibilityIdentifier("setupAction-\(row.id.rawValue)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AmikaSpacing.xs)
    }
}

/// A secondary action on the opaque card surface: AmikaCardButtonStyle (palette text on palette surface, in the
/// contrast proof), not glass, which Apple's audit failed on this card (CI run 47595983857: 1.73:1 in dark mode).
struct CardSecondaryButton: View {
    let title: String
    var systemImage: String?
    /// As wide as its container (the Lite line's Download at the accessibility sizes).
    var fullWidth = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AmikaSpacing.xs) {
                if let systemImage { Image(systemName: systemImage).accessibilityHidden(true) }
                Text(title).fixedSize(horizontal: false, vertical: true)
            }
            .amikaFont(AmikaType.phoneHeadline)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: AmikaSpacing.minTap)
        }
        .buttonStyle(AmikaCardButtonStyle())
    }
}

/// Her mind's progress as a bar while it downloads (the words are the row's line).
private struct MindProgressBar: View {
    private var download: MindDownload { .shared }

    var body: some View {
        if let done = download.done, download.total > 0, !download.ready {
            ProgressView(value: Double(done), total: Double(download.total))
                .accessibilityHidden(true)  // the row's line says the percent
        }
    }
}

/// Home: the card until her mind and the Watch are done (or Hide), and "Her mind is ready" once when it lands.
struct SetupHomeCard: View {
    let model: PhoneModel
    private var setup: PhoneSetup { .shared }
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if setup.mindReadyNotice {
            // At accessibility sizes the title and OK only: with her sentence the notice and the Setup card spanned
            // 2117 pt at the largest size (run 47627209142), about four screens before Home's card ends. VoiceOver
            // hears the sentence as the notice's hint.
            Banner(.success, title: OnboardingText.mindReadyNotice,
                   message: typeSize.isAccessibilitySize ? nil : OnboardingText.mindReadyBody,
                   actionTitle: "OK") { setup.mindReadyNotice = false }
                .accessibilityHint(typeSize.isAccessibilitySize ? OnboardingText.mindReadyBody : "")
                .accessibilityIdentifier("mindReadyNoticeHome")
        }
        if setup.showsOnHome {
            SetupCard(model: model, onHome: true)
        }
    }
}

/// Settings > Setup: the same card, always.
struct SetupScreen: View {
    let model: PhoneModel

    var body: some View {
        ScrollView {
            SetupCard(model: model)
                .padding(.horizontal, AmikaSpacing.phonePadding)
                .padding(.vertical, AmikaSpacing.l)
        }
        .amikaScreenBackground()
        .navigationTitle("Setup")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - The Mac (optional)

/// The one line for the Mac's Terminal, with Copy. On the same Apple Account, Universal Clipboard puts it on the Mac.
struct MacCommandCard: View {
    @State private var copied = false
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        AmikaCard {
            Text(OnboardingText.macCommandWhy)
                .amikaFont(AmikaType.phoneBody)
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(MacSetupCommand.line)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .accessibilityIdentifier("macCommand")
            CardSecondaryButton(title: copied ? OnboardingText.copied : OnboardingText.copy, systemImage: "doc.on.doc") {
                UIPasteboard.general.string = MacSetupCommand.line
                copied = true
            }
            .accessibilityIdentifier("macCommandCopy")
        }
    }
}

/// "Add my Mac" from the Setup card: the command, then pairing by code or Wi-Fi (PairingView).
struct MacAddScreen: View {
    let model: PhoneModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.l) {
                MacCommandCard()
                NavigationLink { PairingView(model: model) } label: {
                    Label(OnboardingText.pairByCode, systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity)
                }
                .buttonStyle(AmikaPrimaryButtonStyle())
                .accessibilityIdentifier("setupPairMac")
            }
            .padding(.horizontal, AmikaSpacing.phonePadding)
            .padding(.vertical, AmikaSpacing.l)
        }
        .amikaScreenBackground()
        .navigationTitle(OnboardingText.macTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Later and no Mac (the lead's decision on review E1): one line above every tab, "Lite for now. Download her mind to
/// hear her properly.", with Download, which opens her mind's card (size and licence first, D-290). Nothing on this
/// path says Demo, Bridge or Connect.
struct LiteBanner: View {
    @State private var showsMind = false
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Side by side, the line wrapped in half the width at accessibilityXXXL and took 406 pt above every tab
        // (nightly 49032989540, Pair screen): at the accessibility sizes the line is full width with Download under it.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AmikaSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: AmikaSpacing.s))
        layout {
            Text(OnboardingText.liteForNow)
                .amikaFont(AmikaType.phoneCallout)
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("liteBannerLine")
            CardSecondaryButton(title: SetupAction.downloadMind.title, fullWidth: typeSize.isAccessibilitySize) {
                showsMind = true
            }
            .accessibilityIdentifier("liteBannerDownload")
        }
        .padding(.horizontal, AmikaSpacing.phonePadding)
        .padding(.vertical, AmikaSpacing.xs)
        .background(Color(palette.surface).ignoresSafeArea(edges: .top))
        .sheet(isPresented: $showsMind) {
            NavigationStack {
                MindDownloadScreen()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showsMind = false }.accessibilityIdentifier("liteBannerDone")
                        }
                    }
            }
        }
    }
}

/// Where the Lite line goes. At the accessibility sizes, stacked, it still measured 308 pt of an 874 pt window (35%,
/// Compile 49060850008) against the lead's bar of a third, and left Settings and Pair a band of 341 pt: there it is
/// on Home only. At the other sizes it stays above every tab.
private struct LiteBannerSlot<Content: View>: View {
    let on: Bool
    let home: Bool
    let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            if on && (home || !typeSize.isAccessibilitySize) { LiteBanner() }
            content
        }
    }
}

extension View {
    /// The Lite line above this view, taking its own room (as demoModeBanner does); `home`: shown at every size.
    func liteBanner(_ on: Bool, home: Bool = false) -> some View {
        LiteBannerSlot(on: on, home: home, content: self)
    }
}
