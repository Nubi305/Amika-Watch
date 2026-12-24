import Foundation

// "Her hands, proven on this phone": for each thing she can do, do it with a made-up item, read it back from the
// system's own store, take it back, and print one row. A row says "done and read back" only for what the system gave
// back (HandsSeen), never for what a call returned or her own ledger says. The device's side (AlarmKit, the pending
// notifications, EventKit, CLMonitor, MapKit, Contacts, the message sheet) is behind `HandsDevice`; tests use fakes.
//
// Nothing made up may stay: whatever a step's end (done, wrong, timed out, cancelled), its item is taken back and the
// store is read until it is gone; an item iOS confirms after its time ran out is taken back as it lands; and the last
// row counts what the stores still hold, after one more sweep. The checkup never asks for a permission: one that was
// never asked is a row that says so.

/// Where a system error came from. An error's own text never reaches a row: only its known source and its code.
public enum HandsErrorSource: String, Codable, Sendable, CaseIterable {
    case alarmKit = "AlarmKit", calendar = "EventKit", contacts = "Contacts", maps = "MapKit", location = "Core Location",
         notifications = "Notifications", network = "the network", cocoa = "iOS", other = "iOS (unnamed)"

    public init(domain: String) {
        self = switch domain {
        case "EKErrorDomain": .calendar
        case "CNErrorDomain": .contacts
        case "MKErrorDomain": .maps
        case "kCLErrorDomain": .location
        case "UNErrorDomain": .notifications
        case "NSURLErrorDomain": .network
        case "NSCocoaErrorDomain", "NSOSStatusErrorDomain", "NSPOSIXErrorDomain": .cocoa
        case _ where domain.contains("AlarmKit") || domain.contains("AlarmManager"): .alarmKit
        default: .other
        }
    }
}

/// Why an item could not be done or proven: what the system answered.
public enum HandsFailure: Error, Codable, Sendable, Equatable {
    case system(HandsErrorSource, Int)
    /// The call came back with no error, and the store does not have it.
    case notThere
    /// The store has it with another time or title.
    case wrong
    case noAnswer
    /// It could not be taken back.
    case notRemoved
    /// Maps answered with no place.
    case nothingFound
    case noRoute
    /// Every switch is on, and no position came.
    case noFix
    /// No calendar takes new events.
    case noCalendar
    /// The app was not in front, so no sheet could open.
    case notInFront
    /// iOS said it cannot watch the place, with its reason.
    case place(PlaceDiagnostic)
    /// iOS did not take it, and gave no error to name.
    case refused
    /// Her own rules did not take the made-up line (never iOS's doing).
    case notRead

    public init(_ error: any Error) {
        if let own = error as? HandsFailure { self = own; return }
        let e = error as NSError
        self = .system(HandsErrorSource(domain: e.domain), e.code)
    }

    var words: String {
        switch self {
        case .system(let source, let code): "\(source.rawValue) answered error \(code)"
        case .notThere: "iOS took it, and it is not in its list"
        case .wrong: "iOS has it with another time or title"
        case .noAnswer: "iOS did not answer in time"
        case .notRemoved: "the made-up item could not be taken back"
        case .nothingFound: "Maps found no place"
        case .noRoute: "Maps gave no travel time"
        case .noFix: "iOS gave no position"
        case .noCalendar: "no calendar takes new events"
        case .notInFront: "the app was not in front"
        case .place(let why): "iOS is not watching the place (\(why.rawValue))"
        case .refused: "iOS did not take it"
        case .notRead: "her rules did not take the made-up line"
        }
    }
}

/// The system's own error for something her hands tried, noted where it is caught (AlarmKit, a notification, a saved
/// event), so a row can say it. Set around one act of the checkup; nil in her real turns, where it notes nothing.
public final class HandsRefusal: @unchecked Sendable {
    @TaskLocal public static var current: HandsRefusal?
    private let lock = NSLock()
    private var kept: HandsFailure?
    public init() {}
    public func note(_ error: any Error) { lock.withLock { kept = HandsFailure(error) } }
    public var failure: HandsFailure? { lock.withLock { kept } }
}

/// One row: what became of one ability.
public struct HandsProof: Codable, Sendable, Equatable {
    public enum Outcome: Codable, Sendable, Equatable {
        case done
        case blocked([HandsBlock])
        case failed(HandsFailure)
    }

    public var ability: HandsAbility
    public var outcome: Outcome
    /// For what rings: how, as the store it was read from says (blocked or failed: as it would).
    public var ring: HandsRing?
    /// For what rings: AlarmKit's authorization now.
    public var alarms: HandsPermissionState?

