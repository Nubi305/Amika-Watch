import AmikaCore
import SwiftUI

// smart-home (docs/briefs/smart-home.md): Settings > Her soul > Her home. Their two switches (AGENT.md home.read and
// home.control), the home as iOS gave it, and their list of what she may change, chosen here only. Nothing asks iOS for
// their home until a switch is on (review-54: "ask first" waits for their tap on Show my home too); with control off
// the list is hidden.

struct HomeSettingsScreen: View {
    @State private var policy = AgentPolicy()
    @State private var load: HomeLoad?
    @State private var loading = false
    @State private var book = HomeBook()
    @State private var requests = 0
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    private var reads: String { policy.settings[HomeHands.readTool] ?? AgentPolicy.ask }
    private var controls: String { policy.settings[HomeHands.controlTool] ?? AgentPolicy.off }

    var body: some View {
        Form {
            Section {
                Picker("Read my home", selection: binding(HomeHands.readTool, reads)) {
                    Text("On").tag(AgentPolicy.on)
                    Text("Ask first").tag(AgentPolicy.ask)
                    Text("Off").tag(AgentPolicy.off)
                }
                .accessibilityIdentifier("home.read")
                Picker("Change my home", selection: binding(HomeHands.controlTool, controls)) {
                    Text("On").tag(AgentPolicy.on)
                    Text("Ask first").tag(AgentPolicy.ask)
                    Text("Off").tag(AgentPolicy.off)
                }
                .accessibilityIdentifier("home.control")
            } footer: {
                Text("She reads your lights, plugs, thermostat, locks and doors when you ask. She changes only what you pick below, checks each change with your Home and tells you if it didn't take. Locks, doors, garage doors and alarms always need your yes on this iPhone, unlocked; never from your Watch or Siri, and she never unlocks anything on her own.")
                    .foregroundStyle(.amikaText)
            }
            Section(amika: "Your home") {
                if !PhoneHome.built {
                    Text(HomeHands.Lines.notBuilt).accessibilityIdentifier("home.status")
                } else if loading {
                    ProgressView()
                } else if case .home(let home)? = load {
                    LabeledContent("Home", value: home.name).accessibilityIdentifier("home.status")
                } else if let load {
                    Text(HomeHands.Lines.load(load)).accessibilityIdentifier("home.status")
                    Button("Try again") { Task { await refresh() } }
                } else {
                    Button("Show my home") { Task { await refresh() } }.accessibilityIdentifier("home.show")
                }
            }
            if uiTest {
                // The UI test's probe (HomeSettingsUITests): how many times she reached for HMHomeManager.
                Section { Text("manager requests: \(requests)").accessibilityIdentifier("home.probe") }
            }
            if controls != AgentPolicy.off, case .home(let home)? = load {
                Section {
                    ForEach(home.devices) { device in
                        Toggle(isOn: allowed(device.id, name: device.name)) {
                            VStack(alignment: .leading) {
                                Text(device.name)
                                if let room = device.room { Text(room).font(.caption).foregroundStyle(.amikaText) }
                            }
                        }
                        .accessibilityIdentifier("home.allow.\(device.id)")
                    }
                    ForEach(home.scenes) { scene in
                        Toggle("Scene: \(scene.name)", isOn: allowed(scene.id, name: scene.name))
                            .accessibilityIdentifier("home.allow.\(scene.id)")
                    }
                } header: {
                    Text("What she may change")
                        .foregroundStyle(.amikaText)
                } footer: {
                    Text("Only what's on here. Delete All forgets this list.").foregroundStyle(.amikaText)
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle("Her home")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            policy = PhoneSoul.policy()
            book = PhoneHome.shared.book
            load = PhoneHome.shared.lastLoad
            // A switch on: they chose to let her use it, so iOS may ask now. Ask first or off: nothing is asked until
            // they tap Show my home.
            // (A build without HomeKit still goes through PhoneHome, which counts the request and says notBuilt: the
            // UI test's probe sees the same decision a HomeKit build makes.)
            if load == nil, reads == AgentPolicy.on || controls == AgentPolicy.on { await refresh() }
            requests = PhoneHome.shared.managerRequests
        }
    }

    private func refresh() async {
        loading = true
        load = await PhoneHome.shared.refresh()
        book = PhoneHome.shared.book
        requests = PhoneHome.shared.managerRequests
        loading = false
    }

    private func binding(_ id: String, _ current: String) -> Binding<String> {
        Binding(get: { current }, set: { value in
            PhoneSoul.setTool(id, value)
            policy = PhoneSoul.policy()
        })
    }

    private func allowed(_ id: String, name: String) -> Binding<Bool> {
        Binding(get: { book.allowlist.contains(id) }, set: { on in
            PhoneHome.shared.allow(id, name: name, on)
            book = PhoneHome.shared.book
        })
    }
}
