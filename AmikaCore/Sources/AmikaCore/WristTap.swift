import Foundation

// She taps your wrist (docs/briefs/watch-alive.md step 2, D-27810). What she says first is booked on the iPhone as one
// notification (category SpeaksFirstPlan.categoryIdentifier), after the one proactive gate and its daily budget
// (ProactiveGate, D-27809): nothing here books, counts or adds a line. iOS hands that notification to the Watch when
// the iPhone is locked or away, with the haptic its interruption level asks for; the Watch draws it as her face and
// her line (WristTapView), and one tap starts a voice turn, whose words go to the iPhone over watch-link's acked
// messages like any Talk.
//
// R-2200: the check-in after a flagged turn is the fixed SpeaksFirstCheckIn line, never one her model wrote. The Watch
// shows only that line (or the locked-screen placeholder, when they keep her words off it), and her calm idle face.

public enum WristTap {
    /// The Watch's action on her line: talk to her (opens the app listening).
    public static let talkAction = "amika.first.talk"
    public static let talkTitle = "Talk"

    public enum Route: Sendable, Equatable {
        /// Open the Watch app and start listening.
        case talk
        /// Not hers to route (another category, or dismissed).
        case none
    }

    /// What a response to a notification does on the Watch: a tap on her line, or its Talk button, starts a turn.
    public static func route(category: String, action: String) -> Route {
        guard category == SpeaksFirstPlan.categoryIdentifier else { return .none }
        return action == talkAction || action == SystemNotificationAction.tap ? .talk : .none
    }

    /// What the Watch draws for her line.
    public struct Card: Sendable, Equatable {
        /// Her face: waiting for you (a raised hand, a small bob), or her calm idle for the check-in.
        public var state: PetState
        public var line: String
        /// The check-in after a flagged turn: her face in care (still and soft, AliveConditions.care), whatever the
        /// app's own care reading is when the notification shows.
        public var care: Bool = false
    }

    /// The card for a notification's body and its `kind` (SpeaksFirstKind's raw value, in userInfo["kind"]).
    public static func card(body: String, kind: String?) -> Card {
        let words = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == SpeaksFirstKind.checkIn.rawValue {
            // R-2200: the fixed words only, whatever arrived; the placeholder when their words are kept off.
            let line = words == LockScreenWords.hiddenBody ? words : SpeaksFirstCheckIn.text
            return Card(state: .idle, line: line, care: true)
        }
        return Card(state: .waitingForYou, line: words.isEmpty ? LockScreenWords.hiddenBody : words)
    }
}
