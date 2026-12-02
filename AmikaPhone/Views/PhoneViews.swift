// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI
import AmikaCore

/// Amika pink, readable as text: bright #FF6FAE on dark backgrounds, deep rose #B3125A (6.4:1 on white) on light ones.
/// The bright pink alone is 2.4:1 on white and failed the accessibility audit (spec 16.9, 19.1).
private let pink = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
        ? UIColor(red: 1, green: 0x6F / 255, blue: 0xAE / 255, alpha: 1)
        : UIColor(red: 0xB3 / 255, green: 0x12 / 255, blue: 0x5A / 255, alpha: 1)
})

struct PhoneRootView: View {
    @Bindable var model: PhoneModel

    var body: some View {
        TabView {
            Tab("Amika", systemImage: "sparkles") { HomeView(model: model) }
            Tab("Chat", systemImage: "bubble.left.and.bubble.right") { ChatView(model: model) }
            Tab("Digest", systemImage: "envelope.fill") { PhoneDigestView(model: model) }
            Tab("Camera", systemImage: "eye.fill") { CameraView(model: model) }
            Tab("Settings", systemImage: "gearshape.fill") { PhoneSettingsView(model: model) }
        }
        .tint(pink)
    }
}

/// Screen 1 (spec 4.2). Live2D comes in M4 (renderer chosen then, spec 12); until then a placeholder stage.
struct HomeView: View {
    @Bindable var model: PhoneModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 24).fill(pink.opacity(0.15))
                    VStack {
                        Image(systemName: "person.crop.circle.fill").resizable().scaledToFit().frame(maxWidth: 140)
                            .foregroundStyle(pink).accessibilityHidden(true)
                        Text("Amika").font(.title2.bold()).foregroundStyle(.primary)
                    }
                    .padding(.vertical, 24)
                }
                Text(model.chat.last(where: \.fromAmika)?.text ?? "Say Hi to Amika to start").multilineTextAlignment(.center)
                if let look = model.lastLook {
                    Label("Last look: \(look.text)", systemImage: "eye").font(.footnote)
                }
                Text(model.watchReachable ? "Watch connected" : "Watch not connected").font(.footnote).foregroundStyle(.primary)
                HelpersRow(phone: model)  // v1.5 approvals and jobs (HelpersRow.swift)
            }
            .padding()
        }
    }
}

/// Screen 2 (spec 4.2). Bridge-held history arrives in M4 (/chat/history); until then the turns relayed this session.
struct ChatView: View {
    @Bindable var model: PhoneModel

    var body: some View {
        NavigationStack {
            List {
                if model.chat.isEmpty { Text("Say Hi to Amika to start") }
                ForEach(model.chat) { line in
                    VStack(alignment: .leading) {
                        HStack(spacing: 6) {
                            Text(line.fromAmika ? "Amika" : "You").font(.caption.weight(.semibold)).foregroundStyle(line.fromAmika ? pink : .primary)
                            if line.mode == .lite && line.fromAmika { LiteBadge() }
                        }
                        Text(line.text)
                    }
                }
                if !model.liteDraft.isEmpty {
                    HStack(alignment: .top) { LiteBadge(); Text(model.liteDraft) }
                }
                if model.showsLite, let reason = model.liteSwitch.reason { Text(reason.banner).font(.footnote).fixedSize(horizontal: false, vertical: true) }
            }
            .navigationTitle("Chat")
        }
    }
}

/// Screen 3 (spec 4.2, 16.6): 50 items, search, pull to refresh, reply with suggested reply chip.
struct PhoneDigestView: View {
    @Bindable var model: PhoneModel

    var body: some View {
        NavigationStack {
            List {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Name, subject or text", text: $model.digestSearch, axis: .vertical)
                        .lineLimit(1...3).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityLabel("Search messages")
                }
                if let error = model.digestError {
                    Label { Text(error) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red) }
                }
                if model.digest != nil, model.digestError == nil, model.searchedDigest.isEmpty {
                    Text(model.digestSearch.isEmpty ? DigestText.allCaughtUp : "No matches")
                }
                ForEach(model.searchedDigest) { item in
                    NavigationLink { PhoneThreadView(model: model, item: item) } label: {
                        let pill = DigestText.pill(item.urgency)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.senderName).font(.headline)
                                Spacer()
                                Text(item.source.rawValue.capitalized).font(.caption)
                            }
                            Text(item.subject).font(.subheadline)
                            Text(item.snippet).font(.footnote).lineLimit(2)
                            Label(pill.label, systemImage: pill.symbol).font(.caption)
                        }
                    }
                }
            }
            .refreshable { await model.refreshDigest(force: true) }
            .task { await model.refreshDigest() }
            .navigationTitle(model.digest.map { "\($0.needsReplyCount) need you" } ?? "Digest")
        }
    }
}

