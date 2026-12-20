import Foundation
import Testing
@testable import AmikaCore

// What is new on the Mac becomes a glance only once, with names and counts only (docs/briefs/desk-life.md step 3).
// Fixed clocks (R-024).

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func answer(_ status: String = "done", count: Int, ids: [String], names: [String] = [], unnamed: Int = 0,
                    minutes: Int? = nil, previews: [String?] = [], expires: String? = nil) -> DeskCheckSource {
    let items = ids.enumerated().map { i, id in
        DeskCheckItem(id: id, preview: i < previews.count ? previews[i] : nil, expires: expires)
    }
    return DeskCheckSource(status: status, count: count, names: names, unnamed: unnamed, minutes: minutes, items: items)
}

private func response(_ sources: [DeskSource: DeskCheckSource], care: Bool = false) -> DeskCheckResponse {
    DeskCheckResponse(care: care, sources: Dictionary(uniqueKeysWithValues: sources.map { ($0.key.rawValue, $0.value) }))
}

@Suite("Desk inbox: what is new becomes one glance")
struct DeskInboxTests {
    @Test func oldUnreadIsNotBroughtWhenSheStarts() {
        var inbox = DeskInbox()
        let first = inbox.glances(from: response([.mail: answer(count: 30, ids: (0..<30).map { "m\($0)" })]), at: t0)
        #expect(first.isEmpty)
        let next = inbox.glances(from: response([.mail: answer(count: 31, ids: (0..<31).map { "m\($0)" },
                                                               names: ["Robin Test"])]), at: t0 + 300)
        #expect(next.count == 1)
        #expect(next.first?.source == .mail && next.first?.count == 31 && next.first?.names == ["Robin Test"])
    }

    @Test func theSameThingIsNeverBroughtTwice() {
        var inbox = DeskInbox()
        _ = inbox.glances(from: response([.messages: answer(count: 0, ids: [])]), at: t0)
        let one = inbox.glances(from: response([.messages: answer(count: 1, ids: ["a"], names: ["Robin Test"])]), at: t0 + 120)
        let again = inbox.glances(from: response([.messages: answer(count: 1, ids: ["a"], names: ["Robin Test"])]), at: t0 + 240)
        #expect(one.count == 1 && again.isEmpty)
    }

    @Test func aDueEventIsNewTheFirstTimeAndGoesStaleWhenItStarts() {
        var inbox = DeskInbox()
        let start = "2027-01-15T08:10:00Z"
        let got = inbox.glances(from: response([.calendar: answer(count: 1, ids: ["e1"], minutes: 10, expires: start)]), at: t0)
        #expect(got.count == 1 && got.first?.minutesUntil == 10)
        #expect(got.first?.expires == ISO8601.parse(start))
        #expect(inbox.glances(from: response([.calendar: answer(count: 1, ids: ["e1"], minutes: 9)]), at: t0 + 60).isEmpty)
    }

    @Test func careBringsNothingAndMarksNothingSeen() {
        var inbox = DeskInbox()
        _ = inbox.glances(from: response([.mail: answer(count: 0, ids: [])]), at: t0)
        #expect(inbox.glances(from: response([:], care: true), at: t0 + 300).isEmpty)
        let after = inbox.glances(from: response([.mail: answer(count: 1, ids: ["m1"])]), at: t0 + 600)
        #expect(after.count == 1)
    }

    @Test func aSourceNotAllowedStartsOverWhenItIsBack() {
        var inbox = DeskInbox()
        _ = inbox.glances(from: response([.mail: answer(count: 0, ids: [])]), at: t0)
        #expect(inbox.glances(from: response([.mail: DeskCheckSource(status: "ask")]), at: t0 + 300).isEmpty)
        #expect(inbox.status[.mail]?.status == "ask")
        // back on: what is there now is the baseline, not a pile of news
        #expect(inbox.glances(from: response([.mail: answer(count: 5, ids: ["1", "2", "3", "4", "5"])]), at: t0 + 600).isEmpty)
    }

    @Test func deleteAllForgetsWhatWasSeen() {
        var inbox = DeskInbox()
        _ = inbox.glances(from: response([.mail: answer(count: 1, ids: ["m1"])]), at: t0)
        inbox.forget()
        #expect(inbox == DeskInbox())
    }

    @Test func pollingKeepsEachSourcesPace() {
        let last: [DeskSource: Date] = [.mail: t0, .calendar: t0, .updates: t0]
        #expect(DeskPolling.due([.mail, .calendar, .updates, .messages], last: last, now: t0 + 61) == [.calendar, .messages])
        #expect(DeskPolling.due([.mail], last: last, now: t0 + 300) == [.mail])
        #expect(DeskPolling.due([.mail], last: last, now: t0 - 10) == [.mail])  // the clock went back: ask again
    }
}

@Suite("Desk bubble text: who and how many, no content")
struct DeskBubbleTextTests {
    private func glance(_ source: DeskSource, count: Int = 1, names: [String] = [], unnamed: Int = 0,
                        minutes: Int? = nil, preview: String? = nil) -> DeskGlance {
        DeskGlance(id: source.rawValue, source: source, at: t0, count: count, names: names, minutesUntil: minutes,
                   unnamed: unnamed, preview: preview)
    }

    @Test func lines() {
        #expect(DeskBubbleText.line(glance(.mail)) == "A new mail")
        #expect(DeskBubbleText.line(glance(.mail, names: ["Robin"])) == "A new mail from Robin")
        #expect(DeskBubbleText.line(glance(.mail, count: 3, names: ["Robin"], unnamed: 2)) == "3 new mails from Robin and 2 others")
        #expect(DeskBubbleText.line(glance(.messages, count: 2, names: ["Robin"], unnamed: 1))
                == "2 new messages from Robin and someone else")
        #expect(DeskBubbleText.line(glance(.messages, count: 4, names: ["A", "B", "C"])) == "4 new messages from A, B and 1 other")
        #expect(DeskBubbleText.line(glance(.calendar, minutes: 10)) == "Your next event starts in 10 minutes")
        #expect(DeskBubbleText.line(glance(.calendar, names: ["Dentist"], minutes: 1)) == "Dentist, in a minute")
        #expect(DeskBubbleText.line(glance(.reminders, count: 2)) == "2 reminders are due")
        #expect(DeskBubbleText.line(glance(.updates)) == "A Mac update is ready")
    }

    @Test func thePreviewShowsOnlyWhenTheBridgeSentOne() {
        let plain = DeskBubble(glances: [glance(.mail, names: ["Robin"])], shownAt: t0)
        #expect(DeskBubbleText.text(plain) == "A new mail from Robin")
        let shown = DeskBubble(glances: [glance(.mail, names: ["Robin"], preview: "Made-up plans")], shownAt: t0)
        #expect(DeskBubbleText.text(shown) == "A new mail from Robin\n\u{201C}Made-up plans\u{201D}")
    }
}
