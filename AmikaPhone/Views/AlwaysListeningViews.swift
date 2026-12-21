// Always Listening on the iPhone (D-007): the Settings switch with its one-time consent screen, the options page
// (phrase, battery floor, which device, Start/Stop for the iPhone, Debug counters). NOT COMPILED YET on Linux.
import SwiftUI
import AmikaCore

/// The Settings section: the switch (first time: the consent screen) and a link to the options.
struct AlwaysListeningSettingsSection: View {
    @Bindable var model: PhoneModel
    @State private var showingConsent = false

    var body: some View {
        Section {
            Toggle("Always Listening", isOn: Binding(
                get: { model.settings.alwaysListening },
                set: { on in
                    if on, !model.listening.consentGiven {
                        showingConsent = true
                    } else {
                        model.settings.alwaysListening = on
                    }
                }
            ))
            .accessibilityIdentifier("alwaysListeningToggle")
            Text(model.settings.alwaysListening
                 ? "Listening for \"\(model.settings.wakePhrase)\". Battery cost: not measured yet."
                 : "Off. Amika only hears you when you tap Talk.")
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            NavigationLink("Listening options") { AlwaysListeningOptionsView(model: model) }
                .accessibilityIdentifier("listeningOptionsLink")
        } header: {
            Text("Hey Amika")
        }
        .sheet(isPresented: $showingConsent) {
            ListeningConsentView(model: model, isPresented: $showingConsent)
        }
    }
}

/// The one-time consent screen (D-007): what is heard, where audio goes, that nothing is stored, the unknown battery
/// cost, and how to turn it off.
struct ListeningConsentView: View {
    @Bindable var model: PhoneModel
    @Binding var isPresented: Bool
    @State private var working = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Let Amika listen for \"\(model.settings.wakePhrase)\"?")
                        .font(.title2.bold())
                        .accessibilityIdentifier("alwaysListeningConsent")
                    point("ear", "What is heard",
                          "While it is on, the microphone stays open on the device you listen on: your Watch, or your iPhone too if you choose it in Listening options. When someone speaks, a clip of about 2 seconds is checked for the wake phrase.")
                    point("iphone", "Where audio goes",
                          "Wake clips go only from your Watch to your iPhone, which checks them on-device. They never go to the internet, a Mac or Apple's servers. Once she wakes, your request goes the same way as when you tap Talk: answered on your iPhone, or by your own Mac only if you set one up and it is chosen or needed (a Look, your mail). Say \"stop\" or \"that's all\" to end the talk.")
                    point("trash", "Nothing is stored",
                          "Each clip is checked in memory and erased. No recordings, no transcripts, no logs of what was said: only counts.")
                    point("battery.50", "Battery",
                          "The battery cost is not measured yet. Listening pauses below the battery floor you set (20% by default) and in Low Power Mode.")
                    point("power", "How to turn it off",
                          "Switch Always Listening off here, or tap Stop listening on the Watch. A call or Siri pauses it until you tap to resume.")
                    if let note = model.listening.permissionNote {
                        Label { Text(note) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    }
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { isPresented = false }
                        .accessibilityIdentifier("consentNotNow")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Turn On") {
                        working = true
                        Task {
                            let ok = await model.turnOnAlwaysListening()
                            working = false
                            if ok { isPresented = false }
                        }
                    }
                    .disabled(working)
                    .accessibilityIdentifier("consentTurnOn")
                }
            }
        }
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text)
            }
        } icon: {
            Image(systemName: symbol)
        }
    }
}

struct AlwaysListeningOptionsView: View {
    @Bindable var model: PhoneModel
    /// The phrase as typed; it is checked and saved on Return or when leaving the page, not per keystroke (review N6).
    @State private var phraseDraft = ""
    /// store-ready step 2: the counts are a developer tool, shown only with About > Developer's switch on.
    @AppStorage(DeveloperTools.defaultsKey) private var developerTools = false

    var body: some View {
        let listening = model.listening
        Form {
            Section("Wake phrase") {
                TextField("Hey Amika", text: $phraseDraft)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .onSubmit(savePhrase)
            }
            Section {
                Picker("Listen on", selection: $model.settings.listeningDevice) {
                    ForEach(ListeningDevice.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Stepper(value: $model.settings.listeningBatteryFloor, in: 0...100, step: 5) {
                    Text(model.settings.listeningBatteryFloor == 0
                         ? "Battery floor: never pause"
                         : "Pause below \(model.settings.listeningBatteryFloor)% battery")
                }
                Text("Quiet hours keep listening, but she answers with text and a tap, not her voice.")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section("Status") {
                if let line = listening.homeLine(settings: model.settings) {
                    Text(line)
                } else {
                    Text("Always Listening is off")
                }
                if listening.phoneEnabled {
                    if listening.canStart {
                        Button("Start listening on iPhone") { listening.tapStart() }
                    }
                    if listening.isListening {
                        Button("Stop listening on iPhone", role: .destructive) { listening.tapStop() }
                    }
                }
                if listening.machine.counters.wakes > listening.machine.counters.falseWakesReported {
                    Button("That wasn't me (false wake)") { listening.reportFalseWake() }
                }
            }
            #if AMIKA_DEVELOPER_TOOLS
            if developerTools {
                Section("Debug (counts only)") {
                    let phone = listening.machine.counters
                    LabeledContent("Watch clips checked here", value: "\(listening.watchSnippetsChecked)")
                    LabeledContent("Watch wakes", value: "\(listening.watchWakes)")
                    if let watch = listening.watchStatus {
                        LabeledContent("Watch clips sent", value: "\(watch.counters.snippetsSent)")
                        LabeledContent("Watch false wakes", value: "\(watch.counters.falseWakesReported)")
                        LabeledContent("Watch pauses", value: "\(watch.counters.pauses)")
                    }
                    LabeledContent("iPhone clips checked", value: "\(phone.snippetsChecked)")
                    LabeledContent("iPhone wakes", value: "\(phone.wakes)")
                    LabeledContent("iPhone false wakes", value: "\(phone.falseWakesReported)")
                    LabeledContent("iPhone pauses", value: "\(phone.pauses)")
                }
            }
            #endif
        }
        .onChange(of: model.settings) { model.pushSettings() }
        .onAppear { phraseDraft = model.settings.wakePhrase }
        .onDisappear(perform: savePhrase)
        .headerProminence(.increased)
        .navigationTitle("Always Listening")
    }
}

extension AlwaysListeningOptionsView {
    private func savePhrase() {
        let phrase = WakePhraseMatcher.sanitizedPhrase(phraseDraft)
        phraseDraft = phrase
        if phrase != model.settings.wakePhrase { model.settings.wakePhrase = phrase }
    }
}

/// One status line on Home, only when Always Listening is on.
struct ListeningHomeLine: View {
    @Bindable var model: PhoneModel

    var body: some View {
        if let line = model.listening.homeLine(settings: model.settings) {
            Label(line, systemImage: model.listening.isListening || model.listening.watchStatus?.state == "listening"
                  ? "ear.fill" : "ear")
                .font(.footnote)
                .accessibilityIdentifier("listeningHomeLine")
        }
    }
}
