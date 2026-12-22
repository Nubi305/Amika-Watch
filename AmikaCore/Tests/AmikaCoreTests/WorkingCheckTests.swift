import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/first-run.md step 7: "Is she working?". Every state of every line, made up (R-024: no real date or
// hour; no device read): green means nothing to do and no fix; amber always says what to do in plain words. Nothing
// private is an input, so nothing private can be shown.

enum WorkingFixture {
    static let watchOK = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)
    static let green = WorkingInputs.uiTest("green")!

    static let minds: [MindDownloadState] = [
        .notOffered, .ask(bytes: 2_100_000_000, licence: "made-up licence"), .waitingForWiFi(done: 0, total: 2_100_000_000),
        .downloading(done: 1_050_000_000, total: 2_100_000_000, bytesPerSecond: 5_000_000, secondsLeft: 210, stalled: false),
        .downloading(done: 1_050_000_000, total: 2_100_000_000, bytesPerSecond: nil, secondsLeft: nil, stalled: true),
        .paused(done: 10, total: 100, why: .lowDataMode), .paused(done: 10, total: 100, why: .lowPowerMode),
        .paused(done: 10, total: 100, why: .stopped), .offline(done: 10, total: 100),
        .noSpace(needed: 2_100_000_000, shortBy: 400_000_000), .failed(.checksum), .failed(.network), .ready,
    ]
    static let lites: [LiteAvailability] = FirstMinute.allLite
    static let crises: [CrisisScreen.Status] = [.notLoaded, .on, .missing, .bad, .error]
    static let watches: [WatchLink] = [
        WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false),
        WatchLink(supported: true, activated: false, paired: false, appInstalled: false, reachable: false),
        WatchLink(supported: true, activated: true, paired: false, appInstalled: false, reachable: false),
        WatchLink(supported: true, activated: true, paired: true, appInstalled: false, reachable: false),
        WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: false),
        watchOK,
    ]
    static let macs: [SetupMac] = [.notPaired, .paired(reachable: nil), .paired(reachable: true), .paired(reachable: false)]

    /// Every line of every state above, one input changed at a time from all green.
    static var everyLine: [WorkingLine] {
        var out: [WorkingLine] = []
        func add(_ change: (inout WorkingInputs) -> Void) {
            var i = green
            change(&i)
            out += WorkingCheck.lines(i)
        }
        for m in minds { add { $0.mind = m } }
        for l in lites { add { $0.lite = l } }
        for v in WorkingVoice.all { add { $0.voice = v } }
        for c in crises { add { $0.crisis = c } }
        for mic in WorkingPermission.allCases { for sp in WorkingPermission.allCases { add { ($0.microphone, $0.speech) = (mic, sp) } } }
        for n in WorkingPermission.allCases { add { $0.notifications = n } }
        for w in watches { add { $0.watch = w } }
        for mac in macs { add { $0.mac = mac } }
        for kept in [false, true] { add { $0.lookKept = kept } }
        add { $0.onDeviceSpeech = false }
        return out
    }
}

@Suite("Is she working?: the lines")
struct WorkingCheckTests {
    @Test func oneLineForEachPartInOrder() {
        let lines = WorkingCheck.lines(WorkingFixture.green)
        #expect(lines.map(\.item) == WorkingItem.allCases)
        #expect(WorkingItem.allCases.count == 10)
        #expect(lines.allSatisfy { $0.tone == .green })
        #expect(WorkingCheck.summary(lines) == "Everything is working.")
    }

    @Test func greenHasNoFixAmberAlwaysHasOne() {
        for line in WorkingFixture.everyLine {
            if line.tone == .green {
                #expect(line.fix == nil && line.action == nil, "\(line.item): \(line.state)")
            } else {
                let fix = line.fix ?? ""
                #expect(fix.count > 12, "\(line.item): \(line.state) has no fix in plain words")
                #expect(fix.hasSuffix("."), "\(line.item): a sentence")
            }
            #expect(!line.state.isEmpty && !line.state.contains("\n"))
        }
    }

