// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Debug builds only: the model host easy-setup's UI test stands in for Hugging Face (`-AmikaSeedMindDownload fakehost`).
// It records each request MindDownload sends it, and shows the count to the UI test as an invisible element, so the
// test can see that nothing was requested before the Download tap (D-290).
#if DEBUG
import Observation
import SwiftUI

@MainActor
@Observable
final class FakeModelHost {
    static let shared = FakeModelHost()
    static var isOn: Bool { MindDownload.seed == "fakehost" }

    private(set) var requests: [String] = []

    func requested(_ url: String) { requests.append(url) }
}

/// UI tests: "requests N" on an element with no size of its own to the eye (like the Watch's homeFaceFrame).
struct FakeModelHostLog: View {
    var body: some View {
        if FakeModelHost.isOn {
            Color.clear.frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("Fake model host")
                .accessibilityValue("requests \(FakeModelHost.shared.requests.count)")
                .accessibilityIdentifier("fakeModelHostLog")
        }
    }
}
#endif
