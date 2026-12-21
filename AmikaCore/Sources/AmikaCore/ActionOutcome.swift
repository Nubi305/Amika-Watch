import Foundation

// watch-link step 3 (docs/briefs/watch-link.md): honest outcomes. Ideas from iphone-cli (MIT, HyunSeob): four
// outcome states, `unknown` meaning "may have reached it: do not resend, look"; and from mochi-for-watch (Apache-2.0):
// two results reported apart (the other side agreed / it was saved). No code of either is used (R-017).
//
// Every action Amika reports (her hands, errands, home, reminders, messages, approvals) ends in exactly one of four
// states, and the words she says or the Watch shows match it. She never says "done" for `unknown`.

public enum ActionOutcome: String, Sendable, Equatable, CaseIterable {
    /// It happened, and was checked (iOS answered, the other side acked, a write read back as set).
    case done
    /// It waits on something named (their yes, the iPhone, the other side).
    case pending
    /// Nothing reached its target: safe to try again.
    case notSent = "not sent"
    /// It may have happened: not claimed done, not sent again blindly.
    case unknown

    /// The plain line for this state. `waitingOn` names what a pending action waits on ("your yes", "your iPhone").
    public func line(waitingOn: String = "your iPhone") -> String {
        switch self {
        case .done: HonestWords.done
        case .pending: "It's waiting on \(waitingOn)"
        case .notSent: HonestWords.notSent
        case .unknown: HonestWords.unknown
        }
    }
}

public enum HonestWords {
    public static let done = "I've set it"
    public static let notSent = "I couldn't send it"
    public static let unknown = "I'm not sure it went through"

    /// Words that say a thing happened. A line with one of these is a claim of `done`.
    static let doneMarkers = ["i've set", "i've sent", "i've added", "i've booked", "i've turned", "i've cancelled",
                              "i've locked", "i've stopped", "i've saved", "it's done", "all done", "done.", "done!",
                              "went through", "is set", "are set", "sent.", "sent!", "approved", "denied", "stopped"]
    /// Words that take a claim back ("I'm not sure it went through", "couldn't", "not sent").
    static let doubtMarkers = ["not sure", "couldn't", "could not", "not sent", "didn't", "did not", "isn't", "wasn't",
                               "no answer", "may not", "might not", "can't tell", "unconfirmed", "not confirmed"]

    /// True when `line` claims the action happened.
    public static func claimsDone(_ line: String) -> Bool {
        let l = line.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        if doubtMarkers.contains(where: { l.contains($0) }) { return false }
        return doneMarkers.contains { l.contains($0) } || l == "done" || l == "sent"
    }

    /// The rule: only `done` may be said as done.
    public static func fits(_ line: String, _ outcome: ActionOutcome) -> Bool {
        outcome == .done || !claimsDone(line)
    }
}

/// An action with two results reported apart: the other side agreed (an approval landed, a booking accepted) and the
/// result was saved (the tool ran, the event reached the calendar).
public struct TwoPartOutcome: Sendable, Equatable {
    public var agreed: ActionOutcome
    public var saved: ActionOutcome

    public init(agreed: ActionOutcome, saved: ActionOutcome) {
        self.agreed = agreed
        self.saved = saved
    }
}

// MARK: - each tool's result in the four states

public extension ActionOutcome {
    /// Her hands (timers, alarms, reminders, lists, calendar): nil for a turn that changed nothing and asks nothing
    /// (there is no action to report).
    static func of(_ hands: HandsOutcome) -> ActionOutcome? {
        switch hands {
        case .acted: .done
        case .asked: .pending
        case .refused: .notSent
        case .nothing: nil
        }
    }

    /// One booking (a reminder, timer or alarm), as iOS answered it. No answer in time is `not sent`: the request is
    /// withdrawn then (PhoneHands), so nothing rings outside her list.
    static func of(_ booking: HandsBookResult) -> ActionOutcome { booking == .booked ? .done : .notSent }

    /// An errand (weather, places, Wikipedia): it answered, or iOS or the service refused.
    static func of(_ errand: HandsErrandResult) -> ActionOutcome { errand.failed ? .notSent : .done }

    /// One write to their home: read back as set, refused by iOS, or no answer in time (it may have happened).
    static func of(_ write: HomeWriteStatus) -> ActionOutcome {
        switch write {
        case .verified: .done
        case .writeFailed: .notSent
        case .writeUnconfirmed: .unknown
        }
    }

    /// A home turn: an unconfirmed write anywhere makes it `unknown`; any failed one (and none unknown) `not sent`.
    static func of(_ home: HomeTurnResult) -> ActionOutcome? {
        switch home.outcome {
        case .read, .verified: return .done
        case .asked: return .pending
        case .refused: return .notSent
        case .nothing: return nil
        case .failed:
            return home.reports.contains { $0.status == .writeUnconfirmed } ? .unknown : .notSent
        }
    }

    /// A message the iPhone sent for the Watch (reply_result).
    static func of(_ reply: ReplyResult) -> ActionOutcome { reply.success ? .done : .notSent }

    /// The acked link stopped trying (watch-link step 1).
    static func of(_ gaveUp: LinkGiveUp) -> ActionOutcome { gaveUp == .unknown ? .unknown : .notSent }
}

public extension TwoPartOutcome {
    /// An approval decision or a job stop (action_result): did it land, and did the approved tool run.
    static func of(_ result: ActionResult) -> TwoPartOutcome {
        if result.ok { return TwoPartOutcome(agreed: .done, saved: .done) }
        if result.error == "tool_failed" { return TwoPartOutcome(agreed: .done, saved: .notSent) }
        if result.alreadyHandled { return TwoPartOutcome(agreed: .done, saved: .unknown) }  // someone else decided it
        return TwoPartOutcome(agreed: .notSent, saved: .notSent)
    }
}

// MARK: - the Watch's words for its actions

/// What the Watch shows after an approval decision or a job stop: one line per outcome, the two results apart.
public enum ActionNote {
    public static let unsure = "I'm not sure it went through - check iPhone"

    /// The iPhone's answer (action_result).
    public static func after(_ r: ActionResult) -> String {
        if r.error == ApprovalSeal.cardChanged { return ApprovalSeal.changedNote }
        if r.error == ApprovalSeal.uncheckedError { return ApprovalSeal.uncheckedNote }
        let two = TwoPartOutcome.of(r)
        switch (two.agreed, two.saved) {
        case (.done, .done): return r.result.isEmpty ? "Done" : r.result
        case (.done, .notSent): return "Approved, but it didn't run - \(r.error)"
        case (.done, _): return "Already handled"
        default: return "Didn't go through - \(r.error)"
        }
    }

    /// The acked link gave up on the request (watch-link step 1): never "done", and "not sure" when it may have arrived.
    public static func gaveUp(_ why: LinkGiveUp, stopping: Bool = false) -> String {
        if why == .unknown { return unsure }
        return stopping ? "iPhone not reachable - not stopped" : "iPhone not reachable - decision not sent"
    }

    /// The outcome each note stands for (for the tests: the words must fit it).
    public static func outcome(of r: ActionResult) -> ActionOutcome {
        let two = TwoPartOutcome.of(r)
        return two.agreed == .done && two.saved == .done ? .done : (two.agreed == .done ? two.saved : .notSent)
    }
}
