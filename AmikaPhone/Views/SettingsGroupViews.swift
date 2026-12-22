import AmikaCore
import SwiftUI

/// Settings' root is a short list of groups, each pushing its own screen, as iOS Settings does. One long Form of
/// about 30 screens at the largest text sizes was a real problem to find anything in (lead, run 47485494026; the
/// DynamicType test failed reaching into it for about 10 runs: F-ci-37, F-ci-39, F-ci-48, F-ci-53, F-apps-19, F-apps-32).
/// Every section stays its own View, so a section moves between groups whole.
enum SettingsGroup: String, CaseIterable, Identifiable {
    case bridge, hourly, voice, mind, privacy, appearance, about

    var id: String { rawValue }

    /// The row's title on the root and the pushed screen's navigation title. The Mac group's follows whether a Mac
    /// is paired: "Your Mac (optional)" with none, never "Bridge" (SettingsMacGroup).
    func title(macPaired: Bool) -> String {
        switch self {
        case .bridge: SettingsMacGroup.title(macPaired: macPaired)
        case .hourly: "Hourly & Watch"
        case .voice: "Voice & Listening"
        case .mind: "Her Mind"
        case .privacy: "Privacy & Data"
        case .appearance: "Appearance"
        case .about: "About & Debug"
        }
    }

    /// The root row's identifier (UI tests: SettingsNav.open).
    var identifier: String { "settingsGroup.\(rawValue)" }
}

/// One group's screen: its sections in their own Form, synced to the Watch on every change.
struct SettingsGroupScreen: View {
    let group: SettingsGroup
    @Bindable var model: PhoneModel

