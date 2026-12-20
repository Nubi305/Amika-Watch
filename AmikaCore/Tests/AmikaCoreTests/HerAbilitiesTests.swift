import Foundation
import Testing
@testable import AmikaCore

// Real tasks step 3: "Turn on everything" sets exactly the intended switches (the phone's tools on; calendar.add's
// read-back and shortcuts.run's warning kept; the Mac's tools untouched) and leaves the care holds alone. A fixed,
// made-up clock (R-024); every name is made up (D-009).

private let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)

@Suite("What she can do: Turn on everything (real tasks step 3)")
struct HerAbilitiesTests {
    @Test func everyPhoneToolHasOneSentence() {
        #expect(HerAbilities.shown.map(\.id) == AgentPolicy.tools.map(\.id).filter { AgentPolicy.enforcedPhone.contains($0) })
        for tool in HerAbilities.shown {
            let line = HerAbilities.sentence(tool.id)
            #expect(line != tool.label && line.hasSuffix(".") && line.filter { $0 == "." }.count == 1, "\(tool.id): \(line)")
            #expect(!line.contains("Bridge"), "\(tool.id)")
        }
    }

    @Test func fromTheDefaultsItSetsExactlyTheIntendedSwitches() {
        let before = AgentPolicy()
        let got = HerAbilities.everythingOn(before)
        // the defaults' ask-first phone tools that may go on without a question of their own
        #expect(got.changed == ["health.read", "contacts.read"])
        for tool in HerAbilities.shown {
            let value = got.policy.settings[tool.id]
            switch tool.id {
            case "calendar.add": #expect(value == AgentPolicy.ask)
            case "shortcuts.run": #expect(value == before.settings["shortcuts.run"])
            // review-48 (the lead's ruling): place reminders need location, asked for on their own
            case "places.remind": #expect(value == before.settings["places.remind"])
            // batch55 (the lead's ruling): her Apple Home is asked for on its own
            case "home.read", "home.control": #expect(value == before.settings[tool.id], "\(tool.id)")
            default: #expect(value == AgentPolicy.on, "\(tool.id)")
            }
        }
        for tool in AgentPolicy.tools where !AgentPolicy.enforcedPhone.contains(tool.id) {
            #expect(got.policy.settings[tool.id] == before.settings[tool.id], "the Mac's \(tool.id) is the Mac's list")
        }
        #expect(HerAbilities.allOn(got.policy) && !HerAbilities.allOn(before))
    }

