// Where the Watch keeps the next events the iPhone sent (calendar_push, docs/CONTEXT.md) for the next-event
// complication. Titles and times only, no locations. The same App Group defaults as Amika Pet (PetStore).
import Foundation
import WidgetKit
import AmikaCore

enum DayStore {
    static let eventsKey = "amika.day.events"
    static let complicationKind = "AmikaNextEventComplication"

    /// The newest push wins: an older one arriving late (transferUserInfo queues) is ignored.
    static func write(_ push: CalendarPush) {
        let defaults = PetStore.shared ?? .standard
        let stamp = defaults.double(forKey: eventsKey + ".at")
        guard push.timestamp >= stamp else { return }
        defaults.set(try? JSONEncoder().encode(push.events), forKey: eventsKey)
        defaults.set(push.timestamp, forKey: eventsKey + ".at")
        WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
    }

    static func read() -> [CalendarEvent] {
        let defaults = PetStore.shared ?? .standard
        guard let data = defaults.data(forKey: eventsKey) else { return [] }
        return (try? JSONDecoder().decode([CalendarEvent].self, from: data)) ?? []
    }

    /// Delete All on the device: forget the events and redraw the complication without them.
    static func clear() {
        for defaults in [PetStore.shared, .standard].compactMap({ $0 }) {
            defaults.removeObject(forKey: eventsKey)
            defaults.removeObject(forKey: eventsKey + ".at")
        }
        WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
    }
}