    public init(_ ability: HandsAbility, _ outcome: Outcome, ring: HandsRing? = nil, alarms: HandsPermissionState? = nil) {
        (self.ability, self.outcome, self.ring, self.alarms) = (ability, outcome, ring, alarms)
    }

    var verdict: CheckupVerdict {
        switch outcome {
        case .done: .pass
        case .blocked: .blocked
        case .failed(.noAnswer): .timedOut
        case .failed: .fail
        }
    }

    /// The row's words, after the ability's name.
    public var words: String {
        var out = switch outcome {
        case .done: "done and read back"
        case .blocked(let blocks): "blocked: " + blocks.map(\.words).joined(separator: "; ")
        case .failed(let why): "failed: " + why.words
        }
        if let ring { out += " | \(outcome == .done ? "" : "would be: ")\(ring.words)" }
        if let alarms { out += " | AlarmKit permission: \(alarms.asked)" }
        return out
    }
}

/// A made-up item: what is done, and what the store must give back.
public struct HandsItem: Sendable, Equatable {
    public var ability: HandsAbility
    /// The alarm, timer or reminder, as her own rules read it from a made-up line.
    public var booking: HandsBooking?
    public var event: CalendarDraft?
    public var place: PlaceAsk?
    /// When the store must say it is, and what it must be called; nil where the store holds no such thing.
    public var fireAt: Date?
    public var title: String?

    /// It leaves something in a store until it is taken back (a search and a travel time leave nothing).
    public var stays: Bool { ability != .placeSearch && ability != .driveTime }

    /// What the store gave back is this item.
    func matches(_ seen: HandsSeen) -> Bool {
        if let fireAt {
            guard let at = seen.fireAt, abs(at.timeIntervalSince(fireAt)) < 1.5 else { return false }
        }
        if let title, seen.title != title { return false }
        return true
    }

    // Every made-up item carries one of these, so a sweep finds what a killed run left, and nothing of the person's.
    public static let title = "Amika checkup, made up"
    /// The event `readToday` reads back; its own title, so the two rows never read each other's.
    public static let todayTitle = "Amika checkup today, made up"
    public static let contactGiven = "Amikacheckup"
    public static let contactFamily = "Madeup"
    /// A number no one has (555-01xx is kept for fiction).
    public static let contactNumber = "+1 202-555-0143"
    public static let placeId = "amika-checkup-place"
    public static let leaveKey = "checkup"
    public static let messageBody = "Made-up checkup text. Nothing is sent."
    /// The South Pacific, far from any land: never the person's own position.
    public static let placeLatitude = -48.8767, placeLongitude = -123.3933
    /// How far ahead the travel test's made-up event starts (LeaveTime plans within its window only).
    public static let leaveIn: TimeInterval = LeaveTime.window - 5 * 60

    /// The fixed ids of the made-up bookings.
    public static func bookingId(_ ability: HandsAbility) -> String? {
        switch ability {
        case .alarm: "A0A0A0A0-C4EC-4000-8000-000000000001"
        case .timer: "A0A0A0A0-C4EC-4000-8000-000000000002"
        case .reminder: "A0A0A0A0-C4EC-4000-8000-000000000003"
        case .urgentReminder: "A0A0A0A0-C4EC-4000-8000-000000000004"
        default: nil
        }
    }
    public static let bookingIds = HandsAbility.allCases.compactMap(bookingId)
    /// Every notification id a made-up item may have.
    public static let notificationIds = bookingIds.flatMap { id in
        [HandsBooking.Kind.alarm, .timer, .reminder].flatMap { HandsBooking(id: id, kind: $0, fireAt: 0, text: "").allNotificationIds }
    } + [ReminderPlan.prefix + "leave-" + leaveKey]

    /// The made-up line each booking comes from, through her own rules.
    static func line(_ ability: HandsAbility) -> String? {
        switch ability {
        case .alarm: "set an alarm for 7:10am tomorrow"
        case .timer: "set a timer for 3 hours"
        case .reminder: "remind me in 5 hours to water the made-up plant"
        case .urgentReminder: "remind me in 6 hours to water the made-up plant, make it an alarm"
        default: nil
        }
    }