    @Test func fromEverythingOffItTurnsTheRestOnAndCalendarAddToItsReadBack() {
        var off = AgentPolicy()
        for tool in AgentPolicy.tools { off.set(tool.id, AgentPolicy.off) }
        let got = HerAbilities.everythingOn(off)
        #expect(got.policy.settings["calendar.add"] == AgentPolicy.ask)
        #expect(got.policy.settings["shortcuts.run"] == AgentPolicy.off, "set to on only through its warning")
        #expect(got.policy.settings["compose"] == AgentPolicy.on && got.policy.settings["share.receive"] == AgentPolicy.on)
        #expect(got.policy.settings["places.remind"] == AgentPolicy.off, "location is asked for on its own (review-48)")
        #expect(got.policy.settings["home.read"] == AgentPolicy.off && got.policy.settings["home.control"] == AgentPolicy.off,
                "her Apple Home is asked for on its own (batch55)")
        #expect(Set(got.changed) == Set(HerAbilities.shown.map(\.id)).subtracting(["shortcuts.run", "places.remind", "home.read", "home.control"]))
        #expect(HerAbilities.keptLine("home.control") != nil && HerAbilities.keptLine("home.read") != nil)
        #expect(HerAbilities.keptLine("places.remind") != nil)
        #expect(got.policy.settings["messages.send"] == AgentPolicy.off && got.policy.settings["home"] == AgentPolicy.off)
        // and the gate reads it: calendar.add still reads back first (its ask is the read-back, so it runs)
        #expect(AgentHands.gate(tool: "calendar.add", policy: got.policy) == .run)
        #expect(got.policy.text.contains("calendar.add: ask first"))
    }

    @Test func itLeavesTheCareHoldsAlone() throws {
        let everything = HerAbilities.everythingOn(AgentPolicy(settings: ["shortcuts.run": AgentPolicy.on])).policy
        for text in ["run my Morning shortcut", "coffee near me", "what does Wikipedia say about octopuses?"] {
            let intent = try #require(Hands.intent(text), "\(text)")
            let reply = try #require(Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(),
                                                 screen: PhraseBackstopScreen(), id: "c1"), "\(text)")
            #expect(AgentHands.gate(reply, intent: intent, policy: everything).held == nil, "\(text): on, nothing waits")
            let held = try #require(AgentHands.episodeHeld(reply, careEpisode: true), "\(text)")
            #expect(held.careHeld && held.actions.isEmpty, "\(text): the care episode still holds it")
            #expect(HandsVet.episodeHeld(intent: intent, careEpisode: true), "\(text)")
        }
    }

    @Test func theWalkAsksEachPermissionOnceInOrderAndKeepsEachResult() {
        var walk = PermissionWalk()
        #expect(walk.next == .notifications && walk.summary == nil)
        let answers: [PhonePermission: AbilityAnswer] = [.notifications: .allowed, .calendars: .allowed, .contacts: .refused,
                                                            .location: .allowed, .music: .allowed, .health: .askedNotTold,
                                                            .siri: .nothingToAsk]
        var order: [PhonePermission] = []
        while let next = walk.next {
            order.append(next)
            walk.record(answers[next]!, for: next)
        }
        #expect(order == [.notifications, .calendars, .contacts, .location, .music, .health, .siri])
        #expect(walk.refused == [.contacts] && walk.answers[.contacts]!.opensSettings && !walk.answers[.health]!.opensSettings)
        #expect(walk.summary == "Everything else is on. Still to allow in Settings: Contacts.")
        for p in PhonePermission.allCases {
            #expect(p.why.hasSuffix(".") && !p.why.isEmpty, "\(p)")
            #expect(p.tools.allSatisfy { AgentPolicy.enforcedPhone.contains($0) }, "\(p)")
        }
        var all = PermissionWalk()
        for p in PhonePermission.allCases { all.record(.allowed, for: p) }
        #expect(all.summary == "Everything is on. She can do all she knows how to.")
    }

    @Test func theSetupCardOffersTheWalkAsAnOptionalRow() {
        let inputs = SetupInputs(mind: .ready, watch: WatchLink(supported: false, activated: false, paired: false,
                                                                appInstalled: false, reachable: false))
        let row = SetupStatus(inputs, now: clock.now).row(.abilities)
        #expect(row?.state == .optional && row?.action == .turnOnEverything)
        var walked = inputs
        walked.abilitiesWalked = true
        let done = SetupStatus(walked, now: clock.now)
        #expect(done.row(.abilities)?.state == .done && done.row(.abilities)?.action == nil)
        #expect(!SetupStatus.required.contains(.abilities), "optional: the card never waits for it")
    }
}

/// Real tasks step 4: an errand said to "Ask Amika to do something" is one turn of their words through the door,
/// and the hands read it as theirs (made-up errands, D-009). Siri's own run is not measured here.
@Suite("Ask Amika to do something: an errand reaches her hands (real tasks step 4)")
struct AskErrandTests {
    @Test(arguments: [("set a timer for 7 minutes", HandsIntent.timer), ("remind me to water the plants at 6pm", .reminder),
                      ("add oat milk to my shopping list", .listAdd), ("what's the weather tomorrow", .weather)])
    func theErrandIsATurnTheHandsTake(_ words: String, _ intent: HandsIntent) {
        #expect(IntentDoor.plan(.ask, words: words) == .turn(words))
        #expect(Hands.intent(words) == intent, "\(words)")
    }
}
