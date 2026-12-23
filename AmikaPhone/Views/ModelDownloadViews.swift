// Her mind's download on screen (docs/briefs/phone-ship.md): Settings shows its size and licence and asks before it
// starts (App Review 4.2.3(ii)), Wi-Fi only unless he allows cellular; Home shows one line while it is on its way.
// Words from AmikaCore MindDownloadText. Compiled and judged by the macOS CI.
import SwiftUI
import AmikaCore

/// Settings > Her Mind > "Her mind on this iPhone": the download card on a screen of its own. Inline, it sat in the
/// middle of Her Mind's six sections; Apple's audit scrolled that page itself, left the card under the top bars
/// ("Read the licence" and "Allow cellular" failed contrast there), and the test's swipes lost it at the largest size
/// (probe run 47531554516). Alone, the card fits the screen at the default size and the audit has nothing to scroll.
struct MindDownloadScreen: View {
    var body: some View {
        Form {
            MindChoiceSection()
            MindDownloadSection()
        }
            .headerProminence(.increased)
            .amikaScreenBackground()
            .navigationTitle(MindDownloadText.title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Which of her two minds she runs (mind-up): shown only when this build's manifest has both. Not while a download
/// runs: the choice would start another under it. Each mind is named with its file's real size.
struct MindChoiceSection: View {
    private var download: MindDownload { .shared }

    var body: some View {
        if !download.choices.isEmpty {
            Section {
                Picker(HerMindChoiceText.title, selection: Binding(get: { download.choice }, set: { download.choose($0) })) {
                    ForEach(download.choices, id: \.self) { choice in
                        Text(HerMindChoiceText.line(choice, entry: download.entry(for: choice)) ?? choice.rawValue)
                            .tag(choice)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(download.running)
                .accessibilityIdentifier("mindChoice")
            } header: {
                Text(HerMindChoiceText.title).foregroundStyle(.amikaText)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if let note = download.memoryNote {
                        Text(note).foregroundStyle(.amikaText).accessibilityIdentifier("mindChoiceMemoryNote")
                    }
                    if let memory = HerMindChoiceText.memoryLine(entry: download.entry(for: download.choice),
                                                                 availableBytes: PhonePocket.availableMemory()) {
                        Text(memory).foregroundStyle(.amikaText)
                    }
                    Text(HerMindChoiceText.footer).foregroundStyle(.amikaText)
                }
            }
        }
    }
}

/// Her Mind's row that opens the card, with where the download stands on a second line.
struct MindDownloadLinkSection: View {
    private var download: MindDownload { .shared }

    var body: some View {
        Section {
            NavigationLink {
                MindDownloadScreen()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(MindDownloadText.title)
                    Text(MindDownloadText.linkLine(gate: download.gate, ready: download.ready, done: download.done,
                                                   total: download.total, restart: download.restart))
                        .font(.subheadline)
                        .foregroundStyle(.amikaText)
                }
            }
            .accessibilityIdentifier("mindDownloadLink")
        }
    }
}

/// Settings > Her mind on this iPhone.
struct MindDownloadSection: View {
    @State private var allowCellular = false
    private var download: MindDownload { .shared }

    var body: some View {
        Section {
            switch download.gate {
            case .notChosen:
                Text(MindDownloadText.notChosen).font(.footnote).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("mindDownloadStatus")
            case .ask(let bytes, let licence):
                // A row per paragraph: as one text it was 602 pt tall at the largest size, taller than the space
                // between the bars, and Apple's audit called it clipped (probe run 47550242118).
                // Her voice comes with her mind (ipa-room): the size asked for is both, and the first line says so.
                ForEach(Array(MindDownloadText.askParagraphs(bytes: bytes, licence: licence,
                                                             voiceBytes: download.voiceBytes).enumerated()),
                        id: \.offset) { index, words in
                    Text(words).font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(index == 0 ? "mindDownloadStatus" : "mindDownloadStatus.\(index)")
                }
                // Her eyes (phone-look): their own size, beside her mind's; the button says both together.
                if let eyes = download.eyes?.bytes {
                    Text(MindDownloadText.eyesParagraph(bytes: eyes)).font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("mindDownloadEyes")
                }
                if let link = download.mind.flatMap({ URL(string: $0.licenceURL) }) {
                    Link("Read the licence", destination: link)
                }
                Toggle(MindDownloadText.allowCellular, isOn: $allowCellular)
                    .accessibilityIdentifier("mindDownloadCellular")
                Button("Download (\(MindDownloadText.downloadSize(mind: bytes, eyes: download.eyes?.bytes)))") {
                    download.accept(allowCellular: allowCellular)
                }
                .accessibilityIdentifier("mindDownloadStart")
            default:
                status
            }
            VoiceDownloadLine()
            Toggle(MindDownloadText.keepFiles, isOn: Bindable(download).keepFiles)
                .accessibilityIdentifier("modelsKeepOnDelete")
        } header: {
            Text(MindDownloadText.title).foregroundStyle(.amikaText)
        } footer: {
            Text(MindDownloadText.keepFilesFooter).foregroundStyle(.amikaText)
        }
    }

    /// Where it stands and the one thing to do (first-run brief): the same words as setup and Home. Every stopped
    /// download says what it was (review E2), and a full disk looks at the space again before it retries.
    @ViewBuilder private var status: some View {
        MindDownloadStatusView(lineID: "mindDownloadStatus", inForm: true)
        eyesStatus  // phone-look: her eyes' own line once her mind is here
    }
}

/// Her mind's download in words: what it waits for (Wi-Fi, Low Data or Low Power Mode, the network, space), how far it
/// is with speed and time left once known, and the one action for that state (AmikaCore MindDownloadState). The same
/// view in setup, on Home until it is done, and in Settings. "Download on cellular (2.5 GB)" asks first, saying the
/// size; it turns on the cellular switch for this download only and is never automatic.
struct MindDownloadStatusView: View {
    /// The line's identifier where it is shown (Settings: mindDownloadStatus; setup and Home: mindProgressLine).
    let lineID: String
    /// Settings' Form: plain rows. Elsewhere: Amika's card text and button.
    var inForm = false
    @State private var asking: MindDownloadAction?
    @Environment(\.amikaPalette) private var palette
    private var download: MindDownload { .shared }
    private var state: MindDownloadState { PhoneSetup.shared.mindState }
    private var total: Int64 { Int64(download.total) }

    var body: some View {
        let state = state
        let line = Text(MindDownloadStateText.line(state, restart: download.restart))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(lineID)
        if inForm {
            line.font(.footnote)
            parts(state)
        } else {
            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                line.amikaFont(AmikaType.phoneCaption).foregroundStyle(palette.colors.text)
                parts(state)
            }
        }
    }

    @ViewBuilder private func parts(_ state: MindDownloadState) -> some View {
        if let detail = MindDownloadStateText.detail(state) {
            Group {
                if inForm {
                    Text(detail).font(.footnote).foregroundStyle(.amikaText)
                } else {
                    Text(detail).amikaFont(AmikaType.phoneCaption).foregroundStyle(palette.colors.text)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("mindDownloadDetail")
        }
        if let fraction = Self.fraction(state) {
            ProgressView(value: fraction)
                .accessibilityLabel("Her mind's download")
                .accessibilityValue("\(Int((fraction * 100).rounded(.down))) percent")
                .accessibilityIdentifier("mindDownloadProgress")
        }
        if let action = state.action {
            let title = MindDownloadStateText.button(action, total: total)
            Group {
                if inForm {
                    Button(title) { run(action) }
                } else {
                    AmikaButton(title, kind: action == .pause ? .secondary : .primary, fullWidth: false) { run(action) }
                }
            }
            .accessibilityIdentifier("mindDownloadAction-\(action.rawValue)")
            .confirmationDialog(question, isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                                titleVisibility: .visible) {
                Button(MindDownloadStateText.button(asking ?? .useCellular, total: total)) {
                    asking = nil
                    download.allowCellularForThisDownload()
                }
                .accessibilityIdentifier("mindDownloadConfirmCellular")
                Button("Not now", role: .cancel) { asking = nil }
            } message: {
                Text(asking == .downloadAnyway ? MindDownloadStateText.lowDataMessage
                     : MindDownloadStateText.cellularMessage)
            }
        }
    }

    private var question: String {
        asking == .downloadAnyway ? MindDownloadStateText.lowDataQuestion(total: total)
            : MindDownloadStateText.cellularQuestion(total: total)
    }

    private func run(_ action: MindDownloadAction) {
        switch action {
        case .useCellular, .downloadAnyway: asking = action  // the size first, never automatic
        case .download: PhoneSetup.shared.perform(.downloadMind)
        case .pause: download.pause()
        case .resume: download.start()
        case .retry: PhoneSetup.shared.perform(.retryMind)
        case .checkSpace: PhoneSetup.shared.perform(.checkSpace)
        }
    }

    /// How far, for the bar: while it downloads (from 0), or waits or is paused part way.
    private static func fraction(_ state: MindDownloadState) -> Double? {
        switch state {
        case .downloading(let done, let total, _, _, _) where total > 0:
            return min(1, Double(done) / Double(total))
        case .waitingForWiFi(let done, let total), .paused(let done, let total, _), .offline(let done, let total):
            return done > 0 && total > 0 ? min(1, Double(done) / Double(total)) : nil
        default:
            return nil
        }
    }
}

/// Her voice's own line under her mind's download, only when its download stopped or is paused (ipa-room): what
/// happened, that she replies in text meanwhile, and Try again or Resume. Nothing while it comes with her mind or is here.
struct VoiceDownloadLine: View {
    private var voice: LiteVoice { .shared }

    var body: some View {
        switch voice.state {
        case .failed, .paused:
            Text(voice.status).font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("voiceDownloadStatus")
            Button(voice.state.isPaused ? "Resume her voice" : "Try again") { MindDownload.shared.retryVoice() }
                .accessibilityIdentifier("voiceDownloadRetry")
        default:
            EmptyView()
        }
    }
}

extension VoiceDownloadState {
    var isPaused: Bool { if case .paused = self { return true } else { return false } }
}

extension MindDownloadSection {
    /// Her eyes once her mind is here: their own yes when the ask came before them, their progress, or Try again.
    @ViewBuilder var eyesStatus: some View {
        let state = download.eyesState
        if let line = download.eyesLine {
            Text(line).font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mindDownloadEyesStatus")
            switch state.action {
            case .download:
                Button("Download her eyes (\(MindDownloadText.megabytes(state.bytes ?? 0)))") { download.acceptEyes() }
                    .accessibilityIdentifier("mindDownloadEyesStart")
            case .pause: Button("Pause") { download.pauseEyes() }.accessibilityIdentifier("mindDownloadEyesPause")
            case .resume: Button("Resume") { download.resumeEyes() }.accessibilityIdentifier("mindDownloadEyesResume")
            case .retry: Button("Try again") { download.retryEyes() }.accessibilityIdentifier("mindDownloadEyesRetry")
            case nil: EmptyView()
            }
            if let done = download.eyesDone, let total = state.bytes, total > 0, state.fitsMind {
                ProgressView(value: Double(min(done, total)), total: Double(total))
                    .accessibilityLabel("Her eyes' download")
                    .accessibilityValue("\(min(99, done * 100 / total)) percent")
            }
        }
    }
}

/// Home: one line while her mind is chosen but not yet on this iPhone. Nothing while no file is chosen or once it is
/// here (Lite replies already carry their "lite" label).
struct MindDownloadHomeLine: View {
    private var download: MindDownload { .shared }

    var body: some View {
        if download.mind != nil, !download.ready {
            Text(MindDownloadStateText.line(PhoneSetup.shared.mindState, restart: download.restart))
                .amikaFont(AmikaType.phoneCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mindDownloadHome")
        }
    }
}
