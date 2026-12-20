// A pretend Bridge for UI tests (launch argument -AmikaUITest): the windows show every state without a network,
// a Keychain, a microphone or a real person's mail. Names and mail here are made up.
import Foundation
import AmikaCore

final class MacStubTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var paired: Bool
    private let bridgeDown: Bool
    private var approved = false
    private var replied = false
    private var wiped = false
    /// POST /talk/stop calls so far (barge-in): the turn after a cut says it heard the Stop.
    private var stops = 0

    private let careOnTalk: Bool
    private let art: Bool
    private let deskGlance: Bool

    /// `careOnTalk`: what is said out loud comes back flagged. `art`: the Bridge serves a made-up art pack.
    /// `deskGlance`: the desk checks find a made-up event in 10 minutes (a glance bubble for the UI tests).
    init(unpaired: Bool, bridgeDown: Bool, careOnTalk: Bool = false, art: Bool = false, deskGlance: Bool = false) {
        paired = !unpaired
        self.bridgeDown = bridgeDown
        self.careOnTalk = careOnTalk
        self.art = art
        self.deskGlance = deskGlance
    }

    /// Made-up art: three flat-colour PNGs (a 64 x 64 base, an eyes patch, a mouth patch) and their manifest.
    static let artFiles: [(name: String, data: Data)] = [
        ("manifest.json", Data(#"{"schema": "amika-alive/1", "target": "phone", "canvas": {"width": 64, "height": 64}, "base": "base.png", "layers": {"eyes": {"default": "open", "states": {"open": {"file": null}, "closed": {"file": "eyes_closed.png", "x": 22, "y": 20, "width": 20, "height": 8}}}, "mouth": {"default": "closed", "states": {"closed": {"file": null}, "a": {"file": "mouth_a.png", "x": 27, "y": 40, "width": 10, "height": 6}}}}}"#.utf8)),
        ("base.png", Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAAZUlEQVR42u3QQREAAAQAMLFlEkwNcjh7rMAiq+ezECBAgAABAgQIECBAgAABAgQIECBAgAABAgQIECBAgAABAgQIECBAgAABAgQIECBAgAABAgQIECBAgAABAgQIECBAgAABAu5b6YZy0fKg/bEAAAAASUVORK5CYII=") ?? Data()),
        ("eyes_closed.png", Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAABQAAAAICAYAAAD5nd/tAAAAFklEQVR42mPQsMn7T03MMGrgqIGkYwARWSKwhoHivAAAAABJRU5ErkJggg==") ?? Data()),
        ("mouth_a.png", Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAoAAAAGCAYAAAD68A/GAAAAE0lEQVR42mM4EZD3nxjMMJwUAgCQeJctcg6R1wAAAABJRU5ErkJggg==") ?? Data()),
    ]

    static var artIndex: Data {
        let files = artFiles.map { ArtPackIndex.File(name: $0.name, sha256: AmikaSHA256.hex($0.data), bytes: $0.data.count) }
        let index = ArtPackIndex(version: AmikaSHA256.hex(Data("ui-test-art".utf8)),
                                 targets: [MacArtPack.target: ArtPackIndex.Target(method: "layers", files: files)])
        return (try? JSONEncoder().encode(index)) ?? Data()
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        if bridgeDown { throw URLError(.cannotConnectToHost) }
        // Barge-in: a typed "slow thinking test" keeps her thinking (as an Intel Mac does for 8-13 s) until the app
        // cuts her off, which cancels this request.
        if request.url.path == "/talk/stream", String(decoding: request.body ?? Data(), as: UTF8.self).contains("slow thinking test") {
            try await Task.sleep(for: .seconds(120))
        }
        return lock.withLock { answer(request) }
    }

    private func json(_ text: String, status: Int = 200) -> HTTPResponse {
        HTTPResponse(status: status, headers: ["Content-Type": "application/json"], body: Data(text.utf8))
    }

    private func events(_ text: String) -> HTTPResponse {
        HTTPResponse(status: 200, headers: ["Content-Type": "text/event-stream"], body: Data(text.utf8))
    }

    private func answer(_ request: HTTPRequest) -> HTTPResponse {
        let path = request.url.path
        switch (request.method, path) {
        case ("GET", "/pair/local"):
            return json(#"{"link":"amika://pair?v=1&n=Test%20Bridge&u=http%3A%2F%2F127.0.0.1%3A8000&t=AAAAAAAAAAAAAAAAAAAAAA","expires_at":"2026-12-02T10:05:00+00:00"}"#)
        case ("POST", "/pair/verify"):
            paired = true
            return json(#"{"api_key":"ui-test-key","bridge_name":"Test Bridge","urls":[]}"#)
        case ("GET", "/health"):
            return json(#"{"status":"ok","openamika":"up","gmail":"connected","outlook":"not_connected","server_time":"2026-12-02T10:00:00+00:00","version":"test"}"#)
        case ("GET", "/settings"):
            return json(#"{"quiet_hours_enabled":false,"quiet_start":"23:00","quiet_end":"07:00","updated_at":null,"ignored":[]}"#)
        case ("GET", "/approvals"):
            let list = approved || wiped ? "" : #"{"id":"ap-1","source":"openamika_call","title":"Send the weekly report to the team","detail":"Amika wants to use the mail tool.","risk":"low","created_at":"2026-12-02T09:58:00+00:00"}"#
            return json(#"{"approvals":[\#(list)],"openamika":"up"}"#)
        case ("POST", _) where path.hasPrefix("/approvals/"):
            approved = true
            return json(#"{"ok":true,"result":"done","error":""}"#)
        case ("GET", "/hourly-digest"):
            if wiped { return json(#"{"digest_id":"d0","timestamp":"2026-12-02T10:00:00+00:00","needs_reply_count":0,"waiting_count":0,"items":[],"summary":"All caught up."}"#) }
            let first = replied ? "" : #"{"id":"m-1","sender_name":"Sam Rivera","sender_email":"sam@example.com","subject":"Lunch on Friday?","snippet":"Are you free around noon? I can book the place by the park.","urgency":"NEEDS_REPLY","urgency_reason":"asks a question","suggested_reply":"Friday at noon works. See you there!","received_at":"2026-12-02T09:30:00+00:00","source":"gmail"},"#
            return json(#"{"digest_id":"d1","timestamp":"2026-12-02T10:00:00+00:00","needs_reply_count":\#(replied ? 0 : 1),"waiting_count":1,"items":[\#(first){"id":"m-2","sender_name":"Robin Lee","sender_email":"robin@example.com","subject":"Invoice 42","snippet":"Thanks, I will send the corrected invoice tomorrow.","urgency":"WAITING","urgency_reason":"they owe the next step","received_at":"2026-12-01T16:00:00+00:00","source":"gmail"}],"summary":"You have 1 that needs you."}"#)
        case ("POST", "/reply"):
            replied = true
            return json(#"{"success":true,"error":""}"#)
        case ("GET", "/chat/history"):
            if wiped { return json(#"{"turns":[]}"#) }
            return json(#"{"turns":[{"id":1,"session_id":"s","role":"user","text":"Good morning, Amika.","at":"2026-12-02T08:00:00+00:00"},{"id":2,"session_id":"s","role":"amika","text":"Good morning! You have one message that needs you.","at":"2026-12-02T08:00:02+00:00"}]}"#)
        // The Mac app streams its turns (intel-waits). This transport is not a streaming one, so BridgeClient reads the
        // whole event stream from one body.
        case ("POST", "/talk/stream") where String(decoding: request.body ?? Data(), as: UTF8.self).contains("care card test"):
            return events(#"event: done\#ndata: {"text":"I'm here with you.","avatar_state":"idle","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1,"notes":["medical"]}}\#n\#n"#)
        case ("POST", "/talk/stream"):
            return events(#"event: text\#ndata: {"delta":"I'm right here on your desk."}\#n\#nevent: done\#ndata: {"text":"I'm right here on your desk.","avatar_state":"happy"}\#n\#n"#)
        case ("POST", "/talk/stop"):
            stops += 1
            return json(#"{"stopped":true,"state":"in_flight"}"#)
        case ("POST", "/audio/stream") where stops > 0:
            return events(#"event: transcript\#ndata: {"text":"Hello Amika"}\#n\#nevent: done\#ndata: {"text":"You cut me off. I'm listening.","transcript":"Hello Amika"}\#n\#n"#)
        case ("POST", "/audio/stream") where careOnTalk:
            return events(#"event: transcript\#ndata: {"text":"Hello Amika"}\#n\#nevent: done\#ndata: {"text":"I'm here with you.","transcript":"Hello Amika","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1,"notes":[]}}\#n\#n"#)
        case ("POST", "/audio/stream"):
            return events(#"event: transcript\#ndata: {"text":"Hello Amika"}\#n\#nevent: done\#ndata: {"text":"I heard you.","transcript":"Hello Amika"}\#n\#n"#)
        case ("POST", "/talk") where String(decoding: request.body ?? Data(), as: UTF8.self).contains("care card test"):
            // A made-up flagged turn, so the UI tests can see the crisis card and the medical note.
            return json(#"{"text":"I'm here with you.","audio_base64":null,"avatar_state":"idle","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1,"notes":["medical"]}}"#)
        case ("POST", "/talk"):
            return json(#"{"text":"I'm right here on your desk.","audio_base64":null,"avatar_state":"happy"}"#)
        case ("POST", "/audio") where careOnTalk:
            return json(#"{"text":"I'm here with you.","audio_base64":null,"transcript":"Hello Amika","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1,"notes":[]}}"#)
        case ("GET", "/art/manifest") where art && !wiped:
            return HTTPResponse(status: 200, headers: ["Content-Type": "application/json"], body: Self.artIndex)
        case ("GET", _) where art && path.hasPrefix("/art/file/\(MacArtPack.target)/"):
            guard let file = Self.artFiles.first(where: { $0.name == request.url.lastPathComponent }) else { break }
            return HTTPResponse(status: 200, headers: ["Content-Type": "application/octet-stream"], body: file.data)
        case ("POST", "/audio"):
            return json(#"{"text":"I heard you.","audio_base64":null,"transcript":"Hello Amika"}"#)
        case ("POST", "/hands/desk") where deskGlance && !wiped:
            return json(#"{"care":false,"sources":{"calendar":{"status":"done","count":1,"names":[],"minutes":10,"items":[{"id":"ui-test-event"}]}}}"#)
        case ("POST", "/hands/desk"):
            return json(#"{"care":false,"sources":{}}"#)
        case ("DELETE", "/data"):
            wiped = true
            return json(#"{"deleted":true,"counts":{},"openamika_memory":"skipped_mock","error":""}"#)
        default:
            break
        }
        return json(#"{"detail":"Not Found"}"#, status: 404)
    }
}
