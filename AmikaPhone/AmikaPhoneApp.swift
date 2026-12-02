// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI

@main
struct AmikaPhoneApp: App {
    @State private var model: PhoneModel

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
            }
        }
    }
}
