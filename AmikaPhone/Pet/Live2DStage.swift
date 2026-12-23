// The Live2D switch (D-28), off by default: Settings > Amika > "OpenAmika Live2D model". When on, Home shows
// OpenAmika's own Live2D model, loaded from the user's PC through the Bridge (/live2d/*) and drawn by OpenAmika's own
// Cubism Web runtime in a WKWebView. Nothing Live2D is bundled in this app (docs/ALIVE.md "Live2D switch").
//
// - The page is ours (Live2DScheme.pageHTML, AmikaCore); scripts and model come through the `amika-live2d:` scheme,
//   whose handler fetches from the Bridge with the API key in Swift: the key never enters web content, and web content
//   can reach only /live2d/... (Live2DScheme.bridgePath, tested in AmikaCore).
// - Non-persistent website data store: the model stays in memory, never on disk.
// - Her mouth follows our lip-sync (VoiceMouth, fed by the iPhone's voice player PhoneVoice) through
//   `amikaMouth(open, form)`, written in the model's beforeModelUpdate so motions do not overwrite it.
// - Until the page says "ready" (or when OpenAmika is off, or no model), her own look shows instead; after a
//   failure it tries again (HomeAvatar.retryAfter, the switch, Home appearing).
import SwiftUI
import WebKit
import AmikaCore

enum Live2DSwitch {
    static let key = "amika.live2d.enabled"
}

struct HomeAvatar: View {
    let state: PetState
    let size: CGFloat
    /// The screen's width (her square may be wider than it): her whole body is fitted inside it.
    var windowWidth: CGFloat = .infinity
    /// Her whole figure's width on Home (HomeStage.wholeFigure): her body is framed to its own box, `bodyWidth` x
    /// `size`. nil: her square.
    var bodyWidth: CGFloat? = nil
    let client: () -> BridgeClient?
    @AppStorage(Live2DSwitch.key) private var live2d = false
    /// Settings > Appearance > "Show her full body" (docs/briefs/alive-body.md): her whole body, three-quarter.
    @AppStorage(FullBodySwitch.key) private var fullBody = FullBodySwitch.defaultOn
    @State private var status: Live2DStatus = .loading

    /// After a failure (OpenAmika off, no model, a load error) her own look shows; the model is tried again after
    /// this long, when the switch is turned on again, and when Home appears.
    static let retryAfter: Duration = .seconds(60)

    var body: some View {
        stage
            .onChange(of: live2d) { status = .loading }
            .onAppear { if status == .failed { status = .loading } }
            .task(id: status) {
                guard status == .failed else { return }
                try? await Task.sleep(for: Self.retryAfter)
                if !Task.isCancelled { status = .loading }
            }
    }

    @ViewBuilder private var stage: some View {
        if live2d, let client = client(), status != .failed {
            ZStack {
                if status != .ready { HerLookStage(surface: .home, state: state, size: size, windowWidth: windowWidth) }
                Live2DStage(client: client, status: $status)
                    // Her square, as her own look's: Home's words start below her chin at the same place either way
                    // (AmikaCore PhoneHomeLayout.wordsStart).
                    .frame(width: size, height: size)
                    .opacity(status == .ready ? 1 : 0)
                    .accessibilityElement()
                    .accessibilityLabel(state.spokenLabel)
                    .accessibilityAddTraits(.isImage)
                    .accessibilityIdentifier("amikaLive2D")
                    .accessibilityHidden(status != .ready)
            }
        } else {
            HerLookStage(surface: .home, state: state, size: size, windowWidth: windowWidth, bodyWidth: bodyWidth,
                         wholeBody: fullBody)
        }
    }
}

/// Her on the iPhone, the one view that can also draw her 3D model: what HerLookSource says, in her square `size`.
struct HerLookStage: View {
    let surface: HerSurface
    let state: PetState
    let size: CGFloat
    var windowWidth: CGFloat = .infinity
    var bodyWidth: CGFloat? = nil
    /// Her whole figure when the pack has it, not her head and shoulders.
    var wholeBody = false
    /// Her model did not load (it is unreadable while the iPhone is locked): her pack shows until the app is in front
    /// again, or another model is imported.
    @State private var failedRevision: String?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let revision = Live3DStage.revision
        ZStack {
            if HerLookSource.now(on: surface).look == .model3D, failedRevision != revision {
                // Her whole body in her square, as her full body is: Home's layout is unchanged. Another model
                // imported (Live3DImport.swift), or a test's clip recording finished: a fresh stage loads.
                Live3DStage(state: state, size: size) { failedRevision = revision }
                    .id(revision)
            } else if wholeBody {
                AliveBodyView(state: state, framing: .threeQuarter, height: size, maxWidth: windowWidth)
                    .frame(width: bodyWidth ?? size, height: size, alignment: .top)
            } else {
                AmikaAvatar(state: state, size: size, surface: surface)
            }
        }
        .onChange(of: phase) { if phase == .active { failedRevision = nil } }
    }
}

