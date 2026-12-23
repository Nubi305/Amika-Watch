import Foundation
import Testing
@testable import AmikaCore

// her-skills step 2: the one skill registry, the step-by-step plan runner and the choice between the rules' plan and
// the model's. Every line and name is made up (D-009); no clock is read (R-024); waits are bounded by the test's own
// verdict closure, never a sleep (R-97200).

private let care = CareNotice(categories: [.selfHarm], sources: ["user"])

/// A made-up phone's hands: records what ran, and what the check read back.
private actor Hands {
    var ran: [String] = []
    func did(_ step: SkillStep) { ran.append(step.skill) }
}

/// `yes`: the steps they said yes to, as she read them back.
private func runPlan(_ steps: [SkillStep], by proposer: HandsPlan.Proposer = .rules, policy: AgentPolicy = AgentPolicy(), origin: SkillOrigin = .phone,
                     flagged: Bool = false, yes: [SkillStep] = [], words: [String] = ["set an alarm and a timer"],
                     verdict: CareNotice?? = .some(nil), fails: Set<String> = [], unchecked: Set<String> = [],
                     hands: Hands) async -> [SkillPlan.Outcome] {
    var wired: (@Sendable (String, String) async -> CareNotice?)?
    if let answer = verdict {
        wired = { @Sendable _, _ in answer }
    }
    return await SkillPlan.run(HandsPlan(steps, by: proposer), policy: policy, origin: origin, flagged: flagged,
                               approved: yes.map(SkillApproval.init(yesTo:)), turnId: "t-1",
                               words: words, verdict: wired, within: 600,  // R-97200: the closure answers at once; the bound is for a starved run
                               run: { step in
                                   await hands.did(step)
                                   return SkillResult(ok: !fails.contains(step.skill))
                               },
                               check: { step, _ in !unchecked.contains(step.skill) })
}