    /// The made-up item for `ability`; nil when her rules did not take its line.
    public static func make(_ ability: HandsAbility, clock: HandsClock) -> HandsItem? {
        var item = HandsItem(ability: ability)
        // whole seconds: a store may keep no finer time
        let now = Date(timeIntervalSince1970: clock.now.timeIntervalSince1970.rounded(.down))
        switch ability {
        case .alarm, .timer, .reminder, .urgentReminder:
            guard let line = line(ability), let id = bookingId(ability), let intent = Hands.intent(line),
                  let booking = Hands.reply(to: line, intent: intent, clock: HandsClock(now: now, timeZone: clock.timeZone),
                                            ledger: HandsLedger(), id: id)?.bookings.first,
                  booking.rings == ability.rings else { return nil }
            item.booking = booking
            item.fireAt = Date(timeIntervalSince1970: booking.fireAt)
        case .calendarEvent:
            item.event = CalendarDraft(title: title, start: now.addingTimeInterval(20 * 3600), end: now.addingTimeInterval(21 * 3600))
        case .readToday:
            item.event = CalendarDraft(title: todayTitle, start: now.addingTimeInterval(3600), end: now.addingTimeInterval(2 * 3600))
        case .placeSearch:
            item.place = PlaceAsk(kind: .near, what: "coffee")
        case .driveTime:
            item.place = PlaceAsk(kind: .route, what: "coffee")
        case .leaveNudge:
            item.place = PlaceAsk(kind: .route, what: "coffee")
            item.event = CalendarDraft(title: title, start: now.addingTimeInterval(leaveIn), end: now.addingTimeInterval(leaveIn + 3600))
        case .placeReminder: item.title = placeId
        case .contact: item.title = contactNumber
        case .message: item.title = messageBody
        }
        if ability == .calendarEvent || ability == .readToday {
            (item.fireAt, item.title) = (item.event?.start, item.event?.title)
        }
        return item
    }
}

/// What the system's own store gave back for an item.
public struct HandsSeen: Sendable, Equatable {
    public var fireAt: Date?
    public var title: String?
    /// Which store an alarm was read from.
    public var ring: HandsRing?
    public init(fireAt: Date? = nil, title: String? = nil, ring: HandsRing? = nil) {
        (self.fireAt, self.title, self.ring) = (fireAt, title, ring)
    }
}

/// The iPhone's side. No call asks for a permission. A throw is what the system answered (HandsFailure, or its error).
public protocol HandsDevice: Sendable {
    func table() async -> HandsTable
    /// Does it, by the code her hands use.
    func perform(_ item: HandsItem) async throws
    /// Reads it from the system's store; nil: not there.
    func readBack(_ item: HandsItem) async throws -> HandsSeen?
    func remove(_ item: HandsItem) async throws
    /// Takes back every made-up item in any store she may read, a killed run's too.
    func sweep() async
    /// How many made-up items those stores hold now.
    func leftovers() async throws -> Int
}

public struct HandsCheckLimits: Sendable, Equatable {
    /// One act: a position (15 s), a Maps search (10 s) and a travel time (5 s) are the slowest.
    public var act: Double = 45
    /// How long the store is read for the item to show, or to be gone.
    public var read: Double = 10
    public var every: Double = 0.25
    public init() {}
    public init(act: Double, read: Double, every: Double) { (self.act, self.read, self.every) = (act, read, every) }
}

public enum HandsCheck {
    /// One ability, tried whole; nil when the run was cancelled (what it made is taken back all the same).
    public static func prove(_ ability: HandsAbility, on device: any HandsDevice, clock: HandsClock,
                             limits: HandsCheckLimits = HandsCheckLimits()) async -> HandsProof? {
        guard case .value(let table) = await CheckupWait.bounded(limits.act, { await device.table() }) else {
            return Task.isCancelled ? nil : HandsProof(ability, .failed(.noAnswer))
        }
        let alarms = ability.rings ? table.state(.alarms) : nil
        func proof(_ outcome: HandsProof.Outcome, ring: HandsRing? = nil) -> HandsProof {
            HandsProof(ability, outcome, ring: ability.rings ? ring ?? table.ring : nil, alarms: alarms)
        }
        let blocks = table.blocks(ability)
        guard blocks.isEmpty else { return proof(.blocked(blocks)) }
        guard let item = HandsItem.make(ability, clock: clock) else { return proof(.failed(.notRead)) }

        let late = HandsWait()
        var outcome: HandsProof.Outcome
        var ring: HandsRing?
        switch await CheckupWait.bounded(limits.act, { () async throws -> HandsFailure? in
            do { try await device.perform(item) } catch { return HandsFailure(error) }
            if late.gaveUp { try? await device.remove(item) }  // confirmed after its time ran out: taken back as it lands
            return nil
        }) {
        case .value(nil):
            (outcome, ring) = await read(item, on: device, limits: limits)
        case .value(let why?): outcome = .failed(why)
        case .timedOut, .cancelled, .failed:
            late.giveUp()
            outcome = .failed(.noAnswer)
        }
        // Taken back whatever happened, and in a task of its own: the checkup's Cancel cannot skip it.
        if item.stays {
            let gone = await Task { await takeBack(item, on: device, limits: limits) }.value
            if !gone { outcome = .failed(.notRemoved) }
        }
        return Task.isCancelled && outcome != .failed(.notRemoved) ? nil : proof(outcome, ring: ring)
    }

