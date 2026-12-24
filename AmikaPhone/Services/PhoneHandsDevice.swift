// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// "Her hands, proven on this phone": the iPhone's side of AmikaCore HandsCheck. Each thing she can do is done with a
// made-up item by the code her hands use, read back from the system's own store (AlarmKit's list, the pending
// notifications, EventKit, CLMonitor, MapKit's answer, Contacts, the message sheet), and taken back. It runs only when
// the person taps Run or Test Her Hands, asks iOS for no permission, and touches nothing that is not a HandsItem.
//
// What leaves the iPhone: the place rows ask Apple Maps for "coffee" near a reduced-accuracy position, as her places
// errand does. A synced calendar or contact list syncs the made-up item, and its removal, like any other.
//
// Not measured: any row on a real iPhone.
import AmikaCore
import Contacts
import CoreLocation
import EventKit
import Foundation
import MessageUI
import UserNotifications

/// What a UI test makes up: `-AmikaHandsStates notifications=refused,alarms=notAsked`, `-AmikaHandsNoAlarmKit`, and
/// `-AmikaHandsToolsOn` (her own switches on, so a row stops at iOS's permissions alone). Read only when the app was
/// launched by a UI test, so the person's rows are always the iPhone's own.
enum PhoneHandsSeam {
    private static var arguments: [String] {
        let all = ProcessInfo.processInfo.arguments
        return all.contains { $0.hasPrefix("-AmikaUITest") } ? all : []
    }

    static var noAlarmKit: Bool { arguments.contains("-AmikaHandsNoAlarmKit") }

    static var toolsOn: Bool { arguments.contains("-AmikaHandsToolsOn") }

    static var states: [HandsPermission: HandsPermissionState] {
        let all = arguments
        guard let at = all.firstIndex(of: "-AmikaHandsStates"), at + 1 < all.count else { return [:] }
        var out: [HandsPermission: HandsPermissionState] = [:]
        for pair in all[at + 1].split(separator: ",") {
            let parts = pair.split(separator: "=").map(String.init)
            if parts.count == 2, let p = HandsPermission(rawValue: parts[0]), let s = HandsPermissionState(rawValue: parts[1]) { out[p] = s }
        }
        return out
    }
}

@MainActor
final class PhoneHandsDevice: HandsDevice {
    static let shared = PhoneHandsDevice()
    /// Set before the first made-up item, cleared once every store was read and holds none.
    private static let runningKey = "amika.checkup.madeUpItems"
    /// Made-up items may be in the stores now.
    static var testing: Bool { UserDefaults.standard.bool(forKey: runningKey) }

    /// What Maps answered for each place row: its own store of nothing, so the answer is the read-back.
    private var answers: [HandsAbility: HandsSeen] = [:]
    private var locator: LocationOnce?
    private static var launchSweep: Task<Void, Never>?

    /// At launch: what a run left when iOS or the person ended the app inside it.
    static func sweepKilledRun() {
        guard testing else { return }
        launchSweep = Task {
            await shared.takeAllBack()
            _ = try? await shared.leftovers()
        }
    }

    // MARK: how each permission stands

    func table() async -> HandsTable { await Self.current() }

