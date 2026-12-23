// docs/briefs/errands.md step 1: the one write she makes to their calendar. AmikaCore HandsCalendarAdd decides
// everything (the closed grammar, the read-back, their yes, the crisis vet); this only saves the event iOS is given.
// She adds a one-off event to the default calendar for new events; she never deletes or moves one.
//
// Permission: full calendar access, asked on their yes when it was never asked (in context: they just said yes to
// adding it); refused, or restricted: one plain sentence, and nothing is retried.
//
// Checked: the decisions, in AmikaCore HandsCalendarErrandsTests and RouteMirrorTests (Linux). Not measured: the
// event saved on a real iPhone, the permission prompt, a synced calendar.
import EventKit
import Foundation
import AmikaCore

extension EventKitCalendarSource {
    /// Saves the event; nil when iOS saved it, else her line for why not.
    func add(_ draft: CalendarDraft) async -> String? {
        if EKEventStore.authorizationStatus(for: .event) == .notDetermined { _ = await requestAccess() }
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess || status == .writeOnly else { return HandsCalendarAdd.notAllowed }
        // off the main thread (the save is synchronous); no answer in time: it may still be saved, and she says that
        let saved = await OffMain.read(within: AwaitBound.personalRead) { self.save(draft) }
        switch saved {
        case true?: return nil
        case false?: return HandsCalendarAdd.notSaved
        case nil: return HandsCalendarAdd.unconfirmed
        }
    }

    private func save(_ draft: CalendarDraft) -> Bool {
        guard let calendar = store.defaultCalendarForNewEvents else { return false }
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        event.startDate = draft.start
        event.endDate = draft.end
        event.calendar = calendar
        return (try? store.save(event, span: .thisEvent, commit: true)) != nil
    }
}
