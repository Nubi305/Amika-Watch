// everywhere steps 2 and 4: where the apps leave her surfaces' snapshot (AmikaCore SurfaceSnapshot) for the widgets
// and the Watch face, in the App Group's defaults (PetStore.shared). Without the group nothing is shared: the
// extensions read nil and draw her glow and nothing of theirs (D-606), and no Done button is offered.
import Foundation
import WidgetKit
import AmikaCore

enum SurfaceStore {
    /// The Lock Screen and StandBy widget's kind, and the Watch face's.
    static let widgetKind = "AmikaSurfaceWidget"
    static let complicationKind = "AmikaSurfaceComplication"

    /// True when this bundle has the group's defaults (the extension may still be signed without the group: then
    /// iOS hands it a store the app never writes, and `read` finds nothing).
    static var shared: Bool { PetStore.shared != nil }

    static func write(_ snapshot: SurfaceSnapshot) {
        guard let defaults = PetStore.shared else { return }
        // unchanged but for its time stamp: no write, no reload spent (review-57 round 5)
        if let stored = read(), stored.showsTheSame(as: snapshot) { return }
        defaults.set(snapshot.encoded(), forKey: SurfaceSnapshot.key)
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
    }

    static func read() -> SurfaceSnapshot? {
        SurfaceSnapshot.decode(PetStore.shared?.data(forKey: SurfaceSnapshot.key))
    }

    /// Done from a widget: queued for the app, and off the snapshot at once.
    static func markDone(_ id: String) {
        guard let defaults = PetStore.shared else { return }
        var queue = doneQueue(defaults)
        queue.add(id)
        defaults.set(try? JSONEncoder().encode(queue), forKey: SurfaceDoneQueue.key)
        if let snapshot = read() { defaults.set(snapshot.without(id).encoded(), forKey: SurfaceSnapshot.key) }
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
    }

    /// The app takes what was marked Done on a widget, emptying the queue.
    static func takeDone() -> [String] {
        guard let defaults = PetStore.shared else { return [] }
        var queue = doneQueue(defaults)
        let ids = queue.drain()
        defaults.removeObject(forKey: SurfaceDoneQueue.key)
        return ids
    }

    private static func doneQueue(_ defaults: UserDefaults) -> SurfaceDoneQueue {
        defaults.data(forKey: SurfaceDoneQueue.key).flatMap { try? JSONDecoder().decode(SurfaceDoneQueue.self, from: $0) }
            ?? SurfaceDoneQueue()
    }

    /// Delete All: every surface forgets her and their day and redraws with nothing of theirs.
    static func clear() {
        for defaults in [PetStore.shared, .standard].compactMap({ $0 }) {
            defaults.removeObject(forKey: SurfaceSnapshot.key)
            defaults.removeObject(forKey: SurfaceDoneQueue.key)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
    }
}
