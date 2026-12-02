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
            PhoneRootView(model: model)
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
