import Foundation

// phone-pocket: the turn's engine, made ready. After iOS evicted the app (a suspended app holding a 2.5 GB model is a
// prime jetsam target, F-phone-01), the first Watch Talk finds no model loaded: this loads it on the engine the policy
// chose, from the memory-mapped file and the saved persona prefix, as fast as the phone allows. Meanwhile the Watch
// keeps its own "Thinking..." (TalkMachine: "Amika is thinking..." after 10 s): nothing is sent that would end it.
// If the load fails or would outrun the Watch's wait, Apple's lite model answers instead, labelled.

/// What phone-pocket needs from phone-mind's engines (docs/PHONE_FIRST.md section 6). phone-mind's `Mind` adopts
/// this through a small adapter; until it lands, the iPhone uses no engine of its own here and the tests a fake.
public protocol PocketMindHost: AnyObject, Sendable {
    /// The engine her model is loaded on now, nil if none.
    func loadedEngine() async -> PocketEngine?
    /// Loads her model on `engine` (weights memory-mapped) with `threads` CPU threads, moving it if it is on another
    /// engine, and returns the engine it loaded on: the mind may refuse the GPU (app not active, phone hot) and load
    /// the CPU instead. Her saved prefix is restored at the first reply (phone-mind: tens of ms), not here. Throws on
    /// failure; the model is then not loaded.
    @discardableResult
    func load(_ engine: PocketEngine, threads: Int) async throws -> PocketEngine
    /// The app is leaving the foreground: no Metal call may follow (phone-mind's resign-active rule).
    func leaveGPU() async
}

public struct PocketReady: Sendable, Equatable {
    public var plan: PocketPlan
    /// The engine that will answer (the plan's, or Apple's lite model after a failed or late load, or none).
    public var engine: PocketEngine
    /// Milliseconds spent loading, nil when nothing was loaded.
    public var loadMs: Double?
    public var fellBack: Bool
}

public enum PocketReload {
    /// The longest a load may take before the turn goes to the lite model: the Watch gives up after
    /// TalkMachine.giveUpAfter (40 s) and the reply still needs its first sentence.
    public static let loadBudget: TimeInterval = 20

    /// Readies the engine for one turn. `now` is a monotonic clock in seconds (the tests pass a fake).
    public static func prepare(_ plan: PocketPlan, mind: PocketMindHost, backends: Set<PocketEngine>,
                               now: @Sendable () -> TimeInterval) async -> PocketReady {
        guard plan.engine.isHerModel else {
            return PocketReady(plan: plan, engine: plan.engine, loadMs: nil, fellBack: false)
        }
        let start = now()
        do {
            // The plan was made from a reading; the mind may have moved since (evicted, or loaded by another turn).
            let current = await mind.loadedEngine()
            guard plan.reload || current != plan.engine else {
                return PocketReady(plan: plan, engine: plan.engine, loadMs: nil, fellBack: false)
            }
            let got = try await mind.load(plan.engine, threads: plan.threads)
            let took = now() - start
            if took > loadBudget, backends.contains(.foundationLite) {
                // Loaded, but too late for this turn: the model stays for the next one.
                return PocketReady(plan: plan, engine: .foundationLite, loadMs: took * 1000, fellBack: true)
            }
            return PocketReady(plan: plan, engine: got, loadMs: took * 1000, fellBack: got != plan.engine)
        } catch {
            let fallback: PocketEngine = backends.contains(.foundationLite) ? .foundationLite : .none
            return PocketReady(plan: plan, engine: fallback, loadMs: (now() - start) * 1000, fellBack: true)
        }
    }
}
