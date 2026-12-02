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

    init(unpaired: Bool, bridgeDown: Bool) {
        paired = !unpaired
        self.bridgeDown = bridgeDown
    }

    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        if bridgeDown { throw URLError(.cannotConnectToHost) }
        return lock.withLock { answer(request) }
    }

    private func json(_ text: String, status: Int = 200) -> HTTPResponse {
        HTTPResponse(status: status, headers: ["Content-Type": "application/json"], body: Data(text.utf8))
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
        case ("POST", "/talk") where String(decoding: request.body ?? Data(), as: UTF8.self).contains("care card test"):
            // A made-up flagged turn, so the UI tests can see the crisis card and the medical note.
            return json(#"{"text":"I'm here with you.","audio_base64":null,"avatar_state":"idle","care":{"kind":"crisis","categories":["distress"],"sources":["user"],"version":1,"notes":["medical"]}}"#)
        case ("POST", "/talk"):
            return json(#"{"text":"I'm right here on your desk.","audio_base64":null,"avatar_state":"happy"}"#)
        case ("POST", "/audio"):
            return json(#"{"text":"I heard you.","audio_base64":null,"transcript":"Hello Amika"}"#)
        case ("DELETE", "/data"):
            wiped = true
            return json(#"{"deleted":true,"counts":{},"openamika_memory":"skipped_mock","error":""}"#)
        default:
            return json(#"{"detail":"Not Found"}"#, status: 404)
        }
    }
}