enum Live2DStatus: Equatable { case loading, ready, failed }

/// Serves `amika-live2d://bridge/...`: our page, and the Bridge's /live2d/* routes with the key added here.
@MainActor
final class Live2DSchemeHandler: NSObject, WKURLSchemeHandler {
    private let client: BridgeClient
    private var running: [ObjectIdentifier: Task<Void, Never>] = [:]

    init(client: BridgeClient) {
        self.client = client
    }

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return fail(task) }
        if url.scheme == Live2DScheme.scheme, url.host == Live2DScheme.host, url.path == Live2DScheme.pageURL.path {
            return reply(task, url: url, status: 200, type: "text/html", body: Data(Live2DScheme.pageHTML.utf8))
        }
        guard let path = Live2DScheme.bridgePath(for: url) else {
            return reply(task, url: url, status: 404, type: "text/plain", body: Data())
        }
        let id = ObjectIdentifier(task)
        let client = client
        running[id] = Task { @MainActor [weak self] in
            defer { self?.running[id] = nil }
            do {
                let response = try await client.live2dFile(path)
                guard !Task.isCancelled else { return }
                self?.reply(task, url: url, status: response.status,
                            type: response.headers.first { $0.key.lowercased() == "content-type" }?.value ?? "application/octet-stream",
                            body: response.body)
            } catch {
                guard !Task.isCancelled else { return }
                self?.fail(task)
            }
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
        running.removeValue(forKey: ObjectIdentifier(task))?.cancel()
    }

    private func reply(_ task: any WKURLSchemeTask, url: URL, status: Int, type: String, body: Data) {
        let headers = ["Content-Type": type, "Content-Length": String(body.count), "Cache-Control": "no-store"]
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else {
            return fail(task)
        }
        task.didReceive(response)
        task.didReceive(body)
        task.didFinish()
    }

    private func fail(_ task: any WKURLSchemeTask) {
        task.didFailWithError(URLError(.cannotLoadFromNetwork))
    }
}

struct Live2DStage: UIViewRepresentable {
    let client: BridgeClient
    @Binding var status: Live2DStatus

    func makeCoordinator() -> Coordinator { Coordinator(status: $status) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.setURLSchemeHandler(Live2DSchemeHandler(client: client), forURLScheme: Live2DScheme.scheme)
        configuration.userContentController.add(context.coordinator, name: "amika")
        configuration.allowsInlineMediaPlayback = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.navigationDelegate = context.coordinator
        view.load(URLRequest(url: Live2DScheme.pageURL))
        context.coordinator.start(view)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
        view.configuration.userContentController.removeScriptMessageHandler(forName: "amika")
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        private let status: Binding<Live2DStatus>
        private var timer: Timer?
        private var last: (Double, Double) = (-1, -1)

        init(status: Binding<Live2DStatus>) {
            self.status = status
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.body as? String {
            case "ready": status.wrappedValue = .ready
            case "no_model", "error": status.wrappedValue = .failed
            default: break
            }
        }

        /// Only our own scheme loads in this view; any other navigation (a link in a model file) is refused.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            action.request.url?.scheme == Live2DScheme.scheme ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            status.wrappedValue = .failed
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            status.wrappedValue = .failed
        }

        /// Her mouth, 30 times a second while she speaks; nothing is sent while it does not change.
        func start(_ view: WKWebView) {
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self, weak view] _ in
                MainActor.assumeIsolated {
                    guard let self, let view else { return }
                    let mouth = Live2DScheme.mouthParams(VoiceMouth.shared.shape(at: Date()))
                    let rounded = ((mouth.open * 100).rounded() / 100, (mouth.form * 100).rounded() / 100)
                    guard rounded != self.last else { return }
                    self.last = rounded
                    view.evaluateJavaScript("window.amikaMouth && amikaMouth(\(rounded.0), \(rounded.1))")
                }
            }
        }

        func stop() {
            timer?.invalidate()
            timer = nil
        }
    }
}

/// Settings: the switch, off by default.
struct Live2DToggle: View {
    @AppStorage(Live2DSwitch.key) private var live2d = false

    var body: some View {
        Toggle("OpenAmika Live2D model", isOn: $live2d)
            .accessibilityIdentifier("live2dToggle")
    }
}
