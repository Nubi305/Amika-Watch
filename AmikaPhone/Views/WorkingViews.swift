// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// "Is she working?" (docs/briefs/first-run.md step 7): one screen, in Settings and from setup's last step. Each part
// she needs is one line, green (OK) or amber (Check), the state in words and, when amber, the fix in plain words and
// at most one button the app itself can do. The top line names what to check, so one screenshot says what is wrong.
// AmikaCore WorkingCheck makes the lines; this file only reads states (never a name, a message, an address, a key or
// an identifier) and shows them. UI tests: -AmikaUITestWorking green | amber | firstMinute (made-up states).
import AVFoundation
import Speech
import SwiftUI
import UIKit
import UserNotifications
import AmikaCore

extension LiteVoice {
    /// The Kokoro voice's files as the screen says them.
    var workingState: WorkingVoice {
        if guardState.disabled { return .stoppedOnce }
        if isBundled { return .inApp }
        if voiceReady && vadReady { return .ready }
        if downloading { return .downloading }
        return status.hasPrefix("Download stopped") ? .failed : .notDownloaded
    }
}

/// Reads each state on this iPhone. Only states: the inputs have no text but the version and the build.
@MainActor
enum WorkingRead {
    static func inputs() async -> WorkingInputs {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let at = arguments.firstIndex(of: "-AmikaUITestWorking"), arguments.indices.contains(at + 1),
           let fake = WorkingInputs.uiTest(arguments[at + 1]) {
            return fake
        }
        #endif
        let setup = PhoneSetup.shared
        let info = Bundle.main.infoDictionary
        return WorkingInputs(mind: setup.mindState, lite: LiteAmika().availability, voice: LiteVoice.shared.workingState,
                             crisis: PhoneCrisisScreen.shared.status, microphone: microphone(), speech: speech(),
                             notifications: await notifications(), watch: setup.link, mac: setup.mac,
                             packKept: !ArtPackSync.shared.keptTargets.isEmpty,
                             version: info?["CFBundleShortVersionString"] as? String ?? "-",
                             build: info?["CFBundleVersion"] as? String ?? "-", onDeviceSpeech: onDeviceSpeech())
    }

    /// Every row; in a UI test with `-AmikaUITestWorkingRows first | second | third | fourth`, that part only
    /// (WorkingAuditPart).
    static func shownRows(_ lines: [WorkingLine]) -> [WorkingLine] {
        auditPart?.rows(lines) ?? lines
    }

    /// The summary card, except in a UI test's later parts (WorkingAuditPart.showsSummary).
    static var showsSummary: Bool { auditPart?.showsSummary ?? true }

    /// The UI test's part, in debug builds only; nil: the whole screen.
    private static var auditPart: WorkingAuditPart? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let at = arguments.firstIndex(of: "-AmikaUITestWorkingRows"), arguments.indices.contains(at + 1) {
            return WorkingAuditPart(rawValue: arguments[at + 1])
        }
        #endif
        return nil
    }

    /// Lite listens on this iPhone only (LiteAmika.transcribeWithSFSpeech): its language's recognizer must run here.
    static func onDeviceSpeech() -> Bool { SFSpeechRecognizer()?.supportsOnDeviceRecognition == true }

    static func microphone() -> WorkingPermission {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: .granted
        case .denied: .denied
        default: .notAsked
        }
    }

    static func speech() -> WorkingPermission {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: .granted
        case .denied, .restricted: .denied
        default: .notAsked
        }
    }

    static func notifications() async -> WorkingPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized: .granted
        case .provisional, .ephemeral: .limited
        case .denied: .denied
        default: .notAsked
        }
    }

    /// A line's button: the system's own prompts, or Amika's page in the iPhone's Settings. Nothing in UI tests.
    static func perform(_ action: WorkingAction) async {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        switch action {
        case .askListening:
            _ = await AVAudioApplication.requestRecordPermission()
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                SFSpeechRecognizer.requestAuthorization { @Sendable _ in done.resume() }
            }
        case .askNotifications:
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        case .openSettings:
            if let url = URL(string: UIApplication.openSettingsURLString) { _ = await UIApplication.shared.open(url) }
        }
    }
}

struct WorkingScreen: View {
    @State private var inputs: WorkingInputs?
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.l) {
                if let inputs {
                    let lines = WorkingCheck.lines(inputs)
                    if WorkingRead.showsSummary { AmikaCard {
                        Text(WorkingCheck.summary(lines))
                            .amikaFont(AmikaType.phoneHeadline)
                            .foregroundStyle(palette.colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("workingSummary")
                        Text(WorkingCheck.answerLine(inputs))
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(palette.colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("workingAnswer")
                    } }
                    AmikaCard {
                        ForEach(WorkingRead.shownRows(lines), id: \.item) { line in
                            WorkingLineView(line: line) { action in
                                Task {
                                    await WorkingRead.perform(action)
                                    self.inputs = await WorkingRead.inputs()
                                }
                            }
                        }
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, AmikaSpacing.phonePadding)
            .padding(.vertical, AmikaSpacing.l)
        }
        .amikaScreenBackground()
        .navigationTitle(WorkingCheck.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Read again each second while it is on screen (her mind's percent, the Watch, a permission just given);
            // the loop ends with the screen.
            while !Task.isCancelled {
                let fresh = await WorkingRead.inputs()
                if fresh != inputs { inputs = fresh }  // an equal write would still redraw (PhoneSetup's note)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

private struct WorkingLineView: View {
    let line: WorkingLine
    let perform: (WorkingAction) -> Void
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let id = line.item.identifier
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            // A plain row, not a Label: a Label is one element and would hide the title's identifier from the tests.
            HStack(alignment: .firstTextBaseline, spacing: AmikaSpacing.xs) {
                Image(systemName: line.tone == .green ? "checkmark.circle.fill"
                                  : line.needsYou ? "exclamationmark.triangle.fill" : "hourglass")
                    .foregroundStyle(line.tone == .green ? Color.green : line.needsYou ? Color.orange : palette.colors.text)
                    .accessibilityHidden(true)
                // Words, not color alone (spec 16.9): OK, Check or Nothing to do beside the title, and a different symbol.
                Text("\(line.item.title): \(line.word)")
                    .amikaFont(AmikaType.phoneHeadline)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("\(id).tone")
            }
            Text(line.state)
                .amikaFont(AmikaType.phoneBody)
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("\(id).state")
            if let fix = line.fix {
                Text(fix)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("\(id).fix")
            }
            if let action = line.action {
                CardSecondaryButton(title: action.title) { perform(action) }
                    .accessibilityIdentifier("\(id).action")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AmikaSpacing.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}
