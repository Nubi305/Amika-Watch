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
        Form { MindDownloadSection() }
            .headerProminence(.increased)
            .amikaScreenBackground()
            .navigationTitle(MindDownloadText.title)
            .navigationBarTitleDisplayMode(.inline)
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
                                                   total: download.total))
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
                ForEach(Array(MindDownloadText.askParagraphs(bytes: bytes, licence: licence).enumerated()),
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
            Toggle(MindDownloadText.keepFiles, isOn: Bindable(download).keepFiles)
                .accessibilityIdentifier("modelsKeepOnDelete")
        } header: {
            Text(MindDownloadText.title)
        } footer: {
            Text(MindDownloadText.keepFilesFooter).foregroundStyle(.amikaText)
        }
    }

    @ViewBuilder private var status: some View {
        if download.ready {
            Text(MindDownloadText.ready).accessibilityIdentifier("mindDownloadStatus")
            eyesStatus
        } else if let failure = download.failure {
            // Easy setup review E2 (fable-review-app N1): every stopped download says what it was, as the Setup
            // card does, with the card's own Try again (a full disk: the space looked at again first).
            Text(SetupMind.failedLine(failure, shortBy: nil)).font(.footnote).accessibilityIdentifier("mindDownloadStatus")
            Button("Try again") { PhoneSetup.shared.perform(.retryMind) }
        } else {
            Text(MindDownloadText.homeLine(gate: download.gate, done: download.done, total: download.total))
                .font(.footnote)
                .accessibilityIdentifier("mindDownloadStatus")
            if let done = download.done, download.total > 0 {
                ProgressView(value: Double(done), total: Double(download.total))
            }
            if download.running {
                Button("Pause") { download.pause() }
            } else {
                Button("Resume") { download.start() }
            }
        }
    }
}

extension MindDownloadSection {
    /// Her eyes once her mind is here: their own yes when the ask came before them, their progress, or Try again.
    @ViewBuilder var eyesStatus: some View {
        if let line = download.eyesLine {
            Text(line).font(.footnote).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mindDownloadEyesStatus")
            if download.eyesAsk, let bytes = download.eyes?.bytes {
                Button("Download her eyes (\(MindDownloadText.megabytes(bytes)))") { download.acceptEyes() }
                    .accessibilityIdentifier("mindDownloadEyesStart")
            } else if download.eyesFailed {
                Button("Try again") { download.retryEyes() }.accessibilityIdentifier("mindDownloadEyesRetry")
            }
            if let done = download.eyesDone, let total = download.eyes?.bytes, total > 0 {
                ProgressView(value: Double(done), total: Double(total))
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
            Text(MindDownloadText.homeLine(gate: download.gate, done: download.done, total: download.total))
                .amikaFont(AmikaType.phoneCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mindDownloadHome")
        }
    }
}