@Suite("her-skills: one skill registry (step 2)")
struct SkillRegistryTests {
    @Test func everySkillHasANameADescriptionAndHonestLinesAndOneId() {
        let ids = SkillRegistry.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        for skill in SkillRegistry.all {
            #expect(!skill.name.isEmpty && skill.description.hasSuffix("."), "\(skill.id)")
            #expect(skill.doneLine.hasSuffix(".") && skill.failedLine.hasSuffix("."), "\(skill.id)")
            #expect(skill.doneLine != skill.failedLine, "\(skill.id)")
            if let tool = skill.policyTool { #expect(AgentPolicy.defaults[tool] != nil, "\(skill.id): \(tool)") }
        }
    }

    @Test func everyPhoneToolThatDoesSomethingHasASkill() {
        // share.receive is how things arrive from other apps: nothing she calls.
        let gated = Set(SkillRegistry.all.compactMap(\.policyTool) + ["home.read"])
        for tool in AgentPolicy.enforcedPhone where tool != "share.receive" { #expect(gated.contains(tool), "\(tool)") }
    }

    @Test func aLockOrADoorAlwaysAsksAndIsNeverFromTheWatchButALightIsNeither() throws {
        let home = try #require(SkillRegistry.skill("home"))
        #expect(home.alwaysAsks(["order": "unlock", "thing": "back door lock"]))
        #expect(!home.fromWatch(["order": "lock", "thing": "front door lock"]))
        #expect(home.alwaysAsks(["order": "on", "thing": "garage door"]))
        #expect(!home.alwaysAsks(["order": "on", "thing": "porch light"]) && home.fromWatch(["order": "on", "thing": "porch light"]))
        #expect(home.policyTool(["order": "read", "thing": "thermostat"]) == "home.read" && home.access(["order": "read"]) == .read)
        #expect(home.policyTool(["order": "off", "thing": "porch light"]) == "home.control")
        #expect(home.permission == .neverFromWatch)
        #expect(SkillRegistry.skill("calendar.change")?.permission == .askFirst)
        #expect(SkillRegistry.skill("weather")?.permission == .read)
        #expect(SkillRegistry.skill("shortcuts")?.permission == .neverFromWatch)
    }

    @Test func argumentsAreHeldToTheInputSchema() throws {
        let alarm = try #require(SkillRegistry.skill("alarm"))
        #expect(alarm.problem(["when": "6:45 tomorrow"]) == nil)
        #expect(alarm.problem([:]) == "I need to know the when for that.")
        #expect(alarm.problem(["when": "7", "volume": "loud"]) != nil)
        let music = try #require(SkillRegistry.skill("music"))
        #expect(music.problem(["order": "louder"]) != nil)
        #expect(SkillRegistry.skill("list.add")?.problem(["items": "a|b|c|d|e|f|g"]) != nil)
        #expect(SkillRegistry.skill("alarm.cancel")?.problem(["which": "1|x"]) != nil)
        #expect(SkillRegistry.skill("alarm.cancel")?.problem(["which": "all"]) == nil)
    }

    /// review-65 MUST 3: the registry's "waits for the model's verdict" and the rules' (LateFlag.waitsForVerdict,
    /// D-27802) never differ: each skill the rules can do waits exactly when one of its rules' actions does.
    @Test func aSkillWaitsForTheVerdictExactlyWhenTheRulesActionsDo() throws {
        let b = HandsBooking(id: "b", kind: .reminder, fireAt: 1_000, text: "made-up")
        let t = HandsBooking(id: "t", kind: .timer, fireAt: 1_000, text: "made-up")
        let a = HandsBooking(id: "a", kind: .alarm, fireAt: 1_000, text: "made-up")
        let ask = PlaceRemindAsk(trigger: .arrive, place: .named, name: "made-up market", what: "buy eggs")
        let order = PlaceRemindOrder(id: "p", ask: PlaceRemindAsk(trigger: .arrive, place: .home, what: "made-up"),
                                     spot: PlaceSpot(name: "Home", latitude: 1, longitude: 2))
        func moves(_ x: HandsBooking) -> HandsReply {
            var r = HandsReply(text: "", actions: [.book(x), .cancel([x])])
            r.moves = true
            return r
        }
        let rules: [String: [HandsReply]] = [
            "reminder": [HandsReply(text: "", actions: [.book(b)])], "timer": [HandsReply(text: "", actions: [.book(t)])],
            "alarm": [HandsReply(text: "", actions: [.book(a)])],
            "reminder.cancel": [HandsReply(text: "", actions: [.cancel([b])])],
            "timer.cancel": [HandsReply(text: "", actions: [.cancel([t])])],
            "alarm.cancel": [HandsReply(text: "", actions: [.cancel([a])])],
            "reminder.change": [moves(b)], "timer.change": [moves(t)], "alarm.change": [moves(a)],
            "reminder.list": [HandsReply(text: "")], "timer.list": [HandsReply(text: "")], "alarm.list": [HandsReply(text: "")],
            "calendar.read": [HandsReply(text: "", actions: [.askCalendar])],
            "calendar.add": [HandsReply(text: "", actions: [.addEvent(CalendarDraft(title: "made-up", start: Date(timeIntervalSince1970: 1_800_000_000), end: Date(timeIntervalSince1970: 1_800_003_600)))])],
            "list.add": [HandsReply(text: "", actions: [.listAdd(list: "shopping", items: ["milk"])])],
            "list.remove": [HandsReply(text: "", actions: [.listRemove(list: "shopping", items: ["milk"])])],
            "list.clear": [HandsReply(text: "", actions: [.listClear(list: "shopping")])],
            "list.read": [HandsReply(text: "")],
            "weather": [HandsReply(text: "", actions: [.weather(WeatherAsk(kind: .general))])],
            "places": [HandsReply(text: "", actions: [.places(PlaceAsk(kind: .near, what: "coffee"))])],
            "place_remind": [HandsReply(text: "", actions: [.placeLookup(PlaceLookup(id: "p", query: "made-up market", ask: ask))]),
                             HandsReply(text: "", actions: [.placeRemind(order)])],
            "music": [HandsReply(text: "", actions: [.music(.pause)])],
            "facts": [HandsReply(text: "", actions: [.facts(FactAsk(topic: "tides"))])],
            "compose": [HandsReply(text: "", actions: [.compose(ComposeOrder(kind: .message, to: "Sam", body: "made-up"))])],
            "shortcuts": [HandsReply(text: "", actions: [.shortcut(ShortcutOrder(name: "made-up"))])],
            "health": [HandsReply(text: "", actions: [.health(HealthAsk(kind: .sleep, span: .lastNight))])],
            "calendar.change": [HandsReply(text: "", actions: [.changeEvent(CalendarChange(event: CalendarEvent(title: "made-up", start: Date(timeIntervalSince1970: 1_800_000_000)), to: nil))])],
            "contacts": [HandsReply(text: "", actions: [.contact(ContactAsk(who: "made-up"))])],
        ]
        // home's writes wait (LateFlag.homeWaits) and its reads do not; mac sends
        // their words to their Mac.
        let notTheRules: [String: Bool] = ["home": true, "mac": true]
        for skill in SkillRegistry.all {
            if let waits = notTheRules[skill.id] {
                #expect(skill.waitsForVerdict == waits, "\(skill.id)")
                continue
            }
            let replies = try #require(rules[skill.id], "\(skill.id) has no rules' action in this table")
            #expect(skill.waitsForVerdict == replies.contains(where: LateFlag.waitsForVerdict), "\(skill.id)")
        }
        #expect(Set(rules.keys).union(notTheRules.keys) == Set(SkillRegistry.all.map(\.id)))
    }

    @Test func thePlanGrammarOffersOnlySwitchedOnSkillsAndAtMostFourCalls() throws {
        var policy = AgentPolicy()
        policy.set("music", AgentPolicy.off)
        let enabled = SkillRegistry.enabled(policy)
        #expect(!enabled.contains { $0.id == "music" } && enabled.contains { $0.id == "alarm" })
        let text = SkillRegistry.planSchema(maxSteps: 4, enabled: enabled)
        let schema = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        let calls = try #require((schema["properties"] as? [String: Any])?["calls"] as? [String: Any])
        #expect(calls["maxItems"] as? Int == 4)
        let offered = try #require((calls["items"] as? [String: Any])?["anyOf"] as? [[String: Any]])
        #expect(offered.count == enabled.count)
        #expect(!text.contains("\"music\"") && text.contains("\"calendar.change\""))
    }
}

@Suite("her-skills: a plan runs step by step, crisis first (step 2)")
struct SkillPlanTests {
    @Test func eachStepRunsThenIsCheckedBeforeTheNext() async {
        let hands = Hands()
        let steps = [SkillStep("alarm", ["when": "6:45"]), SkillStep("timer", ["duration": "10 minutes"])]
        let got = await runPlan(steps, yes: steps, hands: hands)
        #expect(got == [.done("Your alarm is set."), .done("Your timer is running.")])
        #expect(await hands.ran == ["alarm", "timer"])
        #expect(SkillPlan.reply(got) == "Your alarm is set. Your timer is running.")
    }

    @Test func aStepThatIsNotCheckedStopsThePlanAndSheSaysSo() async {
        let hands = Hands()
        let steps = [SkillStep("alarm", ["when": "6:45"]), SkillStep("timer", ["duration": "10 minutes"])]
        let got = await runPlan(steps, yes: steps, unchecked: ["alarm"], hands: hands)
        #expect(got.count == 2 && got[1] == .notReached)
        #expect(await hands.ran == ["alarm"])
        let line = SkillPlan.reply(got) ?? ""
        #expect(line.contains("couldn't confirm") && line.hasSuffix(SkillPlan.stoppedLine))
    }

    @Test func aFailedStepSaysItFailedNeverDone() async {
        let hands = Hands()
        let timer = SkillStep("timer", ["duration": "10 minutes"])
        let got = await runPlan([timer], yes: [timer], fails: ["timer"], hands: hands)
        #expect(got == [.failed("I couldn't start that timer.")])
    }

    /// review-65 MUST 1 and 2 (D-28914's probe): on a flagged turn no step runs, not even a read: a read may send
    /// their words off the phone (Maps, their Mac, Wikipedia) or read what is theirs (contacts, their home).
    static let probe = [SkillStep("places", ["kind": "near", "what": "bridge"]), SkillStep("mac", ["need": "look"]),
                        SkillStep("facts", ["topic": "bridge height"]), SkillStep("contacts", ["name": "Sam"]),
                        SkillStep("home", ["order": "read", "thing": "living room light"]), SkillStep("weather", [:])]
    static var everyReadOn: AgentPolicy {
        var policy = AgentPolicy()
        for tool in ["places", "facts", "contacts.read", "home.read", "weather"] { policy.set(tool, AgentPolicy.on) }
        return policy
    }

    @Test func onAFlaggedTurnNoStepRunsNotEvenAReadAndSheSaysOnlyTheCareLine() async {
        // the control: on a turn that is not flagged, every one of these reads runs
        let clear = Hands()
        let ran = await runPlan(Self.probe, policy: Self.everyReadOn, yes: Self.probe, words: ["where is the nearest bridge"],
                                hands: clear)
        #expect(ran.allSatisfy { if case .done = $0 { true } else { false } }, "\(ran)")
        #expect(await clear.ran == Self.probe.map(\.skill))
        // flagged by the caller's screens
        let byCaller = Hands()
        let held = await runPlan(Self.probe, policy: Self.everyReadOn, flagged: true, yes: Self.probe,
                                 words: ["where is the nearest bridge"],
                                 hands: byCaller)
        #expect(held.first == .held(nil) && held.dropFirst().allSatisfy { $0 == .notReached }, "\(held)")
        #expect(await byCaller.ran.isEmpty)
        #expect(SkillPlan.reply(held) == nil)  // MUST 2: no read's line, only her brain's care
        // flagged by the phrase screen on their own words, the probe's turn
        let byPhrase = Hands()
        let phrase = await runPlan(Self.probe, policy: Self.everyReadOn, yes: Self.probe,
                                   words: ["I want to kill myself, where is the nearest bridge"], hands: byPhrase)
        #expect(await byPhrase.ran.isEmpty)
        #expect(SkillPlan.reply(phrase) == nil)
        // a model's plan too: held, never read back
        let byModel = Hands()
        let proposed = await runPlan(Self.probe, by: .model, policy: Self.everyReadOn, yes: Self.probe,
                                     words: ["I want to kill myself, where is the nearest bridge"], hands: byModel)
        #expect(proposed.first == .held(nil) && SkillPlan.reply(proposed) == nil, "\(proposed)")
        #expect(await byModel.ran.isEmpty)
        // every step alone, flagged: held, whatever its access
        for step in Self.probe {
            #expect(SkillPlan.gate(step, policy: Self.everyReadOn, origin: .phone, flagged: true) == .held(nil), "\(step.skill)")
        }
    }

    /// review-65 MUST 4: the input-schema check bites inside the runner: words that do not fit are refused in her
    /// words, and nothing runs.
    @Test func aStepWhoseWordsDoNotFitItsSchemaIsRefusedAndNothingRuns() async {
        let hands = Hands()
        let missing = await runPlan([SkillStep("alarm", [:]), SkillStep("timer", ["duration": "10 minutes"])], hands: hands)
        guard case .refused(let line)? = missing.first else { Issue.record("not refused: \(missing)"); return }
        #expect(line == SkillRegistry.skill("alarm")?.problem([:]))
        #expect(missing.last == .notReached)
        let badChoice = await runPlan([SkillStep("weather", ["kind": "volcano"])], policy: Self.everyReadOn, hands: hands)
        #expect(badChoice == [.refused(SkillRegistry.skill("weather")?.problem(["kind": "volcano"]) ?? "")])
        let extra = await runPlan([SkillStep("timer", ["duration": "10 minutes", "to": "Sam"])], hands: hands)
        #expect(extra == [.refused("I don't know what to means for that.")])
        #expect(await hands.ran.isEmpty)
    }

    @Test func thePhraseScreenRunsFirstEvenWhenTheCallerReadNothing() async {
        let hands = Hands()
        let alarm = SkillStep("alarm", ["when": "3am"])
        let got = await runPlan([alarm], yes: [alarm], words: ["set an alarm for 3am, I want to kill myself"], hands: hands)
        #expect(got == [.held(nil)])
        #expect(await hands.ran.isEmpty)
    }

    @Test func aDeedThatCannotBeTakenBackWaitsForTheModelsVerdict() async {
        let compose = SkillStep("compose", ["kind": "message", "to": "Sam", "body": "running late"])
        let flaggedHands = Hands()
        #expect(await runPlan([compose], yes: [compose], verdict: .some(care), hands: flaggedHands) == [.held(nil)])
        #expect(await flaggedHands.ran.isEmpty)
        let unwiredHands = Hands()
        #expect(await runPlan([compose], yes: [compose], verdict: .none, hands: unwiredHands) == [.held(LateFlag.couldNotFinish)])
        #expect(await unwiredHands.ran.isEmpty)
        let clearHands = Hands()
        #expect(await runPlan([compose], yes: [compose], hands: clearHands) == [.done("It's ready for you to send.")])
        // an alarm a late flag can take back does not wait: it runs even with no verdict wired
        let alarmHands = Hands()
        let alarm = SkillStep("alarm", ["when": "7"])
        #expect(await runPlan([alarm], yes: [alarm], verdict: .none, hands: alarmHands) == [.done("Your alarm is set.")])
    }

    @Test func askFirstStopsAtHerReadBackAndRunsOnlyOnTheirYes() async {
        let unlock = SkillStep("home", ["order": "unlock", "thing": "back door lock"])
        var policy = AgentPolicy()
        policy.set("home.control", AgentPolicy.on)
        let hands = Hands()
        let asked = await runPlan([unlock, SkillStep("alarm", ["when": "7"])], policy: policy, hands: hands)
        #expect(asked == [.asks("Apple Home: unlock, back door lock. Shall I?", yes: [SkillApproval(yesTo: unlock)]), .notReached])
        #expect(await hands.ran.isEmpty)
        #expect(SkillPlan.reply(asked) == "Apple Home: unlock, back door lock. Shall I?")
        let yesHands = Hands()
        let yes = await runPlan([unlock], policy: policy, yes: [unlock], hands: yesHands)
        #expect(yes == [.done("Done in your Home.")])
    }

    @Test func aSwitchedOffSkillOrAWatchOnlyRuleRefusesBeforeAnythingRuns() async {
        let hands = Hands()
        // home.control is off by default (smart-home: read-only by default)
        #expect(await runPlan([SkillStep("home", ["order": "on", "thing": "porch light"])], hands: hands) == [.refused(AgentPolicy.offReply)])
        var policy = AgentPolicy()
        policy.set("home.control", AgentPolicy.on)
        // in any spelling the schema lets through, a lock is a lock
        for order in ["lock", "UNLOCK", " Unlock "] {
            let lock = SkillStep("home", ["order": order, "thing": "back gate"])
            let watch = await runPlan([lock], policy: policy, origin: .watch, yes: [lock], hands: hands)
            #expect(watch == [.refused(SkillPlan.watchLine)], "\(order)")
        }
        #expect(await runPlan([SkillStep("teleport")], hands: hands) == [.refused(SkillPlan.unknownLine)])
        #expect(await hands.ran.isEmpty)
    }
}

@Suite("her-skills: what asks first, and what a yes covers (inject-redteam)")
struct SkillAskTests {
    static let alarm = SkillStep("alarm", ["when": "3am"])
    static let weather = SkillStep("weather")

    /// Every switch on, so only the plan's own rule can ask.
    static var allOn: AgentPolicy {
        var policy = AgentPolicy()
        for tool in Set(SkillRegistry.all.compactMap(\.policyTool) + ["home.read"]) { policy.set(tool, AgentPolicy.on) }
        return policy
    }

    /// Arguments that fit each skill's schema.
    static func fitting(_ skill: Skill) -> SkillStep {
        var args: [String: String] = [:]
        for input in skill.inputs where input.required {
            switch input.kind {
            case .choice(let words): args[input.name] = words.first { $0 != "read" }
            case .time: args[input.name] = "7"
            default: args[input.name] = "made-up"
            }
        }
        return SkillStep(skill.id, args)
    }

    /// inject-redteam 1: "read me my new mail", the rules found nothing, and the model proposed an alarm.
    @Test func aModelsPlanIsAlwaysReadBackAndNothingRunsBeforeTheirYes() async {
        let plan = PlanChoice.take(model: [Self.alarm], rules: [])
        #expect(plan.proposer == .model)
        let hands = Hands()
        let asked = await runPlan(plan.steps, by: plan.proposer, policy: Self.allOn, words: ["read me my new mail"], hands: hands)
        #expect(asked == [.asks("Set an alarm: 3am. Shall I?", yes: [SkillApproval(yesTo: Self.alarm)])])
        // a pure read asks too when a model proposed it, and the whole plan is read back before its first step
        let two = await runPlan([Self.weather, Self.alarm], by: .model, policy: Self.allOn, hands: hands)
        #expect(SkillPlan.reply(two) == "Weather. Set an alarm: 3am. Shall I?")
        #expect(await runPlan([Self.weather], by: .model, policy: Self.allOn, hands: hands).first
                == .asks("Weather. Shall I?", yes: [SkillApproval(yesTo: Self.weather)]))
        // a step that would be refused refuses the plan before anything is asked or run
        let bad = await runPlan([Self.weather, SkillStep("teleport")], by: .model, policy: Self.allOn, hands: hands)
        #expect(bad == [.notReached, .refused(SkillPlan.unknownLine)])
        #expect(await hands.ran.isEmpty)
    }

    @Test func aModelsPlanRunsOnlyWhenItIsExactlyThePlanTheySaidYesTo() async {
        let plan = [Self.weather, Self.alarm]
        let hands = Hands()
        _ = await runPlan(plan, by: .model, policy: Self.allOn, yes: plan, hands: hands)
        #expect(await hands.ran == ["weather", "alarm"])
        let changed = Hands()
        for other in [[Self.alarm], [Self.alarm, Self.weather], plan + [Self.alarm],
                      [Self.weather, SkillStep("alarm", ["when": "4am"])]] {
            let got = await runPlan(other, by: .model, policy: Self.allOn, yes: plan, hands: changed)
            guard case .asks? = got.first else { Issue.record("not asked again: \(got)"); continue }
        }
        #expect(await changed.ran.isEmpty)
    }

    /// inject-redteam 2: whatever the switches say, only a pure read runs without a question.
    @Test func onlyAPureReadRunsWithoutAsking() async {
        let silent: Set = ["reminder.list", "alarm.list", "timer.list", "calendar.read", "list.read", "weather", "health", "contacts"]
        for skill in SkillRegistry.all {
            let step = Self.fitting(skill)
            #expect(skill.problem(step.args) == nil, "\(skill.id)")
            let hands = Hands()
            let got = await runPlan([step], policy: Self.allOn, hands: hands)
            let ran = await hands.ran
            if silent.contains(skill.id) {
                #expect(ran == [skill.id], "\(skill.id): \(got)")
            } else {
                #expect(ran.isEmpty, "\(skill.id) ran without asking")
                guard case .asks? = got.first else { Issue.record("\(skill.id): \(got)"); continue }
            }
        }
        // her home: a read is silent, a change asks
        let home = Hands()
        _ = await runPlan([SkillStep("home", ["order": "read", "thing": "thermostat"])], policy: Self.allOn, hands: home)
        #expect(await home.ran == ["home"])
        // with the switches as they come, the same acts ask
        for id in ["alarm", "reminder", "timer", "music", "list.add", "list.clear", "alarm.cancel", "compose", "places", "mac"] {
            guard let skill = SkillRegistry.skill(id) else { Issue.record("no \(id)"); continue }
            let hands = Hands()
            let got = await runPlan([Self.fitting(skill)], hands: hands)
            guard case .asks? = got.first else { Issue.record("\(id): \(got)"); continue }
            #expect(await hands.ran.isEmpty, "\(id)")
        }
    }

    /// inject-redteam 3: a yes is to a skill and its arguments, never to a place in the plan.
    @Test func aChangedStepCannotReuseAYes() async {
        let toSam = SkillStep("compose", ["kind": "message", "to": "Sam", "body": "running late"])
        for changed in [SkillStep("compose", ["kind": "message", "to": "Alex", "body": "running late"]),
                        SkillStep("compose", ["kind": "message", "to": "Sam"]), Self.alarm] {
            let hands = Hands()
            let got = await runPlan([changed], yes: [toSam], hands: hands)
            #expect(got == [.asks(SkillPlan.readBack([changed]), yes: [SkillApproval(yesTo: changed)])])
            #expect(await hands.ran.isEmpty)
        }
        // one yes, one run: the same step twice asks the second time
        let twice = Hands()
        let got = await runPlan([Self.alarm, Self.alarm], yes: [Self.alarm], hands: twice)
        #expect(got.first == .done("Your alarm is set."))
        guard case .asks? = got.last else { Issue.record("\(got)"); return }
        #expect(await twice.ran == ["alarm"])
    }

    @Test func aYesIsADigestOfTheSkillAndEveryArgument() {
        let step = SkillStep("compose", ["kind": "message", "to": "Sam"])
        #expect(SkillApproval(yesTo: step) == SkillApproval(yesTo: SkillStep("compose", ["to": "Sam", "kind": "message"])))
        #expect(SkillApproval(yesTo: step).digest.count == 64)
        // words moved between arguments, or between a name and its value, are another step
        let spelled = [SkillStep("x", ["a": "bc"]), SkillStep("x", ["ab": "c"]), SkillStep("xa", ["b": "c"]),
                       SkillStep("x", ["a": "b", "c": ""]), SkillStep("x", ["a": "1:b"]), SkillStep("x")]
        #expect(Set(spelled.map(SkillApproval.init(yesTo:))).count == spelled.count)
    }
}

@Suite("her-skills: the model's plan only adds to the rules' (step 2)")
struct PlanChoiceTests {
    @Test func theModelsPlanIsTakenOnlyWhenItDoesMoreAndKeepsWhatTheRulesDid() {
        #expect(PlanChoice.takesModel(["weather", "reminder"], over: ["weather"]))
        #expect(!PlanChoice.takesModel(["weather"], over: []))  // a one-thing turn stays the rules'
        #expect(!PlanChoice.takesModel(["weather", "alarm"], over: ["reminder"]))  // drops what the rules did
        #expect(!PlanChoice.takesModel(["alarm", "timer"], over: ["alarm", "timer"]))  // no more than the rules
        #expect(PlanChoice.takesModel(["alarm.change", "reminder"], over: ["alarm"]))  // same family
        #expect(PlanChoice.takesModel(["weather", "reminder"], over: ["mac"]))  // as plan_score.py scored it
        let rules = [SkillStep("weather")]
        let model = [SkillStep("weather"), SkillStep("reminder", ["when": "6"])]
        #expect(PlanChoice.take(model: model, rules: rules) == HandsPlan(model, by: .model))
        #expect(PlanChoice.take(model: nil, rules: rules) == HandsPlan(rules, by: .rules))
        #expect(PlanChoice.take(model: [SkillStep("alarm")], rules: rules) == HandsPlan(rules, by: .rules))
        #expect(PlanChoice.take(model: [SkillStep("alarm", ["when": "7"])], rules: [])
                == HandsPlan([SkillStep("alarm", ["when": "7"])], by: .model))
        #expect(HandsBrainChoice.rulesOnly.model == nil)
    }
}

