import Foundation
import Testing
@testable import AmikaCore

// D-28: the Live2D switch. The web view reaches the Bridge only through `amika-live2d://bridge/live2d/...`; the
// handler adds the key in Swift. These tests pin which URLs it may serve.

@Suite("Live2D switch")
struct Live2DSwitchTests {
    func path(_ s: String) -> String? { Live2DScheme.bridgePath(for: URL(string: s)!) }

    @Test func servesOnlyTheLive2DRoutes() {
        #expect(path("amika-live2d://bridge/live2d/models") == "/live2d/models")
        #expect(path("amika-live2d://bridge/live2d/runtime/live2dcubismcore.min.js") == "/live2d/runtime/live2dcubismcore.min.js")
        #expect(path("amika-live2d://bridge/live2d/files/Amika/Amika.model3.json") == "/live2d/files/Amika/Amika.model3.json")
        #expect(path("amika-live2d://bridge/live2d/files/Mika%20Hime/tex/a%201.png") == "/live2d/files/Mika%20Hime/tex/a%201.png")
    }

    /// OpenAmika (eaf2a64, speech/avatar_cache.py) serves every model3.json file reference as "<file>?v=<hash>":
    /// the model's files keep working, the query is dropped (the Bridge route takes none).
    @Test func modelFilesDropTheirCacheQuery() {
        #expect(path("amika-live2d://bridge/live2d/files/Amika/runtime/Amika.moc3?v=3f2a9c") == "/live2d/files/Amika/runtime/Amika.moc3")
        #expect(path("amika-live2d://bridge/live2d/files/Amika/textures/texture_00.png?v=77aa") == "/live2d/files/Amika/textures/texture_00.png")
        #expect(path("amika-live2d://bridge/live2d/files/Amika/motions/idle.motion3.json?v=1") == "/live2d/files/Amika/motions/idle.motion3.json")
        // Still refused with a query: the other routes, and traversal hidden behind one.
        #expect(path("amika-live2d://bridge/live2d/runtime/cubism4.min.js?v=1") == nil)
        #expect(path("amika-live2d://bridge/live2d/files/../talk?v=1") == nil)
        #expect(path("amika-live2d://bridge/live2d/files/Amika/?v=1") == nil)
    }

    @Test func refusesEverythingElse() {
        for bad in [
            "amika-live2d://bridge/talk",                                  // another Bridge route
            "amika-live2d://bridge/diagnostics",
            "amika-live2d://bridge/live2d/runtime/evil.js",                // not whitelisted
            "amika-live2d://bridge/live2d/files/",                         // nothing
            "amika-live2d://bridge/live2d/files/Amika/",
            "amika-live2d://bridge/live2d/files/../../talk",               // traversal
            "amika-live2d://bridge/live2d/files/Amika/%2E%2E/%2E%2E/talk", // encoded traversal
            "amika-live2d://bridge/live2d/files/Amika/a%5Cb.png",          // backslash
            "amika-live2d://bridge/live2d/models?x=1",                     // query
            "amika-live2d://other/live2d/models",                          // another host
            "amika-live2d://u@bridge/live2d/models",
            "amika-live2d://bridge:9/live2d/models",
            "https://bridge/live2d/models",                                // another scheme
        ] {
            #expect(path(bad) == nil, "\(bad)")
        }
    }

    @Test func mouthFollowsTheLipSync() {
        #expect(Live2DScheme.mouthParams(nil) == (0, 0))
        let i = Live2DScheme.mouthParams(MouthShape(mouth: .i, open: 0.5))
        let o = Live2DScheme.mouthParams(MouthShape(mouth: .o, open: 0.7))
        #expect(i.open == 0.5 && i.form > 0)
        #expect(o.open == 0.7 && o.form < 0)
    }

    @Test func pageLoadsOnlyBridgeRelativeScripts() {
        let html = Live2DScheme.pageHTML
        #expect(!html.contains("http://") && !html.contains("https://"))
        for name in Live2DScheme.runtimeFiles { #expect(html.contains("/live2d/runtime/\(name)")) }
        #expect(!html.contains("X-API-Key"))
        // The mouth is written after the motions and before the model updates, or an Idle motion overwrites it
        // (OpenAmika's own ui/live2d-engine.js does the same).
        #expect(html.contains("on(\"beforeModelUpdate\""))
        #expect(!html.contains("app.ticker.add"))
    }

    @Test func clientDecodesModelsAndFetchesFilesWithTheKey() async throws {
        let body = Data(#"{"openamika":"up","models":[{"id":"Amika","name":"Amika","model3_path":"/live2d/files/Amika/Amika.model3.json","mouth_open_param":"ParamMouthOpenY","mouth_form_param":"ParamMouthForm"}]}"#.utf8)
        let transport = FakeTransport([HTTPResponse(status: 200, body: body), HTTPResponse(status: 404)])
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "KEY", transport: transport)
        let models = try await client.live2dModels()
        #expect(models.openamika == "up" && models.models.first?.model3Path == "/live2d/files/Amika/Amika.model3.json")
        let file = try await client.live2dFile("/live2d/files/Mika%20Hime/a.png")
        #expect(file.status == 404)
        #expect(transport.sent[1].url.absoluteString == "http://192.168.1.10:8000/live2d/files/Mika%20Hime/a.png")
        #expect(transport.sent.allSatisfy { $0.headers["X-API-Key"] == "KEY" && $0.method == "GET" })
        await #expect(throws: BridgeError.self) { try await client.live2dFile("/talk") }
    }
}
