// mail-truth (docs/briefs/mail-truth.md): made-up mail is never shown as real, and the Bridge's per-source status
// reaches the Watch, so an expired Gmail token reads "Gmail disconnected", not "All caught up". The fixtures are
// written by the Bridge (amika-watch-bridge/tests/test_contract.py).
import Foundation
import Testing
@testable import AmikaCore

@Suite struct MailTruthTests {
    private var utc: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func digest(_ name: String) throws -> DigestResponse {
        try JSONDecoder().decode(DigestResponse.self, from: try fixture(name))
    }

    @Test func mockMailReadsSampleNeverConnected() throws {
        let mock = try JSONDecoder().decode(MailSourcesResponse.self, from: try fixture("sources_mock.json"))
        let rows = MailAccountRow.rows(mock)
        #expect(rows.count == 2 && rows.allSatisfy { $0.detail.hasPrefix("Sample") })
        #expect(rows.allSatisfy { !$0.detail.contains("Connected") && !$0.canDisconnect })
        // A status of "mock" whatever the mode says (an older Bridge) is Sample too.
        let row = MailAccountRow.row(.gmail, status: mock.sources[0], mode: "live")
        #expect(row.detail == MailAccountRow.sample)
    }

    @Test func noMailConnectedSaysHowToConnect() throws {
        let none = try JSONDecoder().decode(MailSourcesResponse.self, from: try fixture("sources_none.json"))
        #expect(none.mode == "none")
        #expect(MailAccountRow.rows(none).map(\.detail) == ["Not connected - run python -m bridge.connect gmail on the Mac",
                                                            "Not connected - run python -m bridge.connect outlook on the Mac"])
    }

    @Test func digestPushRoundTripsSourceStatus() throws {
        let gone = try digest("digest_live_disconnected.json")
        #expect(gone.sourceStatus == ["gmail": "disconnected", "outlook": "connected"])
        let push = DigestPush(id: "p1", digest: gone, timestamp: 100)
        #expect(push.sourceStatus == gone.sourceStatus)
        let message = WCMessage.digestPush(push)
        let d = message.dictionary()
        #expect(d["source_status"] as? [String: String] == gone.sourceStatus)
        guard case .digestPush(let back)? = WCMessage(dictionary: d) else { Issue.record("no digest push"); return }
        #expect(back.sourceStatus == gone.sourceStatus && back.summary == push.summary && back.badges == push.badges)
        #expect(message.fitsInSendMessage())
    }

    @Test func expiredGmailShowsGmailDisconnectedOnTheWatch() throws {
        let push = DigestPush(id: "p1", digest: try digest("digest_live_disconnected.json"), timestamp: 100)
        #expect(push.badges == ["Gmail disconnected - Reconnect"])
        #expect(push.badges.contains { $0.hasPrefix("Gmail disconnected") })
        let outlook = DigestPush(id: "p2", digestId: "d", timestamp: 1, needsReplyCount: 0, waitingCount: 0, items: [], summary: "",
                                 moreCount: 0, sourceStatus: ["gmail": "connected", "outlook": "disconnected"])
        #expect(outlook.badges == ["Outlook disconnected - Reconnect"])
        // An empty digest with an account that could not be read is not "All caught up".
        let empty = DigestPush(id: "p3", digestId: "d", timestamp: 1, needsReplyCount: 0, waitingCount: 0, items: [], summary: "",
                               moreCount: 0, sourceStatus: ["gmail": "disconnected", "outlook": "not_connected"])
        #expect(empty.emptyNote == "Gmail disconnected - Reconnect")
        #expect(DigestPush(id: "p4", digest: try digest("digest_no_mail.json"), timestamp: 1).emptyNote == MailBadge.noMail)
        let read = DigestPush(id: "p5", digestId: "d", timestamp: 1, needsReplyCount: 0, waitingCount: 0, items: [], summary: "",
                              moreCount: 0, sourceStatus: ["gmail": "connected", "outlook": "not_connected"])
        #expect(read.emptyNote == nil)
    }

    @Test func noMailMakesTheHourlyTextTimeOnly() throws {
        let noMail = try digest("digest_no_mail.json")
        #expect(noMail.items.isEmpty && noMail.noMailConnected && noMail.summary.contains("Connect Gmail or Outlook"))
        let now = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 14, minute: 37)))
        func body(_ info: HourlyDigestInfo, _ settings: AmikaSettings = AmikaSettings()) -> HourlySlot? {
            HourlyNotificationPlan.plan(after: now, hours: 1, calendar: utc, clock: .twelve, settings: settings, mute: nil, digest: info).first
        }
        for info in [HourlyDigestInfo(digest: noMail, receivedAt: now),
                     HourlyDigestInfo(push: DigestPush(id: "p", digest: noMail, timestamp: 1), receivedAt: now)] {
            #expect(!info.mailConnected)
            #expect(body(info)?.notification?.body == "It's 3pm.")
        }
        // Only the digest on and no mail: nothing to tell, so that hour is silent rather than an empty notification.
        var digestOnly = AmikaSettings()
        digestOnly.hourlyTimeVoice = false
        let silent = body(HourlyDigestInfo(digest: noMail, receivedAt: now), digestOnly)
        #expect(silent?.notification == nil && silent?.silentReason == "no mail connected")
    }

    @Test func anOlderPeerWithoutSourceStatusKeepsTheDigestLine() throws {
        var d = WCMessage.digestPush(DigestPush(id: "p", digestId: "d", timestamp: 1, needsReplyCount: 1, waitingCount: 0, items: [],
                                                summary: "You have 1 that needs you.", moreCount: 0)).dictionary()
        #expect(d["source_status"] == nil)
        d.removeValue(forKey: "source_status")
        guard case .digestPush(let push)? = WCMessage(dictionary: d) else { Issue.record("no digest push"); return }
        #expect(push.sourceStatus.isEmpty && !push.noMailConnected && push.badges.isEmpty)
        let now = Date(timeIntervalSince1970: 1_764_600_000)
        let info = HourlyDigestInfo(push: push, receivedAt: now)
        #expect(info.mailConnected)
        let note = HourlyNotificationPlan.plan(after: now, hours: 1, calendar: utc, clock: .twelve, settings: AmikaSettings(),
                                               mute: nil, digest: info).first?.notification
        #expect(note?.body.hasSuffix("You have 1 that needs you.") == true)
    }
}
