import Foundation

// Habits on the Watch (round 3, research idea #8): three additive message types, as needs-you's are. An older build on
// either side decodes them as `.unknown(type:)` and ignores them. The Watch shows each habit's name, today's Done, the
// streak and the week, and sends a Done back; the iPhone keeps the habits and answers with the list again.

/// One habit as the Watch gets it.
public struct HabitWristItem: Sendable, Equatable {
    public var id: String
    public var name: String
    public var time: String
    public var doneToday: Bool
    public var streak: Int
    /// The last seven days, oldest first, today last.
    public var week: [Bool]

    public init(_ p: HabitProgress) {
        (id, name, time, doneToday, streak, week) = (p.id, p.name, p.time, p.doneToday, p.streak, p.week)
    }

    public var progress: HabitProgress {
        HabitProgress(id: id, name: name, time: time, doneToday: doneToday, streak: streak, week: week)
    }

    var fields: [String: Any] {
        ["id": id, "name": name, "time": time, "done_today": doneToday, "streak": streak, "week": week.map { $0 ? 1 : 0 }]
    }

    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, !id.isEmpty, let name = d["name"] as? String else { return nil }
        let week = (d["week"] as? [Any] ?? []).map { (($0 as? NSNumber)?.intValue ?? 0) != 0 }
        self.init(HabitProgress(id: id, name: name, time: d["time"] as? String ?? "",
                                doneToday: (d["done_today"] as? NSNumber)?.boolValue ?? false,
                                streak: (d["streak"] as? NSNumber)?.intValue ?? 0,
                                week: week.count == 7 ? week : Array(repeating: false, count: 7)))
    }
}

public enum HabitsMessage: Sendable, Equatable {
    /// Watch -> iPhone: send the list.
    case request(id: String, timestamp: TimeInterval)
    /// iPhone -> Watch: the list.
    case push(id: String, timestamp: TimeInterval, items: [HabitWristItem])
    /// Watch -> iPhone: Done on the wrist, for the day of `timestamp` on the iPhone's clock.
    case done(id: String, timestamp: TimeInterval, habit: String)

    public static let types: Set<String> = ["habits_request", "habits_push", "habit_done"]

    public var type: String {
        switch self {
        case .request: "habits_request"
        case .push: "habits_push"
        case .done: "habit_done"
        }
    }

    var fields: [String: Any] {
        switch self {
        case .request(let id, let ts): ["id": id, "timestamp": ts]
        case .push(let id, let ts, let items): ["id": id, "timestamp": ts, "items": items.map(\.fields)]
        case .done(let id, let ts, let habit): ["id": id, "timestamp": ts, "habit": habit]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        guard let id = d["id"] as? String, !id.isEmpty else { return nil }
        let ts = (d["timestamp"] as? NSNumber)?.doubleValue ?? 0
        switch type {
        case "habits_request": self = .request(id: id, timestamp: ts)
        case "habits_push": self = .push(id: id, timestamp: ts, items: (d["items"] as? [[String: Any]] ?? []).compactMap(HabitWristItem.init))
        case "habit_done":
            guard let habit = d["habit"] as? String, !habit.isEmpty else { return nil }
            self = .done(id: id, timestamp: ts, habit: habit)
        default: return nil
        }
    }
}

/// A habit's check-in carries this category, so its notification (and the Watch's mirror of it) offers Done.
public enum HabitNotification {
    public static let category = "amika-habit"
    public static let doneAction = "amika-habit.done"
    public static let habitKey = "habit_id"
}