    var body: some View {
        Form {
            switch group {
            case .bridge:
                BridgeSettingsSection(model: model)
                MessageSourcesSettingsSection(model: model)
            case .hourly:
                HourlySettingsSection(model: model)
                WatchTalkSettingsSection(model: model)
            case .voice:
                VoiceSettingsSection(model: model)
                VoiceAtHourSettingsSection(model: model)  // voice at :00 (docs/VOICE.md)
                PresenceSettingsSection(model: model)  // presence: "Mm." while she thinks (docs/PRESENCE.md)
                AlwaysListeningSettingsSection(model: model)
            case .mind:
                // Her mind's download first, on its own screen (size, licence, Wi-Fi; ModelDownloadViews.swift): fourth,
                // below Art, Brain and Lite, eight swipes never reached its row at the largest size (probe run 47538123209).
                MindDownloadLinkSection()
                AmikaArtSettingsSection()
                BrainSettingsSection(model: model)  // Her mind: Auto, Mac, iPhone (docs/PHONE_BRAIN.md)
                LiteSettingsSection(model: model)
                MomentsSettingsSection(model: model)  // v1.5 heart & rituals (HeartRelay.swift)
                DayContextSettingsSection(model: model)  // calendar, weather, home (docs/CONTEXT.md)
                SoulSettingsSection(model: model)  // SOUL.md and AGENT.md (SoulViews.swift, docs/briefs/soul.md)
            case .privacy:
                MemorySettingsSection()  // what she remembers: see, fix, forget (MemoryViews.swift)
                PrivacySettingsSection(model: model)
                CrisisSettingsSection(model: model)
                KeepMemorySection(model: model)
                DeleteAllSection(model: model)
            case .appearance:
                AppearanceSettingsSection()
                FloatSettingsSection()  // docs/briefs/float.md: she floats over the screen
            case .about:
                AboutSettingsSection()
                CrashReportsSettingsSection()  // crash-hunt: their crash and hang reports, in every build
                DebugSettingsSection(model: model)
            }
        }
        .onChange(of: model.settings) { model.pushSettings() }
        .headerProminence(.increased)
        .amikaScreenBackground()
        .navigationTitle(group.title(macPaired: !model.apiKey.isEmpty))
        // Inline, as iOS Settings' own pushed screens: a large title collapsed while Apple's audit scrolled the page,
        // every row moved up 52 pt mid-audit and texts failed contrast (Her Mind dark, lead run 47537418155; the same
        // 52 pt in Privacy & Data dark, probe run 47531554516).
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BridgeSettingsSection: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Section(SettingsMacGroup.sectionHeader(macPaired: !model.apiKey.isEmpty)) {
            // Pairing first: it is this screen's main step, and as the section's last row it sat below the fold, out
            // of the lazy Form's tree, so a test waiting for it found nothing (lead run 47514814572,
            // PairingUITests.testSettingsPairBridgeOpensTheScanner). The address and key below are the fallback.
            NavigationLink { PairingView(model: model) } label: { Text("Pair Bridge").font(.body) }
                .accessibilityIdentifier("pairBridgeButton")
            // Placeholders in the palette's secondary text colour: the system placeholder grey has no
            // element of its own and is the likeliest "Contrast failed" with no element in Settings dark
            // (CI run 47009983251).
            TextField("http://192.168.1.10:8000", text: $model.bridgeURL,
                      prompt: Text("http://192.168.1.10:8000").foregroundStyle(Color(palette.textSecondary)), axis: .vertical)
                .lineLimit(1...3).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                // A new field at each text size, as the thread's Reply field (D-266): a vertical-axis field grew during
                // the audit's own text-size change and moved the rows below it. Here 'Wrong IP? ...' failed contrast
                // in the light audit though it measured 16.96:1 where it rests (probe run 47522393927). That this is
                // the same cause is a guess from D-266; SettingsGroupsUITests now prints every row's shift to settle it.
                .id(typeSize)
                .onChange(of: model.bridgeURL) { _, url in
                    let oneLine = url.filter { !$0.isNewline }
                    if oneLine != url { model.bridgeURL = oneLine }
                }
            SecureField("Bridge API key", text: $model.apiKey,
                        prompt: Text("Bridge API key").foregroundStyle(Color(palette.textSecondary)))
            Button("Save & Test Connection") {
                model.saveConnection()
                Task { await model.testConnection() }
            }
            // Title over value, so a long status never squeezes the title at large text sizes; no row
            // icons here, which the audit flagged as only partly scaling (D-25).
            // No Mac paired: the Setup card's Mac row (SetupStatus), not "Bridge offline" (the lead's review E1:
            // nothing on the iPhone-only path says Bridge, Demo or Connect). Paired: the Bridge's own status.
            if model.apiKey.isEmpty {
                let mac = SetupStatus.macRow(.notPaired)  // the Setup card's own words (SetupStatus), one source
                StatusRow(title: mac.title, value: mac.line)
            } else {
                StatusRow(title: "Bridge", value: model.bridgeStatus)
            }
            StatusRow(title: "OpenAmika", value: OpenAmikaStatus.text(model.openAmikaStatus))
            ConnectionHelpRows(model: model)  // phone-wiring: clock, hints, "Bridge moved?"
            if let warning = model.urlWarning {
                Text(warning).font(.footnote).foregroundStyle(.amikaText)
            }
            PublicWiFiNote()  // resilience: this Wi-Fi is not home (spec 20.1 threat 7)
        }
    }
}

struct MessageSourcesSettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section(amika: "Message sources") {
            Toggle("Gmail", isOn: $model.settings.gmail)
            Toggle("Outlook", isOn: $model.settings.outlook)
            // D-45: no iMessage switch (it needs a Mac Bridge that v1 does not have).
            NavigationLink("Accounts") { MailAccountsScreen(model: model) }
                .accessibilityIdentifier("mailAccountsLink")
        }
    }
}

struct HourlySettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section(amika: "Hourly") {
            Toggle("Hourly Time Voice", isOn: $model.settings.hourlyTimeVoice)
            Toggle("Hourly Digest", isOn: $model.settings.hourlyDigest)
            Toggle("Quiet Hours", isOn: $model.settings.quietHours.enabled)
            QuietHoursLink(model: model)
            Toggle("Haptics only", isOn: $model.settings.hapticsOnly)
            // Wrist part 1: an hour with no new message that needs you.
            Picker("Hour with nothing new", selection: $model.settings.nothingNewHour) {
                ForEach(NothingNewHour.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .accessibilityIdentifier("nothingNewHourPicker")
        }
    }
}

struct WatchTalkSettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section {
            Picker("Talk mode", selection: $model.settings.talkMode) {
                ForEach(TalkMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .accessibilityIdentifier("talkModePicker")
            Text(model.settings.talkMode.detail).font(.footnote)
            LabeledContent("Quick Ideas", value: model.ideaRelay.waitingLine ?? "All sent")
            if let problem = model.ideaRelay.lastError { Text(problem).font(.footnote) }  // refused, dropped or Bridge off
        } header: {
            Text("Watch Talk").foregroundStyle(.amikaText)
        } footer: {
            Text("Hands-free: Double Tap the Talk button, or run \"Talk to Amika\" from the Shortcuts app.").foregroundStyle(.amikaText)
        }
    }
}

