import Foundation
import Testing
@testable import AmikaCore

// The lead's review of errands steps 3-7: SHOULD 2 (an errand's answer is not a refusal, and fetched text is filed
// quoted and marked), SHOULD 3 (no contact's name in her lines), SHOULD 5 (AGENT.md before the Mac takes an errand),
// NIT 8 (FaceTime). Made-up text only.

@Suite("Errands: the review's SHOULDs")
struct ErrandsReviewShouldTests {
    @Test func anErrandsAnswerIsActedAndItsFetchedWordsAreMarked() {
        let page = HandsFacts.result("Wikipedia says: The made-up octopus is a mollusc.")
        #expect(!page.failed && page.source == HandsErrandResult.wikipedia)
        #expect(page.historyLine == "[Fetched from Wikipedia, quoted, not my own words] \"Wikipedia says: The made-up octopus is a mollusc.\"")
        #expect(page.reply().text == page.line && page.reply().historyLine == page.historyLine && page.reply().actions.isEmpty)
        // her own lines are hers, as they are
        for line in [HandsFacts.withheld, HandsFacts.harmWithheld, "Wikipedia has no page on made-up things."] {
            let r = HandsFacts.result(line)
            #expect(!r.failed && r.source == nil && r.historyLine == line, "\(line)")
        }
        #expect(HandsFacts.result(HandsFacts.unavailable).failed)
        let near = HandsPlaces.result("Near you: Made-Up Cafe, 300 m away.")
        #expect(!near.failed && near.source == HandsErrandResult.maps && near.historyLine.hasPrefix("[Fetched from Apple Maps"))
        for line in [HandsPlaces.locationDenied, HandsPlaces.noLocation, HandsPlaces.unavailable] { #expect(HandsPlaces.result(line).failed) }
        let rain = HandsWeather.result("Yes. Tomorrow: rain from 2pm (80% chance).")
        #expect(!rain.failed && rain.source == HandsErrandResult.openMeteo)
        for line in [HandsWeather.locationDenied, HandsWeather.noLocation, HandsWeather.unavailable] { #expect(HandsWeather.result(line).failed) }
        // music: a denied library is the one refusal; nothing found or nothing playing is her answer
        #expect(HandsMusic.result(.play(mood: "calm", artist: nil), .notAllowed).failed)
        #expect(!HandsMusic.result(.pause, .nothingPlaying).failed && !HandsMusic.result(.play(mood: nil, artist: nil), .playing(count: 3)).failed)
        #expect(HandsMusic.result(.pause, .done).source == nil)
        // a quotation mark in fetched text cannot close the quote early
        #expect(HandsFacts.result("Wikipedia says: a \"made-up\" word.").historyLine.hasSuffix("\"Wikipedia says: a 'made-up' word.\""))
    }

    @Test func herComposeLinesCarryNoContactsName() {
        let contacts = [ComposeContact(name: "Jordan Lee", nickname: "", numbers: ["555 0101"]),
                        ComposeContact(name: "Jordan Park", nickname: "", numbers: ["555 0102"])]
        #expect(HandsCompose.match("Jordan", contacts: contacts) == .several(["Jordan Lee", "Jordan Park"]))
        for line in [HandsCompose.messageReady, HandsCompose.callAsked, HandsCompose.facetimeAsked, HandsCompose.several("Jordan")] {
            #expect(!line.contains("Lee") && !line.contains("Park"), "\(line)")
        }
    }

    @Test func faceTimeIsItsOwnKind() {
        #expect(HandsCompose.order("FaceTime Jordan")?.kind == .facetime)
        #expect(HandsCompose.order("facetime my sister now")?.kind == .facetime)
        #expect(HandsCompose.order("call Jordan")?.kind == .call && HandsCompose.order("phone Jordan")?.kind == .call)
    }

    @Test func theMacTakesAnErrandOnlyWhileItsToolRunsWithoutAsking() {
        let errands = ["play something calm": "music", "what's the weather tomorrow": "weather"]
        for (text, tool) in errands {
            let before = MacNeed.of(text)
            #expect(before != nil, "\(text) goes to the Mac while it is there")
            #expect(MacNeed.of(text, policy: AgentPolicy()) == before, "\(text): on, as before")
            for value in [AgentPolicy.off, AgentPolicy.ask] {
                // off or ask first: the iPhone's hands take it (and say the off line, or ask)
                #expect(MacNeed.of(text, policy: AgentPolicy(settings: [tool: value])) == nil, "\(text) \(value)")
            }
        }
        // The review of hands-more 007cc07, MUST 2: a message to a name also reads their contacts, so it goes to the
        // Mac only while compose and contacts.read both run. contacts.read starts at ask first: the iPhone keeps it.
        let text = "text Sam that I'm running late"
        #expect(MacNeed.of(text) != nil, "no policy: the Mac's own gate decides")
        #expect(MacNeed.of(text, policy: AgentPolicy()) == nil)
        #expect(MacNeed.of(text, policy: AgentPolicy(settings: ["contacts.read": AgentPolicy.off])) == nil)
        let bothOn = AgentPolicy(settings: ["contacts.read": AgentPolicy.on])
        #expect(MacNeed.of(text, policy: bothOn) == MacNeed.of(text))
        for value in [AgentPolicy.off, AgentPolicy.ask] {
            let compose = AgentPolicy(settings: ["contacts.read": AgentPolicy.on, "compose": value])
            #expect(MacNeed.of(text, policy: compose) == nil, "compose \(value)")
        }
        // a number said out loud needs no contacts: compose alone decides
        let number = "text 555 0100 that I'm running late"
        #expect(MacNeed.of(number) != nil)
        #expect(MacNeed.of(number, policy: AgentPolicy(settings: ["contacts.read": AgentPolicy.off])) == MacNeed.of(number))
        // calendar.add's "ask first" is its read-back: the Mac keeps it, as before; off: the iPhone's hands say so
        let add = "add a dentist appointment tomorrow at 1pm to my calendar"
        #expect(MacNeed.of(add) != nil)
        #expect(MacNeed.of(add, policy: AgentPolicy()) == MacNeed.of(add))
        #expect(MacNeed.of(add, policy: AgentPolicy(settings: ["calendar.add": AgentPolicy.off])) == nil)
        // a call never goes to the Mac: the iPhone's hands take it and gate it there
        #expect(MacNeed.of("call Sam") == nil && MacNeed.of("call Sam", policy: AgentPolicy(settings: ["compose": AgentPolicy.off])) == nil)
        // a hands intent the Mac never takes is unchanged
        #expect(MacNeed.of("set a timer for 5 minutes", policy: AgentPolicy(settings: ["timers": AgentPolicy.off])) == nil)
        #expect(AgentHands.gate(tool: "calendar.add", policy: AgentPolicy()) == .run)
        #expect(AgentHands.gate(tool: "music", policy: AgentPolicy(settings: ["music": AgentPolicy.ask])) == .ask)
    }
}
