import Foundation
import Testing
@testable import AmikaCore

// The one link type (docs/briefs/ways-in.md item 4): every link a widget, the complication, the Live Activity, a
// notification or an intent makes parses to the right place; an unknown link opens Home and nothing else.

@Suite("Ways in: links")
struct AmikaLinkTests {
    @Test func everySurfacesLinkParsesToItsPlace() {
        let made: [(AmikaLink, AmikaLink, PhoneTab)] = [
            (AmikaLinks.phoneWidget, .home, .amika),
            (AmikaLinks.liveActivity(jobsRunning: 0), .home, .amika),
            (AmikaLinks.liveActivity(jobsRunning: 2), .amikaTab("sparks"), .amika),
            (AmikaLinks.watchComplication, .talk, .amika),
            (AmikaLinks.watchNextEvent, .home, .amika),
            (AmikaLinks.reminder("abc-123"), .reminder(id: "abc-123"), .amika),
            (AmikaLinks.eveningSummary, .digest, .digest),
            (.crisis, .crisis, .chat),
            (.chat(reply: "line-7"), .chat(reply: "line-7"), .chat),
            (.talk, .talk, .amika),
        ]
        for (link, place, tab) in made {
            let read = AmikaLink(string: link.string)
            #expect(read == place, "\(link.string)")
            #expect(read?.tab == tab)
            #expect(AmikaLink(url: link.url) == place)
            #expect(DeepLink.tab(for: link.string) == tab)  // the tab the app selects is the link's
        }
    }

    @Test func bookedRemindersAndTheEveningSummaryCarryTheirLink() throws {
        let push = ReminderPush(id: "rem-42", fireAt: 2_000_000_000, text: "stretch", timestamp: 1_999_999_000)
        let note = try #require(ReminderPlan.notification(for: push, now: Date(timeIntervalSince1970: 1_999_999_000)))
        let link = AmikaLinks.booked(identifier: note.identifier)
        #expect(link == .reminder(id: "rem-42"))
        // A tap on it goes through the notification router to that place, on the Amika tab.
        let route = NotificationRouter.route(category: "", action: SystemNotificationAction.tap,
                                             userInfo: [NotificationRouter.deepLinkKey: link.string])
        #expect(route == .open(deepLink: "amika://reminder/rem-42"))
        #expect(DeepLink.tab(for: "amika://reminder/rem-42") == .amika)
        #expect(AmikaLinks.booked(identifier: EveningSummaryPlan.identifier) == .digest)
        #expect(AmikaLinks.booked(identifier: "something-else") == .home)
    }

    @Test func notificationLinksTheAppAlreadyPostsKeepTheirPlace() {
        for (text, tab) in [("amika://chat", PhoneTab.chat), ("amika://digest", .digest), ("amika://approvals", .amika),
                            ("amika://sparks", .amika), ("amika://ideas", .amika), ("amika://moment/bedtime", .amika),
                            ("amika://journal", .amika), ("amika://look", .camera), ("amika://pair?v=1&t=x", .settings)] {
            #expect(AmikaLink(string: text)?.tab == tab, "\(text)")
        }
        #expect(AmikaLink(string: "amika://moment/bedtime")?.string == "amika://moment/bedtime")
        #expect(AmikaLink(string: "amika://pair?v=1&t=secret")?.string == "amika://pair")  // the token never travels on
    }

    @Test func unknownLinksOpenHomeAndNothingElse() {
        for text in ["amika://nowhere", "amika://", "amika://delete-all", "amika://send/now", "amika://reminder",
                     "amika://reminder/../../x", "AMIKA://TALKING"] {
            let link = AmikaLink(string: text)
            #expect(link == .home, "\(text)")
            #expect(link?.action(firstRunDone: true) == LinkAction(tab: .amika, showsCrisisCard: false))
        }
        #expect(AmikaLink(string: "https://example.com/talk") == nil)
        #expect(AmikaLink(string: "tel:988") == nil)
    }

    static let all: [AmikaLink] = [.home, .talk, .chat(reply: nil), .reminder(id: "r"), .crisis, .digest, .camera, .settings,
                                   .pair, .amikaTab("sparks")]

    @Test func aLinkNeverStartsTheMicrophone() {
        // D-447 (reviewer round 38-4): amika://talk opens the Amika tab, where the Talk button is, and nothing else.
        // LinkAction has no field that could start listening; Talk from outside comes only from Amika's own intent or
        // control, through TalkRequestMailbox.
        #expect(AmikaLink.talk.action(firstRunDone: true) == LinkAction(tab: .amika, showsCrisisCard: false))
        #expect(AmikaLink(string: "amika://TALK")?.action(firstRunDone: true) == LinkAction(tab: .amika, showsCrisisCard: false))
        for link in Self.all {
            #expect(link.action(firstRunDone: true).tab == link.tab)
        }
    }

    @Test func beforeFirstRunIsDoneALinkChangesNothingButTheCrisisCardStillShows() {
        for link in Self.all where link != .crisis {
            #expect(link.action(firstRunDone: false) == LinkAction(tab: nil, showsCrisisCard: false), "\(link.string)")
        }
        #expect(AmikaLink.crisis.action(firstRunDone: false) == LinkAction(tab: nil, showsCrisisCard: true))
        #expect(AmikaLink.crisis.action(firstRunDone: true) == LinkAction(tab: .chat, showsCrisisCard: true))
    }

    @Test func idsAreCleaned() {
        #expect(AmikaLink(string: "amika://chat/%20bad id") == .chat(reply: nil))
        #expect(AmikaLink.chat(reply: "a/b").string == "amika://chat")
        #expect(AmikaLink.reminder(id: "").string == "amika://home")
        #expect(AmikaLink(string: "amika://chat/\(String(repeating: "x", count: 200))") == .chat(reply: nil))
    }
}