    /// How everything her hands need stands on this iPhone now. Asks for nothing.
    static func current() async -> HandsTable {
        let notifications = await Deadline.value(within: AwaitBound.settings) { () async -> UNAuthorizationStatus? in
            await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
        let services = await OffMain.read(within: AwaitBound.settings) { CLLocationManager.locationServicesEnabled() } ?? true
        let location = CLLocationManager()
        let precise = location.accuracyAuthorization == .fullAccuracy
        var states: [HandsPermission: HandsPermissionState] = [
            .notifications: notifications.map(state) ?? .unknown,
            .alarms: PhoneHandsAlarms.state,
            .calendars: calendars(EKEventStore.authorizationStatus(for: .event)),
            .contacts: contacts(CNContactStore.authorizationStatus(for: .contacts)),
        ]
        switch location.authorizationStatus {
        case .notDetermined: (states[.location], states[.locationAlways]) = (.notAsked, .notAsked)
        case .denied: (states[.location], states[.locationAlways]) = (.refused, .refused)
        case .restricted: (states[.location], states[.locationAlways]) = (.restricted, .restricted)
        case .authorizedWhenInUse: (states[.location], states[.locationAlways]) = (.allowed, .whileUsing)
        case .authorizedAlways: (states[.location], states[.locationAlways]) = (.allowed, precise ? .allowed : .approximate)
        @unknown default: break  // no answer she knows: "iOS did not answer"
        }
        for p in refusedNow where states[p] == .notAsked { states[p] = .refused }
        states.merge(PhoneHandsSeam.states) { _, made in made }
        var policy = PhoneSoul.policy()
        if PhoneHandsSeam.toolsOn { for tool in AgentPolicy.tools { policy.set(tool.id, AgentPolicy.on) } }
        return HandsTable(states: states, policy: policy,
                          calendarSwitch: PhoneHandsSeam.toolsOn || PhoneIntentDoor.model?.settings.calendarContext == true, locationServices: services,
                          alarmKit: PhoneHandsAlarms.available != nil, canText: MFMessageComposeViewController.canSendText())
    }

    private static func state(_ status: UNAuthorizationStatus) -> HandsPermissionState {
        switch status {
        case .authorized, .provisional, .ephemeral: .allowed
        case .denied: .refused
        case .notDetermined: .notAsked
        @unknown default: .unknown
        }
    }

    private static func calendars(_ status: EKAuthorizationStatus) -> HandsPermissionState {
        switch status {
        case .fullAccess: .allowed
        case .writeOnly: .addOnly
        case .denied: .refused
        case .restricted: .restricted
        case .notDetermined: .notAsked
        default: .unknown
        }
    }

    private static func contacts(_ status: CNAuthorizationStatus) -> HandsPermissionState {
        switch status {
        case .authorized: .allowed
        case .limited: .limited
        case .denied: .refused
        case .restricted: .restricted
        case .notDetermined: .notAsked
        @unknown default: .unknown
        }
    }

    /// What iOS refused when a line asked, since launch: after a real "Don't Allow" the calendar's own status still read
    /// "never asked" in this process (Compile 51562499848), and the line stayed at "Tap to allow".
    private static var refusedNow: Set<HandsPermission> = []

    /// One tap on a permission's line: iOS's own question while it was never asked. True: iOS had one to show, or it is
    /// allowed now; false: only the Settings app can change it.
    static func ask(_ permission: HandsPermission, from state: HandsPermissionState) async -> Bool {
        switch permission {
        case .notifications: _ = await PhonePermissions.ask(.notifications)
        case .alarms: await PhoneHandsAlarms.ask()
        case .location: _ = await PhonePermissions.ask(.location)
        case .locationAlways:
            let access = PhonePlaceAccess()
            let now = await access.requestAlways()
            // iOS shows its "Change to Always" once, ever, and may show none with an approximate location (Compile
            // 51538682094): when nothing came up and it is not Always, Settings is the place
            return state != .whileUsing || access.promptShown || now == .always
        case .calendars: if await PhonePermissions.ask(.calendars) == .refused { refusedNow.insert(.calendars) }
        case .contacts: if await PhonePermissions.ask(.contacts) == .refused { refusedNow.insert(.contacts) }
        case .reminders: break
        }
        return true
    }

    // MARK: one made-up item

    func perform(_ item: HandsItem) async throws {
        if item.stays { UserDefaults.standard.set(true, forKey: Self.runningKey) }
        answers[item.ability] = nil
        let refusal = HandsRefusal()
        try await HandsRefusal.$current.withValue(refusal) { try await self.act(item, refusal) }
    }

    private func act(_ item: HandsItem, _ refusal: HandsRefusal) async throws {
        switch item.ability {
        case .alarm, .timer, .reminder, .urgentReminder:
            guard let booking = item.booking else { throw HandsFailure.notRead }
            switch await PhoneHands.shared.system(booking) {
            case .booked: return
            case .unconfirmed: throw HandsFailure.noAnswer
            case .notAllowed, .refused: throw refusal.failure ?? .refused
            }
        case .calendarEvent, .readToday:
            guard let draft = item.event else { throw HandsFailure.notRead }
            guard let failed = await EventKitCalendarSource().add(draft) else { return }
            throw failed == HandsCalendarAdd.unconfirmed ? HandsFailure.noAnswer : refusal.failure ?? .refused
        case .placeSearch, .driveTime:
            guard let ask = item.place else { throw HandsFailure.notRead }
            switch try await PhonePlaces.answer(ask) {
            case .near(let found):
                guard found.contains(where: { $0.meters <= HandsPlaces.nearMeters }) else { throw HandsFailure.nothingFound }
                answers[item.ability] = HandsSeen()
            case .route(_, let seconds, _, let why):
                guard let seconds, seconds > 0 else { throw why ?? HandsFailure.noRoute }
                answers[item.ability] = HandsSeen()
            }
        case .leaveNudge:
            guard let draft = item.event, let ask = item.place else { throw HandsFailure.notRead }
            let finder = locator ?? LocationOnce()
            locator = finder
            guard let fix = await finder.fix() else { throw HandsFailure.noFix }
            let eta = MapKitLeaveETA(here: CLLocation(latitude: fix.0, longitude: fix.1))
            guard let seconds = await eta.seconds(to: ask.what, arrivingBy: draft.start) else { throw HandsFailure.noRoute }
            let event = CalendarEvent(title: draft.title, start: draft.start, end: draft.end, location: ask.what, isAllDay: false)
            guard var nudge = LeaveTime.nudge(event, eta: seconds, now: Date()) else { throw HandsFailure.noRoute }
            nudge.key = HandsItem.leaveKey
            guard await ReminderBooking.bookWaiting(LeaveTime.notification(nudge, timeZone: .current)) else {
                throw refusal.failure ?? .refused
            }
        case .placeReminder: try await PhonePlaceReminders.shared.checkupWatch()
        case .contact:
            let failed = await OffMain.read(within: AwaitBound.personalRead) { Self.addContact() }
            guard let failed else { throw HandsFailure.noAnswer }
            if let why = failed.why { throw why }
        case .message: try await PhoneCompose.checkupOpen(HandsItem.messageBody)
        }
    }

    func readBack(_ item: HandsItem) async throws -> HandsSeen? {
        switch item.ability {
        case .alarm, .timer, .reminder, .urgentReminder:
            guard let booking = item.booking else { return nil }
            if booking.rings, PhoneHandsAlarms.available != nil {
                return try PhoneHandsAlarms.madeUp().first { $0.id == booking.id }.map { HandsSeen(fireAt: $0.at, ring: .alarmKit) }
            }
            return await pending([booking.notificationId]).first.map { HandsSeen(fireAt: $0.at, ring: booking.rings ? .notification : nil) }
        case .calendarEvent:
            guard let draft = item.event else { return nil }
            return try await events([draft.title]).first.map { HandsSeen(fireAt: $0.start, title: $0.title) }
        case .readToday:
            // by her own read of their day, from a store of its own: only the made-up event is looked at
            guard let draft = item.event else { return nil }
            guard let day = await EventKitCalendarSource().read(from: draft.start.addingTimeInterval(-60), to: draft.end) else {
                throw HandsFailure.noAnswer
            }
            return day.first { $0.title == draft.title }.map { HandsSeen(fireAt: $0.start, title: $0.title) }
        case .placeSearch, .driveTime: return answers[item.ability]
        case .leaveNudge:
            return await pending([ReminderPlan.prefix + "leave-" + HandsItem.leaveKey]).first.map { HandsSeen(fireAt: $0.at) }
        case .placeReminder:
            return try await PhonePlaceReminders.shared.checkupWatched() ? HandsSeen(title: HandsItem.placeId) : nil
        case .contact:
            // her own lookup, as for "what's Sam's number"
            let match: HandsCompose.Match?
            do { match = try await PhoneCompose.lookUp("\(HandsItem.contactGiven) \(HandsItem.contactFamily)") } catch { throw HandsFailure.noAnswer }
            switch match {
            case .one(_, let number)?: return HandsSeen(title: number)
            case .several?, .number?: return HandsSeen()
            case .none?: return nil
            case nil: throw HandsFailure.refused
            }
        case .message: return PhoneCompose.checkupBody().map { HandsSeen(title: $0) }
        }
    }

    func remove(_ item: HandsItem) async throws {
        switch item.ability {
        case .alarm, .timer, .reminder, .urgentReminder:
            if let booking = item.booking { PhoneHands.shared.withdraw(booking) }
        case .calendarEvent, .readToday:
            if let title = item.event?.title { try await removeEvents([title]) }
        case .placeSearch, .driveTime: answers[item.ability] = nil
        case .leaveNudge:
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [ReminderPlan.prefix + "leave-" + HandsItem.leaveKey])
        case .placeReminder: await PhonePlaceReminders.shared.checkupStop()
        case .contact: try await removeContacts()
        case .message: PhoneCompose.checkupClose()
        }
    }

