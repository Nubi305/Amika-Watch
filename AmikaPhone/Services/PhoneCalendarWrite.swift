// docs/briefs/errands.md step 1: her writes to their calendar. AmikaCore HandsCalendarAdd and HandsCalendarChange
// decide everything (the closed grammar, the read-back, their yes, the crisis vet); this only saves what iOS is given.
// She adds a one-off event to the default calendar for new events, and moves or takes off one event (never a series)
// that is still exactly as she read it back. An event with other people on it is left alone: saving it would write to
// them, and she never sends without their Send.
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
        let saved = await OffMain.read(within: AwaitBound.personalRead) { [refusal = HandsRefusal.current] in self.save(draft, noting: refusal) }
        switch saved {
        case true?: return nil
        case false?: return HandsCalendarAdd.notSaved
        case nil: return HandsCalendarAdd.unconfirmed
        }
    }

    /// her-skills: moves or takes off the one event she read back; nil when iOS did it, else her line for why not.
    func change(_ change: CalendarChange) async -> String? {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return HandsCalendarChange.notAllowed }
        guard let failed = await OffMain.read(within: AwaitBound.personalRead, { self.make(change) }) else {
            return HandsCalendarChange.unconfirmed
        }
        return failed.line
    }

    private struct Made: Sendable { let line: String? }

    private func make(_ change: CalendarChange) -> Made {
        let was = change.event
        let predicate = store.predicateForEvents(withStart: was.start.addingTimeInterval(-1), end: was.ends.addingTimeInterval(1), calendars: nil)
        let same = store.events(matching: predicate).filter { event in
            event.status != .canceled && CalendarEvent(title: event.title ?? "", start: event.startDate, end: event.endDate,
                                                       location: event.location, isAllDay: event.isAllDay) == was
        }
        // None, or two alike (the same event in two calendars): she can't be sure which one they said yes to.
        guard same.count == 1, let event = same.first else { return Made(line: HandsCalendarChange.gone) }
        guard event.calendar?.allowsContentModifications == true else { return Made(line: HandsCalendarChange.readOnly) }
        guard !event.hasAttendees else { return Made(line: HandsCalendarChange.othersOnIt) }
        if let to = change.to, let end = change.toEnd {
            event.startDate = to
            event.endDate = end
            return Made(line: (try? store.save(event, span: .thisEvent, commit: true)) != nil ? nil : HandsCalendarChange.notSaved)
        }
        return Made(line: (try? store.remove(event, span: .thisEvent, commit: true)) != nil ? nil : HandsCalendarChange.notSaved)
    }

    /// `refusal`: the checkup's, told what the system answered (a queue's thread has no task-local of its own).
    private func save(_ draft: CalendarDraft, noting refusal: HandsRefusal?) -> Bool {
        guard let calendar = store.defaultCalendarForNewEvents else {
            refusal?.note(HandsFailure.noCalendar)
            return false
        }
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        event.startDate = draft.start
        event.endDate = draft.end
        event.calendar = calendar
        do {
            try store.save(event, span: .thisEvent, commit: true)
            return true
        } catch {
            refusal?.note(error)
            return false
        }
    }
}
