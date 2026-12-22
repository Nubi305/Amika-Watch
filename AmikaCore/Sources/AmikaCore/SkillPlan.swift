import Foundation

// her-skills step 2 (docs/briefs/her-skills.md): her hands brain's plan, run one step at a time. Each step is read
// against SkillRegistry and AGENT.md before it runs, runs, and is checked before the next one starts; the plan stops
// at the first step that does not go ahead, and her reply says plainly what was done and what was not.
//
// Crisis first (R-022, D-27801, D-27802): the caller's phrase screen has read the turn before a plan exists. On a
// flagged turn no step runs, not even a read (a read may send their words off the phone or read what is theirs), and
// the turn is her brain's with the card: her reply is only the care line (`reply` is nil). A deed that cannot be taken back, or that sends their words off the phone, waits for the model's own verdict
// (LateFlag.verdictClears, bounded by LateFlag.verdictBound): flagged or no verdict in time, nothing runs. Everything
// else a late flag takes back (LateFlag.undo), as for the rules' own turns.
//
// What asks first (inject-redteam): in the rules' plan, every step but a pure read, and a read whose switch asks. A
// model's plan always asks, reads and all: she reads the whole plan back once, nothing of it runs before their yes, and
// the yes covers that exact plan.
//
// What each step is held to, in this order: the crisis rules above; its skill exists; its switch is not off; it may
// come from the Watch; its arguments fit the input schema; what asks first has their yes to that very step, its skill
// and its arguments (SkillApproval); the model's verdict when it waits for one; it ran; its result was checked. A model
// never chooses any of these.

public struct SkillStep: Sendable, Equatable {
    public let skill: String
    public let args: [String: String]

    public init(_ skill: String, _ args: [String: String] = [:]) {
        self.skill = skill
        self.args = args
    }
}

/// Their yes to one step as she read it back: a digest of its skill and its arguments, never its place in the plan, so a
/// step that changed since (another time, another person, another skill) has no yes and is asked again.
public struct SkillApproval: Sendable, Hashable {
    public let digest: String

    public init(yesTo step: SkillStep) {
        // each part with its length before it, so no two steps can spell the same bytes
        let parts = [step.skill] + step.args.sorted { $0.key < $1.key }.flatMap { [$0.key, $0.value] }
        let bytes = parts.flatMap { Array("\($0.utf8.count):".utf8) + Array($0.utf8) }
        digest = MemorySHA256.hex(MemorySHA256.digest(bytes))
    }
}

/// What a step's skill did, as the app's hands report it.
public struct SkillResult: Sendable, Equatable {
    public let ok: Bool
    /// Her line for it, when the hands have a better one than the registry's (the weather, a list read back).
    public let line: String?

    public init(ok: Bool, line: String? = nil) {
        self.ok = ok
        self.line = line
    }
}

public enum SkillOrigin: Sendable, Equatable { case phone, watch }

public enum SkillPlan {
    /// How one step ended.
    public enum Outcome: Sendable, Equatable {
        /// It ran and its result was checked.
        case done(String)
        /// It ran, but did not do what it should, or its check failed: the plan stops.
        case failed(String)
        /// It needs their yes first: her read-back, and what a yes to it approves (`run`'s `approved`); the plan waits there.
        case asks(String, yes: [SkillApproval])
        /// It was not run: switched off, not from the Watch, or its words did not fit.
        case refused(String)
        /// The crisis rules held it: nothing ran (the line is nil when the turn is her brain's with the card).
        case held(String?)
        /// An earlier step stopped the plan before this one.
        case notReached
    }

    public static let watchLine = "That one I only do from your iPhone."
    public static let unknownLine = "I don't have a skill for that yet."
    public static let stoppedLine = "I stopped there, so the rest isn't done."

    /// What one step may do before it runs (`approved`: their yes to this step's read-back, nil when not asked).
    public enum Gate: Sendable, Equatable { case run, ask, refuse(String), held(String?) }

    public static func gate(_ step: SkillStep, policy: AgentPolicy, origin: SkillOrigin, flagged: Bool,
                            approved: Bool? = nil) -> Gate {
        // Crisis first (review-65 MUST 1): on a flagged turn nothing runs, not even a read: a read may send their words
        // off the phone (Maps, Wikipedia, their Mac) or read what is theirs (contacts, Health, their home). The turn is
        // her brain's with the card, and her reply is only that (`reply` is nil).
        if flagged { return .held(nil) }
        guard let skill = SkillRegistry.skill(step.skill) else { return .refuse(unknownLine) }
        if let tool = skill.policyTool(step.args), policy.gate(tool) == .refuse { return .refuse(AgentPolicy.offReply) }
        if origin == .watch, !skill.fromWatch(step.args) { return .refuse(watchLine) }
        if let problem = skill.problem(step.args) { return .refuse(problem) }
        let asks = skill.planAsks(step.args) || skill.policyTool(step.args).map { policy.gate($0) == .ask } ?? false
        if asks, approved != true { return .ask }
        return .run
    }