    // MARK: every store at once

    func sweep() async {
        await Self.launchSweep?.value
        await takeAllBack()
    }

    private func takeAllBack() async {
        answers = [:]
        for alarm in (try? PhoneHandsAlarms.madeUp()) ?? [] {
            _ = PhoneHands.shared.withdraw(HandsBooking(id: alarm.id, kind: .alarm, fireAt: 0, text: ""))
        }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: HandsItem.notificationIds)
        center.removeDeliveredNotifications(withIdentifiers: HandsItem.notificationIds)
        try? await removeEvents([HandsItem.title, HandsItem.todayTitle])
        try? await removeContacts()
        if Self.mayWatchPlaces { await PhonePlaceReminders.shared.checkupStop() }
        PhoneCompose.checkupClose()
    }

    /// Counts the made-up items in every store she may read; none left, the mark goes. A store she may not read got
    /// nothing from this run: its rows were blocked.
    func leftovers() async throws -> Int {
        var left = try PhoneHandsAlarms.madeUp().count
        left += await pending(HandsItem.notificationIds).count
        left += await UNUserNotificationCenter.current().deliveredNotifications()
            .filter { HandsItem.notificationIds.contains($0.request.identifier) }.count
        left += try await events([HandsItem.title, HandsItem.todayTitle]).count
        left += try await contactsLeft()
        if Self.mayWatchPlaces, await PhonePlaceReminders.shared.checkupListed() { left += 1 }
        if PhoneCompose.checkupBody() == HandsItem.messageBody { left += 1 }
        if left == 0 { UserDefaults.standard.removeObject(forKey: Self.runningKey) }
        return left
    }

    /// CLMonitor is opened only where she may use it.
    private static var mayWatchPlaces: Bool {
        CLLocationManager().authorizationStatus == .authorizedAlways
            && (PhoneHandsSeam.toolsOn || PhoneSoul.policy().gate("places.remind") != .refuse)
    }

    private struct Pending: Sendable { let id: String; let at: Date? }

    /// The pending notifications with these ids, as iOS lists them.
    private func pending(_ ids: [String]) async -> [Pending] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().filter { ids.contains($0.identifier) }
            .map { Pending(id: $0.identifier, at: ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()) }
    }

    // MARK: the calendar

    private struct Kept: Sendable { let title: String; let start: Date }

    /// The made-up events (these exact titles) a fresh store finds from two days ago to three days from now.
    private nonisolated static func found(_ store: EKEventStore, _ titles: [String]) -> [EKEvent] {
        let now = Date()
        let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-2 * 86_400), end: now.addingTimeInterval(3 * 86_400), calendars: nil)
        return store.events(matching: predicate).filter { titles.contains($0.title ?? "") }
    }

    private func events(_ titles: [String]) async throws -> [Kept] {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
        guard let kept = await OffMain.read(within: AwaitBound.personalRead, {
            Self.found(EKEventStore(), titles).map { Kept(title: $0.title ?? "", start: $0.startDate) }
        }) else { throw HandsFailure.noAnswer }
        return kept
    }

    private func removeEvents(_ titles: [String]) async throws {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        let done = await OffMain.read(within: AwaitBound.personalRead) { () -> Failed in
            let store = EKEventStore()
            do {
                for event in Self.found(store, titles) { try store.remove(event, span: .thisEvent, commit: true) }
                return Failed(why: nil)
            } catch { return Failed(why: HandsFailure(error)) }
        }
        guard let done else { throw HandsFailure.noAnswer }
        if let why = done.why { throw why }
    }

    // MARK: contacts

    private struct Failed: Sendable { let why: HandsFailure? }

    private nonisolated static func addContact() -> Failed {
        let contact = CNMutableContact()
        contact.givenName = HandsItem.contactGiven
        contact.familyName = HandsItem.contactFamily
        contact.phoneNumbers = [CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: HandsItem.contactNumber))]
        let request = CNSaveRequest()
        request.add(contact, toContainerWithIdentifier: nil)
        do {
            try CNContactStore().execute(request)
            return Failed(why: nil)
        } catch { return Failed(why: HandsFailure(error)) }
    }

    /// The made-up contact: its two names and its number, all three, or it is not hers to take away.
    private nonisolated static func madeUp(_ store: CNContactStore) throws -> [CNContact] {
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        return try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: HandsItem.contactGiven), keysToFetch: keys)
            .filter {
                $0.givenName == HandsItem.contactGiven && $0.familyName == HandsItem.contactFamily
                    && $0.phoneNumbers.map(\.value.stringValue) == [HandsItem.contactNumber]
            }
    }

    private static var mayReadContacts: Bool { [.authorized, .limited].contains(CNContactStore.authorizationStatus(for: .contacts)) }

    private func contactsLeft() async throws -> Int {
        guard Self.mayReadContacts else { return 0 }
        guard let count = await OffMain.read(within: AwaitBound.personalRead, { try? Self.madeUp(CNContactStore()).count }), let count else {
            throw HandsFailure.noAnswer
        }
        return count
    }

    private func removeContacts() async throws {
        guard Self.mayReadContacts else { return }
        let done = await OffMain.read(within: AwaitBound.personalRead) { () -> Failed in
            let store = CNContactStore()
            do {
                let request = CNSaveRequest()
                var any = false
                for contact in try Self.madeUp(store) {
                    guard let copy = contact.mutableCopy() as? CNMutableContact else { continue }
                    request.delete(copy)
                    any = true
                }
                if any { try store.execute(request) }
                return Failed(why: nil)
            } catch { return Failed(why: HandsFailure(error)) }
        }
        guard let done else { throw HandsFailure.noAnswer }
        if let why = done.why { throw why }
    }
}