    @Test func theMind() {
        func l(_ m: MindDownloadState) -> WorkingLine { WorkingCheck.line(.mind, WorkingInputs.with(mind: m)) }
        #expect(l(.ready).tone == .green)
        #expect(l(.downloading(done: 1, total: 4, bytesPerSecond: nil, secondsLeft: nil, stalled: false)).state == "Downloading: 25%")
        let wifi = l(.waitingForWiFi(done: 1, total: 2))
        #expect(wifi.state == "Waiting for Wi-Fi (50%)" && wifi.tone == .amber)
        // The real button and screen, as the app names them (review-56): "Her mind on this iPhone", "Download on cellular (size)".
        #expect(wifi.fix == "Join Wi-Fi, or In Amika: Settings \u{2192} Her Mind \u{2192} Her mind on this iPhone, tap "
                + MindDownloadStateText.button(.useCellular, total: 2) + ".")
        let big = l(.waitingForWiFi(done: 420_000_000, total: 2_500_000_000))
        #expect(big.fix?.contains("tap Download on cellular (2.5 GB)") == true, "\(big.fix ?? "")")
        #expect(l(.ask(bytes: 2_500_000_000, licence: "x")).fix?.contains("tap Download (2.5 GB)") == true)
        #expect(l(.paused(done: 1, total: 2_500_000_000, why: .lowDataMode)).fix?.contains("tap Download anyway (2.5 GB)") == true)
        #expect(l(.paused(done: 1, total: 2, why: .stopped)).fix?.hasSuffix("Her mind on this iPhone, tap Resume.") == true)
        #expect(l(.paused(done: 1, total: 2, why: .lowDataMode)).fix?.contains("Low Data Mode") == true)
        #expect(l(.noSpace(needed: 2_000_000_000, shortBy: 500_000_000)).fix?.contains("Check again") == true)
        #expect(l(.failed(.checksum)).fix?.contains("Try again") == true)
        for m in WorkingFixture.minds where m != .ready { #expect(l(m).tone == .amber, "\(m)") }
        for m in WorkingFixture.minds where m != .ready && m != .notOffered {
            #expect(l(m).fix?.contains("Use cellular") != true && l(m).fix?.contains("Settings \u{2192} Her Mind,") != true,
                    "no made-up button or half path: \(m)")
        }
    }

    /// A build that offers no mind (review-56): "nothing to do" only while Apple Intelligence answers.
    @Test func aBuildWithNoMind() {
        var i = WorkingFixture.green
        i.mind = .notOffered
        let withLite = WorkingCheck.line(.mind, i)
        #expect(withLite.needsYou == false && withLite.fix?.hasPrefix("Nothing to do") == true)
        #expect(WorkingCheck.answerLine(i) == "She answers with Apple Intelligence.", "no \"until her mind has downloaded\"")
        i.lite = .appleIntelligenceNotEnabled
        let without = WorkingCheck.line(.mind, i)
        #expect(without.needsYou && without.fix?.hasPrefix("Nothing to do") == false)
        #expect(WorkingCheck.answerLine(i) == "She can't answer yet: turn on Apple Intelligence.")
        i.lite = .deviceNotEligible
        #expect(WorkingCheck.answerLine(i).hasPrefix("She can't answer on this iPhone: this build has no mind"))
        #expect(WorkingCheck.line(.lite, i).fix?.contains("her own mind once it has downloaded") == false)
        i.mac = .paired(reachable: true)
        #expect(WorkingCheck.answerLine(i) == "She answers through your Mac.")
    }

    @Test func appleIntelligence() {
        let path = PhoneOnlyTurn.settingsPath
        #expect(WorkingCheck.lite(.available, mindReady: false) == WorkingLine(.lite, .green, "On, model ready"))
        let off = WorkingCheck.lite(.appleIntelligenceNotEnabled, mindReady: false)
        #expect(off.state == "Off" && off.fix == "Turn it on in \(path).")
        let notReady = WorkingCheck.lite(.modelNotReady, mindReady: false)
        #expect(notReady.state == "On, model not ready yet" && notReady.fix?.contains(path) == true)
        #expect(WorkingCheck.lite(.appleIntelligenceNotEnabled, mindReady: true).fix?.hasSuffix("Not needed while her mind is downloaded.") == true)
        for l in FirstMinute.allLite where l != .deviceNotEligible && l != .available {
            #expect(WorkingCheck.lite(l, mindReady: false).fix?.contains(path) == true, "\(l)")
        }
    }

    @Test func permissions() {
        let both = WorkingCheck.listening(microphone: .granted, speech: .granted)
        #expect(both.tone == .green && both.state == "Allowed")
        // Allowed is not enough: Lite listens on this iPhone only (supportsOnDeviceRecognition, review-56).
        let offDevice = WorkingCheck.listening(microphone: .granted, speech: .granted, onDevice: false)
        #expect(offDevice.tone == .amber && offDevice.needsYou && offDevice.fix?.contains("Typing still works") == true)
        var i = WorkingFixture.green
        i.onDeviceSpeech = false
        #expect(WorkingCheck.line(.listening, i) == offDevice)
        let mic = WorkingCheck.listening(microphone: .denied, speech: .granted)
        #expect(mic.state == "Microphone off" && mic.action == .openSettings)
        #expect(mic.fix == "Turn on Microphone in Settings \u{2192} Apps \u{2192} Amika. Typing still works.")
        #expect(WorkingCheck.listening(microphone: .denied, speech: .denied).state == "Microphone and Speech Recognition off")
        #expect(WorkingCheck.listening(microphone: .granted, speech: .notAsked).action == .askListening)
        #expect(WorkingCheck.listening(microphone: .denied, speech: .notAsked).action == .openSettings, "off wins over not asked")
        #expect(WorkingCheck.notifications(.limited).tone == .green)
        #expect(WorkingCheck.notifications(.denied).action == .openSettings)
        #expect(WorkingCheck.notifications(.notAsked).action == .askNotifications)
    }

    @Test func theWatchAndTheMac() {
        let lines = WorkingFixture.watches.map(WorkingCheck.watch)
        #expect(lines.map(\.tone) == [.amber, .amber, .amber, .amber, .green, .green])
        #expect(lines[3].fix?.contains("Available Apps") == true, "the exact install path (step 4)")
        #expect(lines[5].state == "Installed and reachable now")
        #expect(WorkingItem.mac.title == "Mac (optional)")
        #expect(WorkingCheck.mac(.notPaired).tone == .green, "optional: never amber for not having one")
        #expect(WorkingCheck.mac(.paired(reachable: false)).tone == .amber)
        #expect(WorkingCheck.mac(.paired(reachable: false)).fix?.hasPrefix("Optional") == true)
    }

    /// review-56 M2: "meanwhile" only when her mind or Apple Intelligence answers on this iPhone, and "through your Mac"
    /// only for a Mac that answers now.
    @Test func aPairedMacIsNeverSaidToAnswerWhenItCannot() {
        var i = WorkingFixture.green
        i.mind = .downloading(done: 1, total: 4, bytesPerSecond: nil, secondsLeft: nil, stalled: false)
        i.lite = .appleIntelligenceNotEnabled
        for reachable in [false, nil] as [Bool?] {
            i.mac = .paired(reachable: reachable)
            let answer = WorkingCheck.answerLine(i)
            #expect(!answer.contains("through your Mac") && answer.hasPrefix("She can't answer yet"), "\(String(describing: reachable)): \(answer)")
            #expect(answer.contains("wake your Mac"))
            #expect(WorkingCheck.line(.mac, i).fix?.contains("meanwhile") != true)
        }
        i.mac = .paired(reachable: false)
        #expect(WorkingCheck.line(.mac, i).needsYou, "the Mac is what she needs here")
        i.mac = .paired(reachable: true)
        #expect(WorkingCheck.answerLine(i) == "She answers through your Mac until her mind has downloaded.")
        i.mac = .paired(reachable: false)
        i.lite = .available
        #expect(WorkingCheck.line(.mac, i).fix?.hasSuffix("She answers on this iPhone meanwhile.") == true)
        i.lite = .appleIntelligenceNotEnabled
        i.mind = .ready
        #expect(WorkingCheck.line(.mac, i).fix?.hasSuffix("She answers on this iPhone meanwhile.") == true)
        // The amber preset: a Mac paired and asleep, no mind, Apple Intelligence off.
        let amber = WorkingInputs.uiTest("amber")!
        #expect(!WorkingCheck.answerLine(amber).contains("through your Mac"))
        #expect(WorkingCheck.line(.mac, amber).fix?.contains("meanwhile") == false)
    }

    @Test func voiceCrisisLookAndBuild() {
        #expect(WorkingCheck.voice(.inApp).tone == .green && WorkingCheck.voice(.ready).tone == .green)
        for v in WorkingVoice.all where v != .inApp && v != .ready { #expect(WorkingCheck.voice(v).tone == .amber) }
        #expect(WorkingCheck.crisis(.on).tone == .green)
        for c in WorkingFixture.crises where c != .on {
            #expect(WorkingCheck.crisis(c).fix?.contains("phrase check") == true, "never silent: the phrases still run")
        }
        // The button Settings → Appearance really shows (ArtPackRow), not the setup step's "Add her look" (review-56).
        #expect(WorkingCheck.look(lookKept: false).fix == "In Amika: Settings \u{2192} Appearance, tap Import Her Art and choose her art pack (.zip).")
        #expect(HerLookText.laterNote.contains("Settings > Appearance > \(WorkingCheck.lookButton)"))
        #expect(WorkingCheck.look(lookKept: true).tone == .green)
        // Her pack or her 3D model: the words fit both, and with neither they are the glow's own (one-look).
        #expect(WorkingCheck.look(lookKept: true).state == "Her look is imported")
        #expect(WorkingCheck.look(lookKept: false).state == HerLookText.notImported)
        #expect(WorkingCheck.line(.build, WorkingFixture.green).state == "Version 1.5 (build 99)")
    }

    @Test func theSummaryNamesWhatToCheck() {
        let amber = WorkingCheck.lines(WorkingInputs.uiTest("amber")!)
        let count = amber.filter { $0.tone == .amber }.count
        #expect(count == 9, "every line but the build")
        let summary = WorkingCheck.summary(amber)
        #expect(summary.hasPrefix("9 things to check: Her mind, Apple Intelligence"))
        var one = WorkingFixture.green
        one.lookKept = false
        #expect(WorkingCheck.summary(WorkingCheck.lines(one)) == "1 thing to check: Her look.")
    }

    /// Lines with nothing to do are not counted (review-56): a download under way, the crisis model loading, the voice
    /// downloading, no mind in a build where Apple Intelligence answers.
    @Test func nothingToDoIsNotAThingToCheck() {
        var i = WorkingFixture.green
        i.mind = .downloading(done: 1, total: 4, bytesPerSecond: nil, secondsLeft: nil, stalled: false)
        i.crisis = .notLoaded
        i.voice = .downloading
        let lines = WorkingCheck.lines(i)
        #expect(lines.filter { $0.tone == .amber }.count == 3)
        #expect(lines.allSatisfy { $0.tone == .green || !$0.needsYou })
        #expect(WorkingCheck.summary(lines) == "Nothing to check now.")
        #expect(lines.first?.word == "Nothing to do")
        i.lookKept = false
        #expect(WorkingCheck.summary(WorkingCheck.lines(i)) == "1 thing to check: Her look.")
        i.mind = .notOffered
        #expect(WorkingCheck.summary(WorkingCheck.lines(i)) == "1 thing to check: Her look.")
        i.mind = .downloading(done: 1, total: 4, bytesPerSecond: nil, secondsLeft: nil, stalled: true)
        #expect(WorkingCheck.summary(WorkingCheck.lines(i)) == "2 things to check: Her mind, Her look.", "stuck is something to check")
        // Every line whose fix starts "Nothing to" is not counted; Apple Intelligence is not counted while her mind answers.
        for line in WorkingFixture.everyLine where line.tone == .amber && (line.fix ?? "").hasPrefix("Nothing to") {
            #expect(!line.needsYou, "\(line.item): \(line.state)")
        }
        #expect(!WorkingCheck.lite(.appleIntelligenceNotEnabled, mindReady: true).needsYou)
        #expect(WorkingCheck.lite(.appleIntelligenceNotEnabled, mindReady: false).needsYou)
        let first = WorkingCheck.lines(WorkingInputs.uiTest("firstMinute")!)
        #expect(WorkingCheck.summary(first) == "3 things to check: Microphone & speech, Notifications, Her look.")
    }

    @Test func whetherSheAnswers() {
        var i = WorkingFixture.green
        #expect(WorkingCheck.answerLine(i).contains("her own mind"))
        i.mind = .ask(bytes: 1, licence: "x")
        #expect(WorkingCheck.answerLine(i).contains("Apple Intelligence until"))
        i.lite = .appleIntelligenceNotEnabled
        #expect(WorkingCheck.answerLine(i).hasPrefix("She can't answer yet"))
        i.mac = .paired(reachable: nil)
        #expect(WorkingCheck.answerLine(i).contains("wake your Mac") && !WorkingCheck.answerLine(i).contains("through"))
    }

    @Test func theUITestStates() {
        #expect(WorkingInputs.uiTest("green") != nil && WorkingInputs.uiTest("amber") != nil && WorkingInputs.uiTest("firstMinute") != nil)
        #expect(WorkingInputs.uiTest("anything else") == nil)
        let first = WorkingCheck.lines(WorkingInputs.uiTest("firstMinute")!)
        #expect(first.first?.state == "Downloading: 30%")
        #expect(first.first { $0.item == .lite }?.tone == .green)
    }
}

