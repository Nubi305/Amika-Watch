import Foundation

// routines, review-66's re-check (MUST A and SHOULD 1): one pass over the routine alarms, with the phone's part passed in,
// so what is booked, cancelled, kept to try again and said is tested on Linux (RoutineAlarmPassTests). PhoneRoutines gives
// it AlarmKit and the notifications.

/// What booking one routine alarm came to.
public enum RoutineAlarmTook: Sendable, Equatable {
    case alarm
    /// No room for more alarms on this phone.
    case capped
    /// Alarms are off for Amika, or the phone refused.
    case refused
    /// No answer in time: it may be set or not.
    case noAnswer
}

/// How a routine's alarms came out on a pass.
public enum RoutineAlarmOutcome: Sendable, Equatable { case booked, notification, refused }

@MainActor
public struct RoutineAlarmPhone {
    public var schedule: @MainActor (RoutineAlarmSpec, String) async -> RoutineAlarmTook
    /// A notification in an alarm's place, or the word with the last one; true once booked.
    public var notify: @MainActor (RoutineAlarmSpec, String) async -> Bool
    /// True only when it is gone.
    public var cancel: @MainActor (RoutineAlarmBooked) -> Bool
    /// Delete All has begun: nothing more is booked.
    public var deleting: @MainActor () -> Bool
    /// One booked while Delete All ran, which the phone would not cancel.
    public var stray: @MainActor (RoutineAlarmBooked) -> Void
    public var newId: () -> String

    public init(schedule: @escaping @MainActor (RoutineAlarmSpec, String) async -> RoutineAlarmTook,
                notify: @escaping @MainActor (RoutineAlarmSpec, String) async -> Bool,
                cancel: @escaping @MainActor (RoutineAlarmBooked) -> Bool, deleting: @escaping @MainActor () -> Bool,
                stray: @escaping @MainActor (RoutineAlarmBooked) -> Void, newId: @escaping () -> String = { UUID().uuidString }) {
        (self.schedule, self.notify, self.cancel, self.deleting) = (schedule, notify, cancel, deleting)
        (self.stray, self.newId) = (stray, newId)
    }
}

@MainActor
public enum RoutineAlarmPass {
    /// Cancels what is no longer wanted, books what is missing, then cancels what the new bookings replace. The book is read
    /// and written around every wait: a turn may change it meanwhile. Per routine, how its alarms came out (absent: nothing
    /// to book).
    public static func run(read: () -> RoutineBook, write: (RoutineBook) -> Void, now: Date, calendar: Calendar,
                           phone: RoutineAlarmPhone) async -> [String: RoutineAlarmOutcome] {
        var outcomes: [String: RoutineAlarmOutcome] = [:]
        for spec in letGo(read: read, write: write, now: now, calendar: calendar, phone: phone) {
            guard !phone.deleting() else { return outcomes }
            var (way, id, unsure, capped) = await book(spec, phone: phone)
            if capped, !phone.deleting() {
                // no room, and its own once-only alarms take some up: the furthest makes room for the weekly one
                var b = read()
                if let out = b.makeRoom(for: spec) {
                    let gone = phone.cancel(out)
                    if gone { b.alarmGone(out.id) }
                    write(b)
                    if gone {
                        let again = await book(spec, phone: phone)
                        if again.way == .alarm {
                            if let way { _ = phone.cancel(RoutineAlarmBooked(id: id, spec: spec, way: way)) }
                            (way, id, unsure, capped) = again
                        }
                    }
                }
            }
            if phone.deleting() {
                let made = RoutineAlarmBooked(id: id, spec: spec, way: way ?? .alarm)
                if way != nil || unsure, !phone.cancel(made) { phone.stray(made) }
                return outcomes
            }
            var after = read()
            if let way {
                after.alarmBooked(spec, id: id, way: way)
                if !spec.isLastWord, outcomes[spec.routineId] != .refused, outcomes[spec.routineId] == nil || way == .notification {
                    outcomes[spec.routineId] = way == .alarm ? .booked : .notification
                }
            } else {
                if unsure { after.alarmUnsure(spec, id: id) }
                after.alarmFailed(spec)
                if !spec.isLastWord { outcomes[spec.routineId] = .refused }
            }
            write(after)
        }
        guard !phone.deleting() else { return outcomes }
        _ = letGo(read: read, write: write, now: now, calendar: calendar, phone: phone)
        return outcomes
    }

    /// Asks the phone to cancel everything no longer wanted; what it refuses stays in the book. What there is to book.
    static func letGo(read: () -> RoutineBook, write: (RoutineBook) -> Void, now: Date, calendar: Calendar,
                      phone: RoutineAlarmPhone) -> [RoutineAlarmSpec] {
        var b = read()
        let plan = b.planAlarms(now: now, calendar: calendar)
        write(b)  // before the phone is asked: ended halfway, the next pass still knows them
        for old in plan.withdraw where phone.cancel(old) { b.alarmGone(old.id) }
        write(b)
        return plan.book
    }

    private static func book(_ spec: RoutineAlarmSpec, phone: RoutineAlarmPhone) async -> (way: RoutineAlarmWay?, id: String, unsure: Bool, capped: Bool) {
        let id = phone.newId()
        if spec.isLastWord { return (await phone.notify(spec, id) ? .notification : nil, id, false, false) }
        switch await phone.schedule(spec, id) {
        case .alarm: return (.alarm, id, false, false)
        case .capped: return (await phone.notify(spec, id) ? .notification : nil, id, false, true)
        case .refused: return (nil, id, false, false)
        case .noAnswer: return (nil, id, true, false)
        }
    }
}
