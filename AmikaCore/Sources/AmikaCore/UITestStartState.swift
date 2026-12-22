import Foundation

/// A named starting state for the iPhone's UI tests: `-AmikaStartState <name>`, read in Debug builds only
/// (AmikaPhone/Onboarding/UITestStart.swift, inside `#if DEBUG`; check_guards' start_state_only_in_debug keeps every
/// app-side mention there, and the .ipa is archived in the Release configuration, where DEBUG is not set).
///
/// Why: what a first run saved outlives the app between UI tests, so a plain launch met whatever an earlier test left
/// behind (nightly 49032989540: the Lite line, 406 pt at accessibilityXXXL, above Settings in tests that never asked
/// for it). A test that cares names its state, and the app is put there before the first scene.
public enum UITestStartState: String, Sendable, CaseIterable {
    /// No first run saved, no Mac, no mind: what a plain launch met before any test finished a first run.
    case plain
    /// First run finished live with Later and just this iPhone, no Mac, her mind not asked for: the Lite line.
    case lite
    /// First run finished live with her mind chosen, and her mind present (a made-up file, nothing downloaded).
    case mindReady

    public static let argument = "-AmikaStartState"

    /// The state named after `-AmikaStartState`, or nil (no argument, no name after it, or a name that is not one).
    public static func named(in arguments: [String]) -> UITestStartState? {
        guard let i = arguments.firstIndex(of: argument), i + 1 < arguments.count else { return nil }
        return UITestStartState(rawValue: arguments[i + 1])
    }

    /// The first run this state starts from, as a person would have finished it; nil: none saved.
    public var savedFlow: OnboardingFlow? {
        switch self {
        case .plain: nil
        case .lite: Self.finishedFirstRun(mind: .later)
        case .mindReady: Self.finishedFirstRun(mind: .download)
        }
    }

    /// Her mind is there and checked in this state.
    public var mindPresent: Bool { self == .mindReady }

    /// First run on this iPhone, walked to the end through its own events: every permission granted, just this
    /// iPhone at the Mac step, nothing tried, the helpline country skipped (it follows the region), the defaults kept.
    static func finishedFirstRun(mind: MindChoice) -> OnboardingFlow {
        var flow = OnboardingFlow(device: .phone)
        for _ in 0..<40 where flow.step != .done {
            let event: OnboardingEvent
            switch flow.step {
            case .mind: event = .chooseMind(mind)
            case .permission(let permission): event = flow.asksHere(permission) ? .answered(granted: true) : .next
            case .crisisCountry, .bridgeSetup, .look: event = .skip
            default: event = .next
            }
            guard flow.handle(event) else { break }
        }
        return flow
    }
}