@Suite("Is she working?: nothing private")
struct WorkingPrivacyTests {
    /// The only text inputs are the version and the build: no name, no message, no address, no key can reach a line.
    @Test func theOnlyTextInputsAreTheVersionAndBuild() {
        let strings = Mirror(reflecting: WorkingFixture.green).children.filter { $0.value is String }.compactMap(\.label)
        #expect(Set(strings) == ["version", "build"])
    }

    /// The made-up licence text of `.ask` never shows, and no line carries an address or an @.
    @Test func noLineCarriesAddressesOrIdentifiers() {
        for line in WorkingFixture.everyLine {
            let all = [line.state, line.fix ?? ""].joined(separator: " ")
            #expect(!all.contains("made-up licence"))
            #expect(!all.contains("@") && !all.contains("http") && !all.contains("://"), "\(all)")
        }
    }

    /// The app's screen reads only these states (WorkingViews.swift): never the user's name, the Bridge's address or
    /// key, or a chat line.
    @Test func theScreenReadsNothingPrivate() {
        let text = EasySetupSourceTests.source("AmikaPhone/Views/WorkingViews.swift")
        #expect(!text.isEmpty)
        for word in ["userName", "apiKey", "bridgeURL", "chat.", "persona", "deviceName", "identifierForVendor", "UIDevice.current.name"] {
            #expect(!text.contains(word), "\(word)")
        }
        #expect(text.contains("WorkingCheck.lines("))
    }
}