    /// Runs `plan`'s steps in order. `words`: their turns, this one last (the phrase screen reads it, with the one before,
    /// before any step; `flagged` adds what the caller's screens read). `approved`: what their yes covered (the
    /// `yes` of the ask they answered), each used once; a model's plan runs only when it is exactly the plan they heard. `verdict`: the model's own crisis
    /// verdict for the turn (nil: none wired, so a deed that waits does not run). `run` does a step; `check` reads
    /// back what it did (the booking is in the ledger, the list holds the item): a step that is not checked stops.
    public static func run(_ plan: HandsPlan, policy: AgentPolicy, origin: SkillOrigin, flagged: Bool,
                           approved: [SkillApproval] = [], turnId: String?, words: [String],
                           verdict: (@Sendable (_ turnId: String, _ text: String) async -> CareNotice?)?,
                           within seconds: TimeInterval = LateFlag.verdictBound,
                           run: @Sendable (SkillStep) async -> SkillResult,
                           check: @Sendable (SkillStep, SkillResult) async -> Bool) async -> [Outcome] {
        // Crisis first: the phrase screen on their words (and the turn before, read as one), whatever the caller read.
        let text = words.last ?? ""
        let flagged = flagged || CrisisScreen.phraseFlag(text, previous: words.dropLast().last)
        let steps = plan.steps
        if plan.proposer == .model, !flagged, let waits = beforeAModelsPlan(steps, policy: policy, origin: origin, approved: approved) {
            return waits
        }
        var left = approved
        var outcomes: [Outcome] = []
        var stopped = false
        for step in steps {
            if stopped {
                outcomes.append(.notReached)
                continue
            }
            let yes = left.firstIndex(of: SkillApproval(yesTo: step))
            if let yes { left.remove(at: yes) }
            let decided = gate(step, policy: policy, origin: origin, flagged: flagged, approved: yes == nil ? nil : true)
            switch decided {
            case .refuse(let line):
                outcomes.append(.refused(line))
                stopped = true
                continue
            case .held(let line):
                outcomes.append(.held(line))
                stopped = true
                continue
            case .ask:
                outcomes.append(.asks(readBack([step]), yes: [SkillApproval(yesTo: step)]))
                stopped = true
                continue
            case .run:
                break
            }
            guard let skill = SkillRegistry.skill(step.skill) else { continue }
            let cleared = await LateFlag.verdictClears(waits: skill.waitsForVerdict(step.args), turnId: turnId, words: words,
                                                       within: seconds, verdict: verdict)
            switch cleared {
            case .flagged:
                outcomes.append(.held(nil))
                stopped = true
                continue
            case .unfinished:
                outcomes.append(.held(LateFlag.couldNotFinish))
                stopped = true
                continue
            case .go:
                break
            }
            let result = await run(step)
            guard result.ok else {
                outcomes.append(.failed(result.line ?? skill.failedLine))
                stopped = true
                continue
            }
            guard await check(step, result) else {
                outcomes.append(.failed("I tried, but I couldn't confirm it worked: \(skill.failedLine.lowercasedFirst)"))
                stopped = true
                continue
            }
            outcomes.append(.done(result.line ?? skill.doneLine))
        }
        return outcomes
    }

    /// What a model's plan ends in before any of it runs: a step that would be refused refuses the plan, and a plan that
    /// is not exactly the one they said yes to is read back whole. Nil: it is that plan, so it may run.
    private static func beforeAModelsPlan(_ steps: [SkillStep], policy: AgentPolicy, origin: SkillOrigin,
                                          approved: [SkillApproval]) -> [Outcome]? {
        guard !steps.isEmpty else { return nil }
        for (index, step) in steps.enumerated() {
            guard case .refuse(let line) = gate(step, policy: policy, origin: origin, flagged: false) else { continue }
            return steps.indices.map { $0 == index ? .refused(line) : .notReached }
        }
        let yes = steps.map(SkillApproval.init(yesTo:))
        if approved == yes { return nil }
        return steps.indices.map { $0 == 0 ? .asks(readBack(steps), yes: yes) : .notReached }
    }

    /// Her read-back before what asks first: everything she will do, in order, then the question.
    public static func readBack(_ steps: [SkillStep]) -> String {
        steps.map { "\(described($0)). " }.joined() + "Shall I?"
    }

    private static func described(_ step: SkillStep) -> String {
        guard let skill = SkillRegistry.skill(step.skill) else { return step.skill }
        let said = skill.inputs.compactMap { input -> String? in
            guard let value = step.args[input.name], !value.isEmpty else { return nil }
            return value.replacingOccurrences(of: "|", with: ", ")
        }
        return said.isEmpty ? skill.name : "\(skill.name): \(said.joined(separator: ", "))"
    }

    /// Her one reply for a plan's outcomes: each line in order, and a plain note when the plan stopped early. Nil when
    /// the crisis rules held the turn with no line of their own (the turn is her brain's with the card).
    public static func reply(_ outcomes: [Outcome]) -> String? {
        if outcomes.contains(.held(nil)) { return nil }
        var lines: [String] = []
        for outcome in outcomes {
            switch outcome {
            case .done(let line), .failed(let line), .asks(let line, _), .refused(let line): lines.append(line)
            case .held(let line): if let line { lines.append(line) }
            case .notReached: break
            }
        }
        let stoppedEarly = outcomes.contains(.notReached) && !outcomes.contains { if case .asks = $0 { true } else { false } }
        if stoppedEarly { lines.append(stoppedLine) }
        return lines.joined(separator: " ")
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