struct PhoneThreadView: View {
    @Bindable var model: PhoneModel
    let item: DigestItem
    @State private var draft = ""
    @State private var status = ""
    @State private var confirming = false

    var body: some View {
        Form {
            Section { Text(item.snippet) } header: { Text("\(item.senderName) - \(item.subject)") }
            Section {
                TextField("Reply", text: $draft, axis: .vertical)
                if let suggestion = item.suggestedReply {
                    Button(suggestion) { draft = suggestion }  // a chip, never auto-sent (spec 19.3)
                }
                Button("Send") { confirming = true }.disabled(draft.isEmpty)
                if !status.isEmpty { Text(status).font(.footnote) }
            }
        }
        .confirmationDialog("Send reply to \(item.senderName)?", isPresented: $confirming) {
            Button("Send") { Task { status = await model.sendReply(item, text: draft) } }
            Button("Cancel", role: .cancel) {}
        }
    }
}

/// Screen 4 (spec 4.2, 19.3): last description, Look Now, and the log proving no photo is kept.
struct CameraView: View {
    @Bindable var model: PhoneModel
    @State private var looking = false
    @State private var answer = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let look = model.lastLook {
                        Text(look.text)
                        Text(look.at, style: .time).font(.caption)
                    } else {
                        Text("Amika hasn't looked yet - Tap Look Now")
                    }
                    Button(looking ? "Amika is looking..." : "Look Now") {
                        looking = true
                        Task {
                            answer = await model.lookNow().description
                            looking = false
                        }
                    }
                    .disabled(looking)
                    .accessibilityIdentifier("lookNowButton")
                    if !answer.isEmpty { Text(answer).font(.footnote) }
                }
                Section("Toggles") {
                    Toggle("Manual Look", isOn: $model.settings.manualLook)
                    Toggle("Auto Look", isOn: $model.settings.autoLook)
                }
                Section("Log") {
                    if model.cameraLog.isEmpty { Text("No photos taken") }
                    ForEach(model.cameraLog, id: \.self) { Text($0).font(.footnote) }
                }
            }
            .onChange(of: model.settings) { model.pushSettings() }
            .headerProminence(.increased)
            .navigationTitle("Eyes")
        }
    }
}

/// Screen 5 (spec 4.2): Bridge connection + every setting, synced to the Watch.
struct PhoneSettingsView: View {
    @Bindable var model: PhoneModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Bridge") {
                    TextField("http://192.168.1.10:8000", text: $model.bridgeURL, axis: .vertical)
                        .lineLimit(1...3).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onChange(of: model.bridgeURL) { _, url in
                            let oneLine = url.filter { !$0.isNewline }
                            if oneLine != url { model.bridgeURL = oneLine }
                        }
                    SecureField("Bridge API key", text: $model.apiKey)
                    Button("Save & Test Connection") {
                        model.saveConnection()
                        Task { await model.testConnection() }
                    }
                    LabeledContent("Bridge", value: model.bridgeStatus)
                    LabeledContent("OpenAmika", value: model.openAmikaStatus)
                    if let warning = model.urlWarning {
                        Text("\(Image(systemName: "exclamationmark.triangle.fill")) \(warning)").font(.footnote)
                    }
                }
                Section("Hourly") {
                    Toggle("Hourly Time Voice", isOn: $model.settings.hourlyTimeVoice)
                    Toggle("Hourly Digest", isOn: $model.settings.hourlyDigest)
                    Toggle("Quiet Hours", isOn: $model.settings.quietHours.enabled)
                    Toggle("Haptics only", isOn: $model.settings.hapticsOnly)
                }
                Section("Voice") {
                    Toggle("Amika voice", isOn: $model.settings.voice)
                    Picker("Voice speed", selection: $model.settings.voiceSpeed) {
                        ForEach(VoiceSpeed.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    Toggle("Voice during workouts", isOn: $model.settings.voiceDuringWorkout)
                    Toggle("Amika voice with VoiceOver", isOn: $model.settings.voiceWithVoiceOver)
                    Toggle("Haptics", isOn: $model.settings.haptics)
                }
                Section("Privacy") {
                    Toggle("Health Context", isOn: $model.settings.healthContext)
                }
                Section("Message sources") {
                    Toggle("Gmail", isOn: $model.settings.gmail)
                    Toggle("Outlook", isOn: $model.settings.outlook)
                    Toggle("iMessage (requires Mac Bridge)", isOn: $model.settings.iMessage)
                }
                LiteSettingsSection(model: model)
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")
                }
                Section("Debug") {
                    NavigationLink("Lab") { PhoneLabView(lab: model.lab) }
                        .accessibilityIdentifier("labLink")
                }
            }
            .onChange(of: model.settings) { model.pushSettings() }
            .headerProminence(.increased)
            .navigationTitle("Settings")
        }
    }
}
