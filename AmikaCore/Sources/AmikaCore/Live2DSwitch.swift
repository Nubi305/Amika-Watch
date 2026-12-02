import Foundation

// The Live2D switch (D-28): off by default; when on, the iPhone Home shows OpenAmika's own Live2D model, loaded from
// the user's PC through the Bridge (`/live2d/*`, amika-watch-bridge/bridge/live2d.py) and drawn by OpenAmika's own
// Cubism Web runtime in a web view. Nothing Live2D is bundled. The web view reaches the Bridge only through the
// `amika-live2d:` scheme, whose handler adds the API key in Swift, so the key never enters the web page; this file
// decides which URLs that handler may serve (only `/live2d/...`), so web content cannot reach any other Bridge route.

public struct Live2DModelInfo: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var model3Path: String
    public var mouthOpenParam: String
    public var mouthFormParam: String

    enum CodingKeys: String, CodingKey {
        case id, name
        case model3Path = "model3_path"
        case mouthOpenParam = "mouth_open_param"
        case mouthFormParam = "mouth_form_param"
    }
}

public struct Live2DModelsResponse: Codable, Sendable, Equatable {
    public var openamika: String
    public var models: [Live2DModelInfo]
}

public enum Live2DScheme {
    public static let scheme = "amika-live2d"
    public static let host = "bridge"
    public static let pageURL = URL(string: "\(scheme)://\(host)/live2d/page.html")!
    static let runtimeFiles: Set<String> = ["live2dcubismcore.min.js", "cubism4.min.js", "pixi-legacy.min.js"]

    /// The Bridge path (with percent-encoding kept) for a URL the web view asked for, or nil when it must be refused:
    /// another scheme or host, anything outside /live2d/models, /live2d/runtime/<whitelisted>, /live2d/files/..., a
    /// ".." segment, or a query (the Bridge routes take none). A model file's query is dropped instead: OpenAmika
    /// serves every model3.json file reference as "<file>?v=<hash>" (cache busting), and the model asks for it so.
    public static func bridgePath(for url: URL) -> String? {
        guard url.scheme == scheme, url.host == host, url.user == nil, url.port == nil else { return nil }
        if url.query != nil, !url.path(percentEncoded: true).hasPrefix("/live2d/files/") { return nil }
        let path = url.path(percentEncoded: true)
        let decoded = path.removingPercentEncoding ?? ""
        let segments = decoded.split(separator: "/", omittingEmptySubsequences: false)
        if segments.contains(where: { $0 == ".." || $0 == "." }) || decoded.contains("\\") { return nil }
        if path == "/live2d/models" { return path }
        if path.hasPrefix("/live2d/runtime/") {
            return runtimeFiles.contains(String(path.dropFirst("/live2d/runtime/".count))) ? path : nil
        }
        if path.hasPrefix("/live2d/files/"), path.count > "/live2d/files/".count, !path.hasSuffix("/") { return path }
        return nil
    }

    /// The mouth for the Live2D model from our lip-sync: ParamMouthOpenY 0...1 and ParamMouthForm -1 (narrow, "u/o")
    /// ... 1 (wide, "i/e").
    public static func mouthParams(_ shape: MouthShape?) -> (open: Double, form: Double) {
        guard let shape else { return (0, 0) }
        let form: Double = switch shape.mouth {
        case .i, .e, .smile: 0.8
        case .u, .o: -0.6
        case .frown: -0.8
        default: 0
        }
        return (shape.open, form)
    }

    /// The page (ours, no third-party code inline): loads OpenAmika's runtime scripts and the first model the Bridge
    /// lists, then exposes `amikaMouth(open, form)` for Swift. Reports "ready", "no_model" or "error" through
    /// `window.webkit.messageHandlers.amika`.
    public static let pageHTML = """
    <!doctype html>
    <html><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
    <style>html,body{margin:0;height:100%;background:transparent;overflow:hidden}canvas{width:100%;height:100%}</style>
    <script src="/live2d/runtime/live2dcubismcore.min.js"></script>
    <script src="/live2d/runtime/pixi-legacy.min.js"></script>
    <script src="/live2d/runtime/cubism4.min.js"></script>
    </head><body>
    <script>
    (function () {
      var post = function (m) { try { window.webkit.messageHandlers.amika.postMessage(m); } catch (e) {} };
      var model = null, openParam = "ParamMouthOpenY", formParam = "ParamMouthForm", mouth = [0, 0];
      window.amikaMouth = function (open, form) { mouth = [open, form]; };
      async function start() {
        try {
          var list = await (await fetch("/live2d/models")).json();
          if (!list.models || !list.models.length) { post("no_model"); return; }
          var info = list.models[0];
          openParam = info.mouth_open_param; formParam = info.mouth_form_param;
          var app = new PIXI.Application({ resizeTo: window, backgroundAlpha: 0, antialias: true,
                                           resolution: window.devicePixelRatio || 1, autoDensity: true });
          document.body.appendChild(app.view);
          model = await PIXI.live2d.Live2DModel.from(info.model3_path, { autoInteract: false });
          var fit = function () {
            var s = Math.min(window.innerWidth / model.width, window.innerHeight / model.height) * model.scale.x;
            model.scale.set(s); model.x = (window.innerWidth - model.width) / 2; model.y = 0;
          };
          app.stage.addChild(model); fit(); window.addEventListener("resize", fit);
          // After the motions, before the model updates: a value set earlier is overwritten by the Idle motion.
          model.internalModel.on("beforeModelUpdate", function () {
            var core = model.internalModel.coreModel;
            if (!core) return;
            core.setParameterValueById(openParam, mouth[0]);
            core.setParameterValueById(formParam, mouth[1]);
          });
          post("ready");
        } catch (e) { post("error"); }
      }
      start();
    })();
    </script>
    </body></html>
    """
}
