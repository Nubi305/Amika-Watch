// A firm reminder's Lock Screen countdown (research idea #3, from Open Habit's idea, MIT, rebuilt here; R-017), shared
// by the iPhone app (which starts and ends it, PhoneReminderCountdown) and the AmikaWidgets extension (which draws it).
// Done and Snooze on it are interactive App Intents. Each tap is saved to the App Group first (AmikaCore ReminderTapLog),
// then the app answers it through her needs-you list; a Done is never rolled back. Local updates only (D-005).
#if os(iOS)
import ActivityKit
import AppIntents
import Foundation
import AmikaCore

struct ReminderCountdownAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var fireAt: Date
        var done: Bool = false
    }
    var bookingId: String
    var text: String
}

/// The taps, in the App Group's defaults (the app and the extension both read it).
enum ReminderTapStore {
    static var defaults: UserDefaults { PetStore.shared ?? .standard }

    static func record(_ tap: ReminderTap) {
        var log = ReminderTapLog.read(defaults.data(forKey: ReminderTapLog.storageKey))
        log.record(tap)
        defaults.set(log.encoded, forKey: ReminderTapLog.storageKey)
    }

    static func drain(now: Date) -> [ReminderTap] {
        var log = ReminderTapLog.read(defaults.data(forKey: ReminderTapLog.storageKey))
        let taps = log.drain(now: now)
        defaults.set(log.encoded, forKey: ReminderTapLog.storageKey)
        return taps
    }

    static func isDone(_ bookingId: String) -> Bool {
        ReminderTapLog.read(defaults.data(forKey: ReminderTapLog.storageKey)).isDone(bookingId)
    }

    static func wipe() { defaults.removeObject(forKey: ReminderTapLog.storageKey) }

    /// Set by the app at launch: answers the waiting taps. Nil in the extension, where the taps wait for the app.
    @MainActor static var answer: (@MainActor () async -> Void)?
}

struct ReminderDoneIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Mark the reminder done"
    static let isDiscoverable = false

    @Parameter(title: "Reminder") var bookingId: String

    init() {}
    init(bookingId: String) { self.bookingId = bookingId }

    func perform() async throws -> some IntentResult {
        ReminderTapStore.record(ReminderTap(bookingId: bookingId, action: .done, at: Date()))  // saved first
        await ReminderTapStore.answer?()
        return .result()
    }
}

struct ReminderSnoozeIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Snooze the reminder 10 minutes"
    static let isDiscoverable = false

    @Parameter(title: "Reminder") var bookingId: String

    init() {}
    init(bookingId: String) { self.bookingId = bookingId }

    func perform() async throws -> some IntentResult {
        ReminderTapStore.record(ReminderTap(bookingId: bookingId, action: .snooze, at: Date()))  // saved first
        await ReminderTapStore.answer?()
        return .result()
    }
}
#endif