@Suite("Is she working?: where it opens (source)")
struct WorkingWiringTests {
    @Test func settingsHasItUnderSetup() throws {
        let text = EasySetupSourceTests.source("AmikaPhone/Views/PhoneViews.swift")
        let setup = try #require(text.range(of: ".accessibilityIdentifier(\"settingsSetup\")"))
        let working = try #require(text.range(of: "NavigationLink { WorkingScreen() } label: { Text(WorkingCheck.title) }"))
        let groups = try #require(text.range(of: "ForEach(SettingsGroup.allCases)"))
        #expect(setup.lowerBound < working.lowerBound && working.lowerBound < groups.lowerBound)
        #expect(text.contains(".accessibilityIdentifier(\"settingsWorking\")"))
    }

    @Test func setupsLastStepLinksToIt() {
        let text = EasySetupSourceTests.source("AmikaPhone/Onboarding/OnboardingViews.swift")
        #expect(text.contains("CardSecondaryButton(title: WorkingCheck.setupLink"))
        #expect(text.contains(".accessibilityIdentifier(\"onboardingWorking\")"))
        #expect(text.contains("WorkingScreen()"))
    }

    /// The made-up states are read only in a Debug build (the .ipa is Release).
    @Test func theFakesAreDebugOnly() throws {
        let text = EasySetupSourceTests.source("AmikaPhone/Views/WorkingViews.swift")
        let debug = try #require(text.range(of: "#if DEBUG"))
        let fake = try #require(text.range(of: "WorkingInputs.uiTest("))
        let end = try #require(text.range(of: "#endif"))
        #expect(debug.lowerBound < fake.lowerBound && fake.lowerBound < end.lowerBound)
    }
}

