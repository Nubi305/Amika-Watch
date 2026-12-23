import Foundation

// her-morning step 5 (docs/briefs/her-morning.md): per Focus, how much she speaks first, set by the person in iOS's
// Focus settings (AmikaPhone/Intents/HerFocusFilter.swift). Her lines are booked ahead, so a Focus is not known when
// they are: each is booked with its kind's `criteria`, and iOS holds back those the Focus's `held` list names when they
// ring. The fixed check-in (R-2200) carries none, and neither do the reminders, timers and alarms the person set:
// nothing here can hold them.
// Not measured on a device: iOS holding a line back, and whether it stays in Notification Centre.
public enum FocusVoice: String, Codable, Sendable, CaseIterable {
    /// Everything, as with no Focus.
    case all
    /// Only what they asked her for: her follow-ups on request, habits they track, and when to leave.
    case remindersOnly
    /// Nothing she starts.
    case nothing

    /// The level of the Focus that is on, kept for what iOS's notification filter does not reach (LockVisit).
    public static let key = "amika.focus.voice"

    /// Whether a line of `kind` may reach them in this Focus. The check-in always may.
    public func allows(_ kind: ProactiveKind) -> Bool {
        switch kind {
        case .checkIn: true
        case .asked, .herNoteAsked, .habit, .leave, .routine: self != .nothing
        case .morning, .followUp, .howItWent, .recap, .birthday, .herNote, .visit, .bedtime, .routineAsk: self == .all
        }
    }

    /// What a line of `kind` is booked with (UNNotificationContent.filterCriteria); nil for the check-in: never held.
    public static func criteria(_ kind: ProactiveKind) -> String? { kind == .checkIn ? nil : "amika.first." + kind.rawValue }

    /// The criteria this Focus holds back. Named, never the ones it lets through: a notification with no criteria, or one
    /// from another build, still reaches them.
    public var held: [String] { ProactiveKind.allCases.filter { !allows($0) }.compactMap(Self.criteria) }
}