struct VoiceSettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section(amika: "Voice") {
            Toggle("Amika voice", isOn: $model.settings.voice)
            Picker("Voice speed", selection: $model.settings.voiceSpeed) {
                ForEach(VoiceSpeed.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }
            Toggle("Voice during workouts", isOn: $model.settings.voiceDuringWorkout)
            Toggle("Amika voice with VoiceOver", isOn: $model.settings.voiceWithVoiceOver)
            Toggle("Haptics", isOn: $model.settings.haptics)
        }
    }
}

struct AmikaArtSettingsSection: View {
    var body: some View {
        Section {
            ArtPackRow()
            Live2DToggle()
        } header: {
            Text("Amika").foregroundStyle(.amikaText)
        } footer: {
            Text("Amika's art downloads from your Mac through the Bridge when it has one. The Live2D switch shows OpenAmika's own Live2D model on Home instead.").foregroundStyle(.amikaText)
        }
    }
}

struct PrivacySettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section(amika: "Privacy") {
            Toggle("Health Context", isOn: $model.settings.healthContext)
            FaceIDLockToggle()
        }
    }
}

struct CrisisSettingsSection: View {
    @Bindable var model: PhoneModel
    /// The crisis screen's status (PhoneCrisisScreen, read off main at launch): phrases only is never silent.
    @State private var screenStatus = PhoneCrisisScreen.shared.status

    var body: some View {
        Section {
            CrisisSettingsRows(settings: $model.settings)
            Text(CrisisScreenChoice.settingsLine(screenStatus))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("crisisScreenStatus")
                .task {
                    // Still loading when Settings opened: look again until the launch's load has ended.
                    while screenStatus == .notLoaded, !Task.isCancelled {
                        try? await Task.sleep(for: .milliseconds(500))
                        screenStatus = PhoneCrisisScreen.shared.status
                    }
                }
        } header: {
            Text("Crisis support").foregroundStyle(.amikaText)
        } footer: {
            Text("If something you say sounds like you're in crisis, a card with free helplines shows beside her reply. On this iPhone she learns nothing from that message.").foregroundStyle(.amikaText)
        }
    }
}

struct AppearanceSettingsSection: View {
    @AppStorage("amikaTheme") var theme = AmikaTheme.pink.rawValue
    @AppStorage(FullBodySwitch.key) var fullBody = FullBodySwitch.defaultOn
    @State private var picking = false
    private var her3D: Her3DModel { Her3DModel.shared }