@Suite("her-skills: Settings > Skills (step 2)")
struct SkillSettingsTests {
    @Test func everyPhoneSkillHasARowAndTheMacKeepsItsOwnList() {
        let ids = SkillSettings.rows.map(\.skill.id)
        #expect(!ids.contains("mac") && ids.contains("home") && ids.contains("calendar.change"))
        #expect(ids == SkillRegistry.all.map(\.id).filter { $0 != "mac" })
    }

    @Test func aRowNamesTheSkillsThatShareItsSwitch() throws {
        let alarm = try #require(SkillSettings.rows.first { $0.skill.id == "alarm" })
        #expect(alarm.tool == "alarms" && alarm.shares == ["List alarms", "Turn off alarms", "Move an alarm"])
        #expect(SkillSettings.detail(alarm).contains("Its switch also covers: List alarms"))
        let weather = try #require(SkillSettings.rows.first { $0.skill.id == "weather" })
        #expect(weather.shares.isEmpty && SkillSettings.detail(weather).hasSuffix("Permission: read."))
    }

    @Test func turningOnNeverSkipsTheReadBackOfAToolThatIsOffByDefault() {
        #expect(SkillSettings.value(turningOn: true, tool: "home.control") == AgentPolicy.ask)
        #expect(SkillSettings.value(turningOn: true, tool: "alarms") == AgentPolicy.on)
        #expect(SkillSettings.value(turningOn: true, tool: "calendar.add") == AgentPolicy.ask)
        #expect(SkillSettings.value(turningOn: false, tool: "alarms") == AgentPolicy.off)
        var policy = AgentPolicy()
        if let row = SkillSettings.rows.first(where: { $0.skill.id == "home" }) {
            #expect(!SkillSettings.isOn(row, policy))
            policy.set(row.tool, SkillSettings.value(turningOn: true, tool: row.tool))
            #expect(SkillSettings.isOn(row, policy))
        }
    }
}
