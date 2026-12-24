// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// Whether she may read their calendar: the one place that asks iOS. In the process that asked, EventKit's own status
// can go on reading "never asked" after a real answer (Compile 51562499848 after "Don't Allow", 51585095433 after
// "Allow Full Access"; the next launch reads it right). So the answer iOS gave the question is kept and stands for that
// status alone: any other status is iOS's own word and wins, a change made later in Settings too.
//
// Not measured: whether a real iPhone does the same.
import EventKit
import Foundation

enum PhoneCalendarAccess {
    private final class Told: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: Bool?
        var answer: Bool? {
            get { lock.withLock { kept } }
            set { lock.withLock { kept = newValue } }
        }
    }

    private static let told = Told()

    static var status: EKAuthorizationStatus {
        let now = EKEventStore.authorizationStatus(for: .event)
        guard now == .notDetermined, let answer = told.answer else { return now }
        return answer ? .fullAccess : .denied
    }

    /// What iOS answered its own question; false for nil. An error (nil) is no answer: nothing is kept, and it can be
    /// asked again.
    static func heard(_ granted: Bool?) -> Bool {
        if let granted { told.answer = granted }
        return granted ?? false
    }
}
