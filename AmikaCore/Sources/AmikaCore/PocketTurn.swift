import Foundation

// phone-pocket: one Watch Talk's engine, start to ready, with or without phone-mind. PhonePocket (the iPhone) holds a
// PocketMindAdapter only once phone-mind's PhoneMind exists (her model downloaded); until then it holds nil and the
// turn goes exactly as before: Apple's lite model is the only engine the policy hears of, nothing is loaded, and
// today's paths answer. Kept here, not in the app, so both paths are tested on Linux (PocketTurnTests).

public struct PocketTurnStart: Sendable, Equatable {
    public var plan: PocketPlan
    /// nil when no mind is attached (today's path): nothing was loaded for this turn.
    public var ready: PocketReady?

    /// Public: PhonePocket (the app) rebuilds one from a turn's plan and readiness; a struct's implicit memberwise
    /// init is internal (CI run 47510274805; lint_core_access catches it on Linux).
    public init(plan: PocketPlan, ready: PocketReady?) {
        self.plan = plan
        self.ready = ready
    }

    /// The engine to record for the turn: the one made ready, else today's rule (`answeredHere`: the iPhone's
    /// Foundation Models answered; otherwise the Mac did, recorded as `none`).
    public func engine(answeredHere: Bool) -> PocketEngine {
        if let ready { return ready.engine }
        return answeredHere ? .foundationLite : .none
    }
}

public enum PocketTurn {
    /// The readings, completed with what the mind knows: its engines, the one loaded now, and her model's measured
    /// size. With no mind: lite only (when the app has it), nothing loaded, the default model size.
    public static func conditions(_ base: PocketConditions, mind: PocketMindAdapter?, liteAvailable: Bool) async -> PocketConditions {
        var c = base
        guard let mind else {
            c.backends = liteAvailable ? [.foundationLite] : []
            c.loaded = nil
            return c
        }
        c.backends = mind.backends(liteAvailable: liteAvailable)
        c.loaded = await mind.loadedEngine()
        c.modelBytes = mind.modelBytes
        return c
    }

    /// What runs before anything touches the mind: on the iPhone, the crisis screen's file read (`screenReady`), so
    /// her ~3 GB load never races the screen's read at launch (crisis-reach's launch-order check). A step that throws
    /// is logged by the caller's choice and passed over: the turn still goes on to the crisis check and the reply.
    public typealias ReadyStep = @Sendable () async throws -> Void

    /// The crisis screen's load as a ready step: free once the screen is loaded (one lock read, no hop); otherwise
    /// the file is read off the caller's actor, once (CrisisScreen.load is idempotent under its lock, so a launch
    /// warm-up already reading it is waited for, not repeated).
    public static func screenReady(_ screen: CrisisScreen) -> ReadyStep {
        return {
            guard screen.status == .notLoaded else { return }
            _ = await Task.detached(priority: .userInitiated) { screen.load() }.value
        }
    }

    /// Her mind, once the app knows whether her model file is there and checked. On the iPhone: waits for the launch's
    /// own check of the file (MindDownload), makes her mind if it passed (PhoneHerMind.prepareIfReady), and returns
    /// it; nil when there is no checked file. fable-app review item 4: after a background relaunch the first event is
    /// talk_start, and the launch's check had not finished, so the turn went to lite though her file was there.
    public typealias MindSource = @Sendable () async -> PocketMindAdapter?

    /// Plans the turn and, with a mind, readies the chosen engine (PocketReload: a late or failed load goes to lite).
    /// `ready` runs first, before the mind is asked anything; a throw from it does not stop the turn. With no mind
    /// attached yet, `mindWhenReady` is asked for one (after `ready`).
    public static func start(_ base: PocketConditions, mind: PocketMindAdapter?, liteAvailable: Bool,
                             ready: ReadyStep? = nil, mindWhenReady: MindSource? = nil,
                             now: @Sendable () -> TimeInterval) async -> PocketTurnStart {
        if let ready { try? await ready() }
        var mind = mind
        if mind == nil, let mindWhenReady { mind = await mindWhenReady() }
        let c = await conditions(base, mind: mind, liteAvailable: liteAvailable)
        let plan = PocketPolicy.plan(c)
        guard let mind else { return PocketTurnStart(plan: plan, ready: nil) }
        let ready = await PocketReload.prepare(plan, mind: mind, backends: c.backends, now: now)
        return PocketTurnStart(plan: plan, ready: ready)
    }
}

extension PocketTurn {
    /// fable-app review item 3: the plan is obeyed on the turn path, not only shown in the Lab. Her mind answers only
    /// when it is made AND the plan for this moment picks her model (gpu or cpu): low memory for a fresh load,
    /// critical heat with nothing resident, or a nearly flat battery unplugged put the turn on lite (or the Mac), and
    /// nothing is loaded. Checked once, before the turn asks the governor (phone-mind: a load under way is given up
    /// only by stopping the turn).
    public static func herMindReady(mindMade: Bool, plan: PocketPlan) -> Bool {
        mindMade && (plan.engine == .gpu || plan.engine == .cpu)
    }
}
