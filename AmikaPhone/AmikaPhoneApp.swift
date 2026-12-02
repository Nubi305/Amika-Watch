// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI

@main
struct AmikaPhoneApp: App {
    @State private var model: PhoneModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Spec 22.1: activate WatchConnectivity on launch, before any UI.
        PhoneConnectivityManager.shared.activate()
        _model = State(initialValue: PhoneModel())
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-AmikaDesignShowcase") {
                DesignShowcase().amikaTheme()
            } else {
                PhoneRootView(model: model)
                    // Amika Pet: a Live Activity can only start in front, so try again when the app comes to the front.
                    .onChange(of: scenePhase) { _, phase in if phase == .active { model.publishPet() } }
            }
        }
    }
}
