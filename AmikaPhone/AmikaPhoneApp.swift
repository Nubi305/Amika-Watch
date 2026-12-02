// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI

@main
struct AmikaPhoneApp: App {
    @State private var model: PhoneModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Spec 22.1: activate WatchConnectivity on launch, before any UI.
        PhoneConnectivityManager.shared.activate()
        let model = PhoneModel()
        HourlyClipRenderer.shared.attach(model)  // hourly: her line as a clip for the Watch (docs/HOURLY.md)
        _model = State(initialValue: model)
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-AmikaAuditPlain") {
                AuditPlainScreen(inTabs: ProcessInfo.processInfo.arguments.contains("-AmikaAuditPlainTabs"))
            } else if ProcessInfo.processInfo.arguments.contains("-AmikaDesignShowcase") {
                DesignShowcase().amikaTheme()
            } else {
                PhoneRootView(model: model)
                    // Amika Pet: a Live Activity can only start in front, so try again when the app comes to the front.
                    .onChange(of: scenePhase) { _, phase in if phase == .active { model.publishPet() } }
            }
        }
        // Hourly (docs/HOURLY.md): re-book the iPhone's own hours on each return to the foreground and at its
        // background refresh (spec 18.6), not only when the Watch reports in (review B2).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") {
                Task { await HourlyClipRenderer.shared.prepareNextHour() }
            }
        }
        .backgroundTask(.appRefresh(HourlyClipRenderer.refreshIdentifier)) {
            await HourlyClipRenderer.shared.backgroundRefresh()
        }
    }
}

/// TEMPORARY audit experiment: the Camera screen's rows in stock SwiftUI (no Amika modifiers, theme or background),
/// to learn whether Apple's audit flags plain SwiftUI on this simulator runtime.
struct AuditPlainScreen: View {
    let inTabs: Bool
    @State private var manual = true
    @State private var auto = false

    var body: some View {
        if inTabs {
            TabView {
                Tab("Camera", systemImage: "eye.fill") { list }
                Tab("Other", systemImage: "gearshape.fill") { Text("Other") }
            }
        } else {
            list
        }
    }

    private var list: some View {
        NavigationStack {
            List {
                Section {
                    Text("Amika hasn't looked yet - Tap Look Now")
                    Button("Look Now") {}
                }
                Section("Toggles") {
                    Toggle("Manual Look", isOn: $manual)
                    Toggle("Auto Look", isOn: $auto)
                }
                Section("Log") {
                    Text("No photos taken")
                }
            }
            .navigationTitle("Eyes")
        }
    }
}
