import Foundation

// her-skills step 2: her hands brain behind one interface, so the model that plans is one line of configuration
// (the lead's ask: mind-up may choose one model for her chat and her hands). Step 1 chose, by numbers, Qwen3-4B Q4_K_M
// planning after the rules (evals/real_tasks/HER_SKILLS.md: bench held-out 159/202 against the rules' 125/202, talk
// taken 0/68). The choice between the two plans is `PlanChoice.take`, the same rule plan_score.py's `more` scored.
// Until a model is wired on the phone, the rules' plan is the only one, and nothing changes.

/// Something that turns what they said into a plan of skill calls: a model behind llama.cpp, Apple's on-device model,
/// or none. It sees only the turn and what is set; it never runs anything (SkillPlan does, after the gates).
public protocol HandsPlanner: Sendable {
    /// The model's name for the "What I did" log and the bench (e.g. "Qwen3-4B-Q4_K_M").
    var name: String { get }
    /// The plan for `text`, or nil when it has none (no model loaded, timed out, nothing it understood).
    /// `schema`: SkillRegistry.planSchema over the skills that are switched on.
    func plan(_ text: String, schema: String) async -> [SkillStep]?
}

/// Which hands brain plans: the rules alone (today), or a model after the rules.
public struct HandsBrainChoice: Sendable, Equatable {
    public static let rulesOnly = HandsBrainChoice(model: nil)
    /// Step 1's pick, by numbers; the file is named, never bundled (it is downloaded like her mind, on their yes).
    public static let chosen = HandsBrainChoice(model: "Qwen3-4B-Q4_K_M.gguf")

    /// The model file, or nil for the rules alone.
    public let model: String?
}

public enum PlanChoice {
    /// The model's plan is taken over the rules' when it does two things or more, more than the rules did, and
    /// everything the rules did is in it: it adds to the rules, it never replaces them (plan_score.py `more`; the Mac's
    /// need is matched by any of the model's skills, as scored). A one-thing turn stays the rules'.
    public static func takesModel(_ model: [String], over rules: [String]) -> Bool {
        guard model.count >= 2, model.count > rules.count else { return false }
        var left = model
        for tool in rules {
            let family = tool.split(separator: ".").first.map(String.init) ?? tool
            guard let hit = left.firstIndex(where: { $0 == tool || ($0.split(separator: ".").first.map(String.init) ?? $0) == family || tool == "mac" })
            else { return false }
            left.remove(at: hit)
        }
        return true
    }

    /// The plan that runs: the model's when `takesModel`, else the rules' (or the model's when the rules found none).
    /// Every step still goes through SkillPlan's gates.
    public static func take(model: [SkillStep]?, rules: [SkillStep]) -> [SkillStep] {
        guard let model else { return rules }
        if takesModel(model.map(\.skill), over: rules.map(\.skill)) { return model }
        return rules.isEmpty ? model : rules
    }
}