    /// Reads the store until it has the item (done), within the bound; else what it said last.
    private static func read(_ item: HandsItem, on device: any HandsDevice, limits: HandsCheckLimits) async -> (HandsProof.Outcome, HandsRing?) {
        var last = HandsProof.Outcome.failed(.notThere)
        for _ in 0..<tries(limits) {
            switch await look(item, on: device, limits: limits) {
            case .success(let seen?):
                if item.matches(seen) { return (.done, seen.ring) }
                last = .failed(.wrong)
            case .success(nil): last = .failed(.notThere)
            case .failure(let why): last = .failed(why)
            }
            if Task.isCancelled { break }
            try? await Task.sleep(nanoseconds: UInt64(limits.every * 1_000_000_000))
        }
        return (last, nil)
    }

    private static func look(_ item: HandsItem, on device: any HandsDevice, limits: HandsCheckLimits) async -> Result<HandsSeen?, HandsFailure> {
        switch await CheckupWait.bounded(limits.read, { () async -> Result<HandsSeen?, HandsFailure> in
            do { return .success(try await device.readBack(item)) } catch { return .failure(HandsFailure(error)) }
        }) {
        case .value(let answer): return answer
        case .timedOut, .cancelled, .failed: return .failure(.noAnswer)
        }
    }

    /// Takes the item back and reads the store until it is gone. False: the store still has it, or could not be read.
    private static func takeBack(_ item: HandsItem, on device: any HandsDevice, limits: HandsCheckLimits) async -> Bool {
        for _ in 0..<tries(limits) {
            _ = await CheckupWait.bounded(limits.read) { try await device.remove(item) }
            if case .success(nil) = await look(item, on: device, limits: limits) { return true }
            try? await Task.sleep(nanoseconds: UInt64(limits.every * 1_000_000_000))
        }
        return false
    }

    private static func tries(_ limits: HandsCheckLimits) -> Int { max(1, Int((limits.read / max(limits.every, 0.001)).rounded(.up))) }

    /// Every ability in turn, then one more sweep and the count of what is left: nil when the stores gave no answer.
    public static func run(on device: any HandsDevice, clock: @Sendable () -> HandsClock, limits: HandsCheckLimits = HandsCheckLimits(),
                           onEach: (HandsAbility) -> Void = { _ in }) async -> (proofs: [HandsProof], left: Int?) {
        _ = await CheckupWait.bounded(limits.act) { await device.sweep() }  // what a killed run left
        var proofs: [HandsProof] = []
        for ability in HandsAbility.allCases where !Task.isCancelled {
            onEach(ability)
            if let proof = await prove(ability, on: device, clock: clock(), limits: limits) { proofs.append(proof) }
        }
        let left = await Task { () async -> Int? in
            var left: Int?
            for _ in 0..<3 {
                _ = await CheckupWait.bounded(limits.act) { await device.sweep() }
                if case .value(let n) = await CheckupWait.bounded(limits.act, { try await device.leftovers() }) { left = n } else { left = nil }
                if left == 0 { break }
                try? await Task.sleep(nanoseconds: UInt64(limits.every * 1_000_000_000))
            }
            return left
        }.value
        return (proofs, left)
    }
}

public extension CheckupResult {
    init(_ proof: HandsProof) {
        self.init(.herHands, value: nil, unit: .count, bar: nil, verdict: proof.verdict)
        hand = proof
    }

    /// The hands' rows: one for each ability tried, then how many made-up items the stores still hold.
    static func hands(_ run: (proofs: [HandsProof], left: Int?)) -> [CheckupResult] {
        run.proofs.map { CheckupResult($0) }
            + [CheckupResult(.handsLeft, value: run.left.map(Double.init), unit: .count, bar: .atMost(0),
                             verdict: run.left == nil ? .timedOut : nil)]
    }
}
