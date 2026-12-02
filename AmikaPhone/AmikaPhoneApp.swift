// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI

@main
struct AmikaPhoneApp: App {
    @State private var model: PhoneModel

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
    }
}