extension WorkingInputs {
    static func with(mind: MindDownloadState) -> WorkingInputs {
        var i = WorkingFixture.green
        i.mind = mind
        return i
    }

}

@Suite("Is she working? Her voice's line from LiteVoice's states (review-56 MUST 2)")
struct WorkingVoiceLineTests {
    static let bytes = 94_800_000

    /// Mapped from the state, not the status line: the lead's failed line reads "Her voice's download stopped: …",
    /// which a "Download stopped" prefix match took for "not downloaded".
    @Test func theLineFollowsTheDownloadsStateNotItsWords() {
        func of(_ state: VoiceDownloadState, disabled: Bool = false, bundled: Bool = false, ready: Bool = false) -> WorkingVoice {
            WorkingVoice.of(disabled: disabled, bundled: bundled, filesReady: ready, state: state, missingBytes: Self.bytes)
        }
        let failed = VoiceDownloadState.failed(.network, done: 0, total: Self.bytes)
        #expect(VoiceDownloadText.status(failed).hasPrefix("Her voice's download stopped"))
        #expect(of(failed) == .failed(bytes: Self.bytes))
        #expect(of(.failed(.checksum, done: 10, total: Self.bytes)) == .failed(bytes: Self.bytes))
        #expect(of(.paused(done: 10, total: Self.bytes)) == .failed(bytes: Self.bytes))
        #expect(of(.notDownloaded(bytes: Self.bytes)) == .notDownloaded(bytes: Self.bytes))
        #expect(of(.downloading(done: 10, total: Self.bytes)) == .downloading)
        #expect(of(.ready, ready: true) == .ready)
        #expect(of(failed, bundled: true) == .inApp)
        #expect(of(failed, disabled: true) == .stoppedOnce)
        let source = EasySetupSourceTests.source("AmikaPhone/Views/WorkingViews.swift")
        #expect(source.contains("WorkingVoice.of(") && !source.contains("status.hasPrefix"))
    }