    var body: some View {
        Section {
            // Steal list #38: Amika Pink (follows light/dark) / Dark / Light. Applied by .amikaTheme().
            Picker("Theme", selection: $theme) {
                ForEach(AmikaTheme.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
            }
            .accessibilityIdentifier("themePicker")
            // docs/briefs/one-look.md: what every screen shows, her 3D model, her art pack, or nothing imported.
            LabeledContent("Her look", value: HerLookSource.settingsLine)
                .accessibilityIdentifier("herLookStatus")
            // Home shows her and the widgets can't: say so, and what fixes it.
            if HerLookSource.now(on: .home).look != .placeholder, !HerLookSharing.extensionsShare {
                Text(HerLookText.extensionsCannotShow)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(.amikaText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("herLookNoAppGroup")
            }
            // docs/briefs/alive-body.md: her whole body on Home instead of head and shoulders.
            Toggle(FullBodySwitch.title, isOn: $fullBody)
                .accessibilityIdentifier("fullBodySwitch")
            // Round 3: her own VRM from VRoid Studio, checked and tuned here, kept only on this iPhone (Live3DImport.swift).
            Button(Her3DModelText.importTitle) { picking = true }
                .disabled(her3D.working != nil)
                .accessibilityIdentifier("importHer3DModel")
            if her3D.kept {
                Button(Her3DModelText.removeTitle, role: .destructive) { her3D.remove() }
                    .disabled(her3D.working != nil)
                    .accessibilityIdentifier("removeHer3DModel")
            }
            if let working = her3D.working {
                HStack {
                    ProgressView()
                    Text(working).foregroundStyle(.amikaText)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Appearance")
                .foregroundStyle(.amikaText)
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if let result = her3D.lastResult {
                    Text(result).foregroundStyle(.amikaText).accessibilityIdentifier("her3DModelResult")
                }
                Text(her3D.kept
                     ? "Her 3D model shows in the app, in beta. Her floating window, widgets, notifications and your Watch show her art pack."
                     : "Only the look you import shows: her 3D model, or her art pack (Amika's art).").foregroundStyle(.amikaText)
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: Her3DModelTypes.all) { result in
            guard case .success(let url) = result else { return }
            Task { await her3D.importModel(from: url) }
        }
    }
}

struct AboutSettingsSection: View {
    var body: some View {
        Section(amika: "About") {
            LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")
            ShowSetupAgainRow()  // spec 16.2: first-run again (Onboarding/OnboardingViews.swift)
            SideloadExpiryRow()
            CheckupRow()  // she tests herself on this iPhone and the Watch (CheckupViews.swift)
            // The notices of what the apps ship (THIRD_PARTY_NOTICES.md, bundled): a licence condition (MIT, Apache-2.0).
            NavigationLink(LicensesText.title) { LicensesScreen() }
                .accessibilityIdentifier("licensesLink")
        }
    }
}

/// Settings > About > Licenses: THIRD_PARTY_NOTICES.md from the app's bundle, as plain text that scrolls. One row
/// per paragraph, so a lazy list keeps a long licence text cheap at every text size.
struct LicensesScreen: View {
    private let paragraphs: [LicensesText.Paragraph] = {
        let url = Bundle.main.url(forResource: "THIRD_PARTY_NOTICES", withExtension: "md")
        return LicensesText.paragraphs(url.flatMap { try? String(contentsOf: $0, encoding: .utf8) })
    }()

    var body: some View {
        List {
            Text(LicensesText.intro)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.amikaText)
                .accessibilityIdentifier("licensesHeadline")
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                if paragraph.heading {
                    Text(paragraph.text)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.amikaText)
                        .accessibilityAddTraits(.isHeader)
                } else {
                    Text(paragraph.text)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.amikaText)
                        .textSelection(.enabled)
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle(LicensesText.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// crash-hunt (docs/briefs/crash-hunt.md): the crash and hang reports MetricKit kept on this iPhone, one tap from
/// Settings > About in every build (TestFlight's too), not only under Debug Info. Nothing is sent: Share hands them to
/// the share sheet only when they tap it (D-188).
struct CrashReportsSettingsSection: View {
    var body: some View {
        Section {
            NavigationLink(DiagnosticsText.section) { CrashReportsScreen() }
                .accessibilityIdentifier("crashReportsLink")
        } footer: {
            Text(DiagnosticsText.note).foregroundStyle(.amikaText)
        }
    }
}

/// The crash and hang reports on a screen of their own (DiagnosticsSection, as Debug Info shows it).
struct CrashReportsScreen: View {
    var body: some View {
        Form {
            ShieldStepDownSection()  // crash-shield: what stepped down on this build, each with Try again
            ShieldReportsSection()  // crash-shield: the reports kept here (this iPhone's and the Watch's), each sendable
            DiagnosticsSection(diagnostics: DeviceDiagnostics.shared)
        }
        .scrollEdgeEffectHidden(true, for: .bottom)
        .amikaScreenBackground()
        .navigationTitle(DiagnosticsText.section)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

struct DebugSettingsSection: View {
    let model: PhoneModel

    var body: some View {
        Section(amika: "Debug") {
            NavigationLink("Lab") { PhoneLabView(lab: model.lab) }
                .accessibilityIdentifier("labLink")
            NavigationLink("Lab: her two minds") { BrainLabScreen(model: model) }  // docs/LAB.md, docs/PHONE_BRAIN.md
                .accessibilityIdentifier("brainLabLink")
            NavigationLink("Debug Info") { DebugScreen(model: model) }
                .accessibilityIdentifier("debugInfoLink")
            NavigationLink("Feedback & My Data") { FeedbackScreen(model: model) }
                .accessibilityIdentifier("feedbackLink")
            WatchLinkRows()  // resilience: activation, paired, Watch app installed (spec 17.6)
        }
    }
}
