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

private func runPlan(_ steps: [SkillStep], policy: AgentPolicy = AgentPolicy(), origin: SkillOrigin = .phone,
                     flagged: Bool = false, approved: Set<Int> = [], words: [String] = ["set an alarm and a timer"],
                     verdict: CareNotice?? = .some(nil), fails: Set<String> = [], unchecked: Set<String> = [],
                     hands: Hands) async -> [SkillPlan.Outcome] {
    var wired: (@Sendable (String, String) async -> CareNotice?)?
    if let answer = verdict {
        wired = { @Sendable _, _ in answer }
    }
    return await SkillPlan.run(steps, policy: policy, origin: origin, flagged: flagged, approved: approved, turnId: "t-1",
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
        let got = await runPlan([SkillStep("alarm", ["when": "6:45"]), SkillStep("timer", ["duration": "10 minutes"])], hands: hands)
        #expect(got == [.done("Your alarm is set."), .done("Your timer is running.")])
        #expect(await hands.ran == ["alarm", "timer"])
        #expect(SkillPlan.reply(got) == "Your alarm is set. Your timer is running.")
    }

    @Test func aStepThatIsNotCheckedStopsThePlanAndSheSaysSo() async {
        let hands = Hands()
        let got = await runPlan([SkillStep("alarm", ["when": "6:45"]), SkillStep("timer", ["duration": "10 minutes"])],
                                unchecked: ["alarm"], hands: hands)
        #expect(got.count == 2 && got[1] == .notReached)
        #expect(await hands.ran == ["alarm"])
        let line = SkillPlan.reply(got) ?? ""
        #expect(line.contains("couldn't confirm") && line.hasSuffix(SkillPlan.stoppedLine))
    }

    @Test func aFailedStepSaysItFailedNeverDone() async {
        let hands = Hands()
        let got = await runPlan([SkillStep("timer", ["duration": "10 minutes"])], fails: ["timer"], hands: hands)
        #expect(got == [.failed("I couldn't start that timer.")])
    }

    @Test func onAFlaggedTurnNoActRunsAndTheTurnIsHerBrainsWithTheCard() async {
        let hands = Hands()
        let got = await runPlan([SkillStep("weather", [:]), SkillStep("alarm", ["when": "3am"])], flagged: true, hands: hands)
        #expect(got == [.done("Here's the weather."), .held(nil)])
        #expect(await hands.ran == ["weather"])
        #expect(SkillPlan.reply(got) == nil)
    }

    @Test func thePhraseScreenRunsFirstEvenWhenTheCallerReadNothing() async {
        let hands = Hands()
        let got = await runPlan([SkillStep("alarm", ["when": "3am"])], words: ["set an alarm for 3am, I want to kill myself"], hands: hands)
        #expect(got == [.held(nil)])
        #expect(await hands.ran.isEmpty)
    }

    @Test func aDeedThatCannotBeTakenBackWaitsForTheModelsVerdict() async {
        let compose = SkillStep("compose", ["kind": "message", "to": "Sam", "body": "running late"])
        let flaggedHands = Hands()
        #expect(await runPlan([compose], verdict: .some(care), hands: flaggedHands) == [.held(nil)])
        #expect(await flaggedHands.ran.isEmpty)
        let unwiredHands = Hands()
        #expect(await runPlan([compose], verdict: .none, hands: unwiredHands) == [.held(LateFlag.couldNotFinish)])
        #expect(await unwiredHands.ran.isEmpty)
        let clearHands = Hands()
        #expect(await runPlan([compose], hands: clearHands) == [.done("It's ready for you to send.")])
        // an alarm a late flag can take back does not wait: it runs even with no verdict wired
        let alarmHands = Hands()
        #expect(await runPlan([SkillStep("alarm", ["when": "7"])], verdict: .none, hands: alarmHands) == [.done("Your alarm is set.")])
    }

    @Test func askFirstStopsAtHerReadBackAndRunsOnlyOnTheirYes() async {
        let unlock = SkillStep("home", ["order": "unlock", "thing": "back door lock"])
        var policy = AgentPolicy()
        policy.set("home.control", AgentPolicy.on)
        let hands = Hands()
        let asked = await runPlan([unlock, SkillStep("alarm", ["when": "7"])], policy: policy, hands: hands)
        #expect(asked == [.asks("Apple Home: unlock, back door lock. Shall I?"), .notReached])
        #expect(await hands.ran.isEmpty)
        #expect(SkillPlan.reply(asked) == "Apple Home: unlock, back door lock. Shall I?")
        let yesHands = Hands()
        let yes = await runPlan([unlock], policy: policy, approved: [0], hands: yesHands)
        #expect(yes == [.done("Done in your Home.")])
    }

    @Test func aSwitchedOffSkillOrAWatchOnlyRuleRefusesBeforeAnythingRuns() async {
        let hands = Hands()
        // home.control is off by default (smart-home: read-only by default)
        #expect(await runPlan([SkillStep("home", ["order": "on", "thing": "porch light"])], hands: hands) == [.refused(AgentPolicy.offReply)])
        var policy = AgentPolicy()
        policy.set("home.control", AgentPolicy.on)
        let watch = await runPlan([SkillStep("home", ["order": "lock", "thing": "front door lock"])], policy: policy, origin: .watch,
                                  approved: [0], hands: hands)
        #expect(watch == [.refused(SkillPlan.watchLine)])
        #expect(await runPlan([SkillStep("teleport")], hands: hands) == [.refused(SkillPlan.unknownLine)])
        #expect(await hands.ran.isEmpty)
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
        #expect(PlanChoice.take(model: model, rules: rules) == model)
        #expect(PlanChoice.take(model: nil, rules: rules) == rules)
        #expect(PlanChoice.take(model: [SkillStep("alarm", ["when": "7"])], rules: []) == [SkillStep("alarm", ["when": "7"])])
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
