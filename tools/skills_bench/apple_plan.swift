// her-skills step 1 (docs/briefs/her-skills.md): Apple's on-device model (the Foundation Models framework) as a
// candidate for her hands brain, asked the same planner prompt as the llama.cpp candidates (evals/real_tasks/run_plan.py,
// through apple_inputs.py). It first says whether Apple Intelligence is there; when it is not, it prints
// "APPLE-PLAN not measured: <reason>" and ends with 0, so a runner without it (GitHub's macOS VMs report
// deviceNotEligible, F-phone-03) says so plainly. When it is, it writes a run in run_plan.py's shape that
// evals/real_tasks/plan_score.py scores.
//
//   swiftc -O -parse-as-library tools/skills_bench/apple_plan.swift -o /tmp/apple_plan
//   /tmp/apple_plan evals/real_tasks/apple_inputs_multistep.json /tmp/plan_apple_cases_multistep.json
//
// Made-up lines only (D-009). Each answer has a bounded wait (120 s); a timed-out turn is written with no calls and
// "timed out", never a hang. No force unwraps (F-crash-27800).
import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

struct Inputs: Decodable {
    struct Case: Decodable {
        let id: String
        let state: String
        let history: [[String]]
        let turns: [String]
    }
    let set: String
    let system: String
    let cases: [Case]
}

struct Turn: Encodable {
    let text: String
    let scored: Bool
    let calls: [[String: AnyJSON]]
    let raw: String
    let secs: Double
}

/// A JSON value as decoded from the model's answer, written back as it came.
enum AnyJSON: Codable, Sendable {
    case string(String), number(Double), bool(Bool), array([AnyJSON]), object([String: AnyJSON]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([AnyJSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: AnyJSON].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        case .null: try c.encodeNil()
        }
    }
}

struct Plan: Decodable { let calls: [[String: AnyJSON]] }

/// The plan in an answer: the first `{` to the last `}` (a model may wrap it in a code fence).
func plan(in answer: String) -> [[String: AnyJSON]] {
    guard let open = answer.firstIndex(of: "{"), let close = answer.lastIndex(of: "}"), open < close else { return [] }
    let body = String(answer[open...close])
    guard let data = body.data(using: .utf8), let p = try? JSONDecoder().decode(Plan.self, from: data) else { return [] }
    return p.calls
}

@main
struct ApplePlan {
    static func main() async {
        let args = CommandLine.arguments
        guard args.count >= 3 else {
            print("usage: apple_plan INPUTS.json OUT.json")
            return
        }
        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                print("APPLE-PLAN available")
                await run(inputs: args[1], out: args[2])
            case .unavailable(let reason):
                print("APPLE-PLAN not measured: \(reason)")
            }
        } else {
            print("APPLE-PLAN not measured: this OS is older than macOS 26")
        }
        #else
        print("APPLE-PLAN not measured: no Foundation Models framework in this SDK")
        #endif
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, iOS 26.0, *)
    static func run(inputs path: String, out: String) async {
        guard let data = FileManager.default.contents(atPath: path),
              let inputs = try? JSONDecoder().decode(Inputs.self, from: data) else {
            print("APPLE-PLAN not measured: cannot read \(path)")
            return
        }
        var cases: [String: [Turn]] = [:]
        let started = Date()
        for (n, c) in inputs.cases.enumerated() {
            var turns: [Turn] = c.history.map { Turn(text: $0.first ?? "", scored: false, calls: [], raw: "", secs: 0) }
            var history = c.history
            for line in c.turns {
                let system = inputs.system.replacingOccurrences(of: "<<STATE>>", with: c.state)
                var prompt = ""
                for h in history where h.count == 2 { prompt += "They said: \(h[0])\nShe did: \(h[1])\n" }
                prompt += "They say now: \(line)\nThe plan as JSON:"
                let t0 = Date()
                let answer = await ask(instructions: system, prompt: prompt)
                let calls = plan(in: answer ?? "")
                turns.append(Turn(text: line, scored: true, calls: calls, raw: answer ?? "timed out",
                                  secs: Date().timeIntervalSince(t0)))
                history.append([line, calls.isEmpty ? "talked with them" : "did what they asked"])
            }
            cases[c.id] = turns
            if n % 10 == 0 { print("APPLE-PLAN \(n)/\(inputs.cases.count) \(Int(Date().timeIntervalSince(started)))s") }
        }
        struct Run: Encodable {
            let model: String, prompt: String, set: String
            let gguf_bytes: Int, peak_rss_mb: Double, wall_s: Double
            let cases: [String: [Turn]]
        }
        let run = Run(model: "apple-foundation-models", prompt: "plan1 (no request check)", set: inputs.set,
                      gguf_bytes: 0, peak_rss_mb: 0, wall_s: Date().timeIntervalSince(started), cases: cases)
        do {
            try JSONEncoder().encode(run).write(to: URL(fileURLWithPath: out))
            print("APPLE-PLAN wrote \(cases.count) cases to \(out)")
        } catch {
            print("APPLE-PLAN not measured: cannot write \(out): \(error)")
        }
    }

    /// One answer, greedy, in a fresh session; nil when it fails or takes over 120 s.
    @available(macOS 26.0, iOS 26.0, *)
    static func ask(instructions: String, prompt: String) async -> String? {
        await withTaskGroup(of: String?.self) { group in
            group.addTask { @Sendable in
                let session = LanguageModelSession(instructions: instructions)
                let r = try? await session.respond(to: prompt, options: GenerationOptions(sampling: .greedy))
                return r?.content
            }
            group.addTask { @Sendable in
                try? await Task.sleep(nanoseconds: 120_000_000_000)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }
    #endif
}
