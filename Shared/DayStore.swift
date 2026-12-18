// Where the Watch keeps the next events the iPhone sent (calendar_push, docs/CONTEXT.md) for the next-event
// complication. Titles and times only, no locations. The same App Group defaults as Amika Pet (PetStore).
import Foundation
import WidgetKit
import AmikaCore

enum DayStore {
    static let eventsKey = DayContextKeys.events
    static let complicationKind = "AmikaNextEventComplication"

    /// The newest push wins: an older one arriving late (transferUserInfo queues) is ignored, and so is one made
    /// before the Delete All this Watch last carried out (CalendarPush.isAccepted). Called by the Watch app only:
    /// the wipe's time is in its own defaults (WatchViewModel.handle), not in the App Group.
    static func write(_ push: CalendarPush) {
        let defaults = PetStore.shared ?? .standard
        let stamp = defaults.double(forKey: DayContextKeys.eventsAt)
        let wipedAt = UserDefaults.standard.object(forKey: DeleteAll.handledAtKey) as? TimeInterval
        guard push.isAccepted(storedAt: stamp, wipedAt: wipedAt) else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys  // the same events give the same bytes
        let data = try? encoder.encode(push.events)
        let changed = data != defaults.data(forKey: eventsKey)
        defaults.set(data, forKey: eventsKey)
        defaults.set(push.timestamp, forKey: DayContextKeys.eventsAt)
        // The same events again (the iPhone re-sends on every calendar notice): no reload, which spends the Watch's
        // daily reload budget (swiftui-pro round 3, A14). The hourly timeline still moves on its own.
        if changed { WidgetCenter.shared.reloadTimelines(ofKind: complicationKind) }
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
            defaults.removeObject(forKey: DayContextKeys.eventsAt)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
    }
}
