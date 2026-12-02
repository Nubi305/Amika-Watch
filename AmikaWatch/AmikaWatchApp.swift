// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import SwiftUI

@main
struct AmikaWatchApp: App {
    @State private var model: WatchViewModel

    init() {
        // Spec 22.1: activate WatchConnectivity on launch, before any UI.
        WatchConnectivityManager.shared.activate()
        _model = State(initialValue: WatchViewModel())
    }

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-AmikaDesignShowcase") {
                DesignShowcase().amikaWatchStyle()
            } else {
                AmikaHomeView(model: model).amikaWatchStyle()
            }
        }
    }
}