    /// The fix names the button Settings → Her Mind → Lite Amika really shows, and says what she does meanwhile as the
    /// download's own line does: she replies in text (never "the iPhone's voice").
    @Test func theFixNamesTheRealButtonAndWhatSheDoesMeanwhile() throws {
        let button = VoiceDownloadText.downloadAlone(bytes: Self.bytes)
        #expect(button.hasPrefix("Download her voice ("))
        let lite = EasySetupSourceTests.source("AmikaPhone/Views/LiteViews.swift")
        #expect(lite.contains("Button(VoiceDownloadText.downloadAlone(bytes: voice.missingBytes))"))
        #expect(VoiceDownloadText.status(.notDownloaded(bytes: Self.bytes)).contains("She replies in text until it is"))
        for voice in [WorkingVoice.notDownloaded(bytes: Self.bytes), .failed(bytes: Self.bytes)] {
            let fix = try #require(WorkingCheck.voice(voice).fix)
            #expect(fix.hasPrefix("In Amika: Settings \u{2192} Her Mind \u{2192} Lite Amika, tap \(button)"), "\(fix)")
            #expect(fix.hasSuffix("She replies in text until it is here."), "\(fix)")
            #expect(!fix.contains("Kokoro") && !fix.contains("iPhone's voice"), "\(fix)")
        }
    }
}

@Suite("Is she working? The UI tests' four parts, each one screen at the default size")
struct WorkingAuditPartTests {
    /// Apple's audit scrolls a screen that does not fit, and scrolled text under the navigation bar failed contrast
    /// (Compile 50703078900, F-tests-12203). Halves were 760 to 900 pt at the default size in amber; the parts are cut so
    /// each fits the about 590 pt between the bars: the summary card and two rows, then three rows at most. Every row is
    /// in exactly one part, in the screen's order, and the summary card in the first part only.
    @Test func theFourPartsHoldEveryRowOnceAndTheSummaryOnce() throws {
        for state in ["amber", "green"] {
            let inputs = try #require(WorkingInputs.uiTest(state))
            let lines = WorkingCheck.lines(inputs)
            let parts = WorkingAuditPart.allCases
            #expect(parts.flatMap { $0.rows(lines) }.map(\.item) == lines.map(\.item), "\(state)")
            #expect(parts.allSatisfy { !$0.rows(lines).isEmpty }, "\(state)")
            #expect(parts.filter(\.showsSummary) == [.first])
            #expect(WorkingAuditPart.first.rows(lines).count <= 2)
            #expect(parts.allSatisfy { $0.rows(lines).count <= 3 })
        }
    }

    @Test func theLaunchArgumentNamesThePart() {
        #expect(WorkingAuditPart(rawValue: "first") == .first)
        #expect(WorkingAuditPart.allCases.map(\.rawValue) == ["first", "second", "third", "fourth"])
        #expect(WorkingAuditPart(rawValue: "top") == nil)
    }
}
