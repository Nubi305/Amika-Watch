import Foundation

// docs/briefs/place-remind.md item 2: what the iPhone watches for place reminders, and what rings when they arrive or
// leave. The app's monitor is CLMonitor (PhonePlaceMonitor.swift); tests use a fake (PlaceRemindersTests).
//
// Privacy (D-009): no location history is ever kept. The book holds only the places she was asked to watch (and home
// and work, as the person set them), with their words for what to be reminded of, in a private file out of backups
// (PrivateFiles.placeReminders). Nothing leaves the iPhone. Delete All stops every watch and deletes the file.
//
// Each reminder rings once, then its watch is removed. Her lines are written when it is set (no model at fire time);
// in a care episode the plain one rings, never nothing.

/// Location access as the iPhone's place reminders need it ("Always" to ring while the app is closed).
public enum PlaceAccess: String, Sendable, Codable {
    case notDetermined, denied, restricted, whenInUse, always
    /// Allowed, with Precise Location off: iOS watches no place then (the app's Info.plist asks for approximate by default).
    case reducedAccuracy
}

/// What the monitor saw for one watch: they came inside its circle, or went out of it.
public enum PlaceEvent: String, Sendable, Codable { case entered, exited }

/// The iPhone's region monitor (CLMonitor), or a fake.
public protocol PlaceMonitoring: AnyObject, Sendable {
    /// Whether this device can watch regions at all.
    func available() async -> Bool
    /// Starts watching a circle. Throws when iOS refuses it.
    func watch(id: String, latitude: Double, longitude: Double, radius: Double) async throws
    func stop(id: String) async
    /// Every id iOS watches for the app, kept or not (a lost book's leftovers count toward the limit too).
    func identifiers() async -> [String]
}

/// Location permission, asked only when the first place reminder is set.
public protocol PlaceAccessing: AnyObject, Sendable {
    func access() async -> PlaceAccess
    /// Asks iOS for "Always" (with the app's one-sentence reason) and gives what it answered. From "While Using" iOS
    /// shows the upgrade once, ever: `PlaceReminders` asks it only once (PlaceBook.alwaysAsked).
    func requestAlways() async -> PlaceAccess
    /// Asks iOS for Precise Location for now (CLLocationManager's temporary full accuracy, with a purpose key), when it
    /// is approximate, and gives what it answered. Only Settings can keep it on.
    func requestPrecise() async -> PlaceAccess
}

/// Why a place reminder could not be set or watched: said in her words, and shown in Settings.
public enum PlaceProblem: String, Sendable, Codable, Equatable {
    case denied, locationOff, whenInUseOnly, preciseOff, preciseForNow, unavailable, limit

    public var line: String {
        switch self {
        case .denied:
            "I can't remind you at a place: location is off for Amika. You can turn it on in the Settings app, set to Always."
        case .locationOff:
            "I can't remind you at a place: Location Services are off on this iPhone. You can turn them on in the Settings app, under Privacy & Security."
        case .whenInUseOnly:
            "To remind you at a place, Amika needs location set to Always. You can change it in the Settings app."
        case .preciseOff:
            "To remind you at a place, Amika needs Precise Location on. You can turn it on for Amika in the Settings app."
        case .preciseForNow:
            "Precise Location is on for Amika only for now. To keep place reminders working, turn on Precise Location for Amika in the Settings app."
        case .unavailable:
            "This iPhone can't watch places right now, so I didn't set it."
        case .limit:
            "I'm already watching \(PlaceReminders.regionLimit) places, as many as iOS allows. Remove one in Settings and I'll set this."
        }
    }
}

/// What iOS's monitor reports about why it cannot watch (CLMonitor.Event's diagnostics), read by the app.
public enum PlaceDiagnostic: String, Sendable, Codable, CaseIterable {
    case authorizationDenied, authorizationDeniedGlobally, authorizationRestricted, insufficientlyInUse,
         accuracyLimited, conditionLimitExceeded, conditionUnsupported, persistenceUnavailable, serviceSessionRequired
    /// The event's state is "unmonitored": iOS is not watching that place (review-53).
    case unmonitored

    /// The one problem to say for a set of diagnostics, in the order the person can fix them first (location on for
    /// the iPhone, then for Amika, Always, precise); nil when none is a problem.
    public static func problem(_ flags: Set<PlaceDiagnostic>) -> PlaceProblem? {
        if flags.contains(.authorizationDeniedGlobally) { return .locationOff }
        if flags.contains(.authorizationDenied) || flags.contains(.authorizationRestricted) { return .denied }
        if flags.contains(.insufficientlyInUse) { return .whenInUseOnly }
        if flags.contains(.accuracyLimited) { return .preciseOff }
        if flags.contains(.conditionLimitExceeded) { return .limit }
        if flags.contains(.conditionUnsupported) || flags.contains(.persistenceUnavailable)
            || flags.contains(.serviceSessionRequired) || flags.contains(.unmonitored) { return .unavailable }
        return nil
    }
}

/// One place being watched.
public struct PlaceWatch: Codable, Sendable, Equatable, Identifiable {
    public var order: PlaceRemindOrder
    public var radius: Double
    /// Her reminder, and the plain one for a care episode, written when it was set.
    public var line: String
    public var plainLine: String
    public var setAt: Date
    /// leave: they were seen inside since it was set, so going out is leaving. arrive: they were inside when it was
    /// set, so they must go out before arriving counts ("next time I'm at the store", said at the store).
    public var seenInside = false
    public var insideAtStart = false
    /// The first event after it is armed was seen: that event is where they are, never an arrival or a leaving,
    /// however long it took to come (review-53: never judged by the clock).
    public var baselined = false
    /// leave: when they went out, held for `PlaceReminders.exitHold` (a re-entry inside it was GPS jitter at the edge,
    /// as OwnTracks holds an exit); it rings from `due`.
    public var leftAt: Date?

    public var id: String { order.id }
}

/// What she keeps: home and work, and what is watched.
public struct PlaceBook: Codable, Sendable, Equatable {
    public var anchors = PlaceAnchors()
    public var watches: [PlaceWatch] = []
    /// "Always" was asked from "While Using" (iOS shows that upgrade once): it is not asked again.
    public var alwaysAsked = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        anchors = try c.decodeIfPresent(PlaceAnchors.self, forKey: .anchors) ?? PlaceAnchors()
        watches = try c.decodeIfPresent([PlaceWatch].self, forKey: .watches) ?? []
        alwaysAsked = try c.decodeIfPresent(Bool.self, forKey: .alwaysAsked) ?? false
    }
}

/// A place reminder ringing: the notification's words.
public struct PlaceFire: Sendable, Equatable {
    public var id: String
    public var title: String
    public var body: String
    /// The Fable re-audit, item 3: the turns that set it (LateFlag.turns), carried on its notification so a late flag
    /// takes it off the Lock Screen once it rang.
    public var turns: [String] = []

    public init(id: String, title: String, body: String, turns: [String] = []) {
        self.turns = turns
        self.id = id
        self.title = title
        self.body = body
    }
}

@MainActor
public final class PlaceReminders {
    /// The smallest circle watched: region monitoring is not reliable below about 150 m.
    public nonisolated static let minimumRadius: Double = 150
    /// iOS watches at most 20 regions for an app (CLMonitor's conditions, CLLocationManager's regions).
    public nonisolated static let regionLimit = 20
    /// A leave is held this long: a re-entry inside it cancels it (OwnTracks' exit hold-down, 3.0 s).
    public nonisolated static let exitHold: TimeInterval = 3
    public static let title = "Amika"
    /// The one plain sentence iOS shows when she asks for "Always" (NSLocationAlwaysAndWhenInUseUsageDescription).
    public nonisolated static let whyAlways = "Amika watches only the places you ask her to remind you at, so she can remind you when you arrive or leave. She keeps no record of where you go."

    public private(set) var book: PlaceBook
    /// The last thing that went wrong, until a reminder is set again: Settings shows it.
    public private(set) var problem: PlaceProblem?
    /// Said once after a reminder is set (Precise Location on only for now): `takeNote` gives it, then forgets it.
    private var note: PlaceProblem?
    private let monitor: any PlaceMonitoring
    /// How long iOS may take over one watch (a test's own is shorter).
    var watchWait: TimeInterval = AwaitBound.placeWatch
    private let permission: any PlaceAccessing
    private let save: @MainActor (Data?) -> Void

    /// `stored`: the book as last saved (nil: none). `save`: writes it (nil deletes the file).
    public init(monitor: any PlaceMonitoring, access: any PlaceAccessing, stored: Data?, save: @escaping @MainActor (Data?) -> Void) {
        self.monitor = monitor
        self.permission = access
        self.save = save
        book = stored.flatMap { try? JSONDecoder().decode(PlaceBook.self, from: $0) } ?? PlaceBook()
    }

    public var anchors: PlaceAnchors { book.anchors }
    public var watches: [PlaceWatch] { book.watches }

    private func persist() {
        save(try? JSONEncoder().encode(book))
    }

    /// Home or work, set in Settings (or by their yes to her read-back). nil clears it; reminders already set keep
    /// the place they were set for.
    public func setAnchor(_ place: PlaceRemindAsk.Place, _ spot: PlaceSpot?) {
        guard place != .named, spot?.valid ?? true else { return }
        book.anchors.set(place, spot)
        persist()
    }

    /// Watches the order's place. nil: it is watched (and home or work kept, when their yes gave it). Otherwise her
    /// line for why not, also kept for Settings. Permission is asked here, at the first place reminder (review-53):
    /// never asked, iOS's own prompt; approximate, Precise Location for now (then Settings keeps it, `takeNote`);
    /// "While Using", the one upgrade to "Always" iOS allows, asked once ever.
    public func set(_ order: PlaceRemindOrder, now: Date) async -> String? {
        guard order.spot.valid else { return fail(.unavailable) }
        note = nil
        var access = await permission.access()
        if access == .notDetermined {
            markAlwaysAsked()
            access = await permission.requestAlways()
        }
        if access == .reducedAccuracy {
            access = await permission.requestPrecise()
            if access == .always || access == .whenInUse { note = .preciseForNow }
        }
        if access == .whenInUse, !book.alwaysAsked {
            markAlwaysAsked()
            access = await permission.requestAlways()
        }
        switch access {
        case .denied, .restricted, .notDetermined: return fail(.denied)
        case .whenInUse: return fail(.whenInUseOnly)
        case .reducedAccuracy: return fail(.preciseOff)
        case .always: break
        }
        guard await monitor.available() else { return fail(.unavailable) }
        let others = book.watches.filter { $0.id != order.id }
        guard others.count < Self.regionLimit else { return fail(.limit) }
        let radius = Self.minimumRadius
        let label = order.label
        let watch = PlaceWatch(order: order, radius: radius, line: HandsPlaceRemind.fireLine(order.ask, name: label),
                               plainLine: HandsPlaceRemind.fireLine(order.ask, name: label, plain: true), setAt: now)
        // In the book before iOS is asked (review-53): an event that comes while it is armed finds it (its first
        // event is where they are), and is never taken for a watch she does not keep.
        book.watches = others + [watch]
        if !(await armed(watch)) {
            book.watches.removeAll { $0.id == order.id }  // rolled back: nothing watched, nothing kept
            await stopWatching(order.id)
            persist()
            return fail(.unavailable)
        }
        if let anchor = order.saveAnchor { book.anchors.set(anchor, order.spot) }
        problem = nil
        persist()
        return nil
    }

    private func markAlwaysAsked() {
        book.alwaysAsked = true
        persist()
    }

    /// What to say after a reminder was set, once (Precise Location on only for now), else nil.
    public func takeNote() -> String? {
        defer { note = nil }
        return note?.line
    }

    // review-62: CLMonitor is opened once and every call waits for that; one that never opens must not hold a turn.

    /// Watches it, waited for at most `watchWait`. An answer that comes after that is taken back: she said she couldn't.
    private func armed(_ w: PlaceWatch) async -> Bool {
        let wait = HandsWait()
        let took = await Deadline.value(within: watchWait) { [monitor] () async -> Bool? in
            do {
                try await monitor.watch(id: w.id, latitude: w.order.spot.latitude, longitude: w.order.spot.longitude, radius: w.radius)
                if wait.gaveUp { await monitor.stop(id: w.id) }
                return true
            } catch {
                return false
            }
        }
        if took == nil { wait.giveUp() }
        return took == true
    }

    private func stopWatching(_ id: String) async {
        _ = await Deadline.value(within: watchWait) { [monitor] () async -> Bool? in await monitor.stop(id: id); return true }
    }

    private func watchedIds() async -> [String] {
        await Deadline.value(within: watchWait) { [monitor] in await monitor.identifiers() } ?? []
    }

    private func fail(_ p: PlaceProblem) -> String {
        problem = p
        note = nil  // nothing was set: only the problem is said
        return p.line
    }

    /// What the monitor saw. The reminder that rings (once; its watch is removed), or nil. `careEpisode`: the plain
    /// line rings instead of her usual one; it still rings.
    public func event(_ id: String, _ event: PlaceEvent, now: Date, careEpisode: Bool) async -> PlaceFire? {
        guard let i = book.watches.firstIndex(where: { $0.id == id }) else {
            await stopWatching(id)  // a watch she no longer keeps (Delete All raced it): stop it
            return nil
        }
        var watch = book.watches[i]
        let rings: Bool
        if !watch.baselined {
            // The first event after arming is where they are, whenever it comes: never a ring.
            watch.baselined = true
            switch watch.order.ask.trigger {
            case .arrive: watch.insideAtStart = event == .entered
            case .leave: watch.seenInside = event == .entered
            }
            if book.watches[i] != watch { book.watches[i] = watch; persist() }
            return nil
        }
        switch (watch.order.ask.trigger, event) {
        case (.arrive, .entered):
            rings = !watch.insideAtStart
        case (.arrive, .exited):
            watch.insideAtStart = false
            rings = false
        case (.leave, .entered):
            watch.seenInside = true
            watch.leftAt = nil  // back inside within the hold: it was jitter at the edge
            rings = false
        case (.leave, .exited):
            if watch.seenInside, watch.leftAt == nil { watch.leftAt = now }  // held: rings from `due`
            rings = false
        }
        guard rings else {
            if book.watches[i] != watch { book.watches[i] = watch; persist() }
            return nil
        }
        return await ring(watch, careEpisode: careEpisode)
    }

    /// The leaves held for `exitHold` that are due by `now` ring (the app calls it after the hold, and at launch).
    public func due(now: Date, careEpisode: Bool) async -> [PlaceFire] {
        var fired: [PlaceFire] = []
        for w in book.watches {
            guard let left = w.leftAt, now.timeIntervalSince(left) >= Self.exitHold else { continue }
            fired.append(await ring(w, careEpisode: careEpisode))
        }
        return fired
    }

    /// Whether a leave is being held (the app then calls `due` after `exitHold`).
    public var holding: Bool { book.watches.contains { $0.leftAt != nil } }

    /// At launch, against what iOS still watches: what she keeps and iOS lost (a reinstall, a purge) is watched again,
    /// what iOS watches that she does not keep is stopped. Her line when one could not be watched again, else nil.
    public func reconcile(watching present: [String]) async -> String? {
        let present = Set(present), keep = Set(book.watches.map(\.id))
        for id in present.subtracting(keep) { await stopWatching(id) }
        var failed: PlaceProblem?
        for (i, w) in book.watches.enumerated() where !present.contains(w.id) {
            book.watches[i].baselined = false  // armed again: its first event is where they are
            book.watches[i].leftAt = nil
            if !(await armed(w)) { failed = .unavailable }
        }
        guard let failed else { return nil }
        return fail(failed)
    }

    /// iOS's own report on the monitor (CLMonitor.Event's diagnostics). Her line when it is a new problem (said once,
    /// and kept for Settings), else nil.
    public func diagnosed(_ flags: Set<PlaceDiagnostic>) -> String? {
        guard let p = PlaceDiagnostic.problem(flags), p != problem else { return nil }
        return fail(p)
    }

    private func ring(_ watch: PlaceWatch, careEpisode: Bool) async -> PlaceFire {
        book.watches.removeAll { $0.id == watch.id }
        persist()
        await stopWatching(watch.id)
        return PlaceFire(id: watch.id, title: Self.title, body: careEpisode ? watch.plainLine : watch.line,
                         turns: LateFlag.turns(turnId: watch.order.turnId, startedBy: watch.order.startedBy))
    }

    /// The fallback (an "I'm here" App Intent a Shortcuts automation runs): they arrived at or left `place` ("home",
    /// "work", or a place's name as she says it). Every matching reminder rings now, once.
    /// crisis-late (audit hole 7): the I'm Here intent's line. The place they typed is never said back (it is not
    /// screened as a turn); words the phrase backstop flags fire nothing and get the fixed crisis line, flagged.
    nonisolated public static func imHereFlagged(_ place: String) -> Bool { CrisisBackstop.matches(place) }

    nonisolated public static let imHereNone = "No place reminder for that place right now."

    nonisolated public static func imHereLine(fired: [PlaceFire]) -> String {
        fired.isEmpty ? imHereNone : fired.map(\.body).joined(separator: " ")
    }

    nonisolated public static let imHereCrisis = [CrisisCard.title + ".", CrisisCard.line].joined(separator: " ")

    public func imHere(_ place: String, leaving: Bool, careEpisode: Bool) async -> [PlaceFire] {
        guard !Self.imHereFlagged(place) else { return [] }
        let said = place.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !said.isEmpty else { return [] }
        let trigger: PlaceRemindAsk.Trigger = leaving ? .leave : .arrive
        let matching = book.watches.filter { w in
            guard w.order.ask.trigger == trigger else { return false }
            switch w.order.ask.place {
            case .home, .work: return said == w.order.ask.place.rawValue
            case .named:
                return [w.order.spot.name, w.order.ask.name ?? ""].contains { $0.lowercased() == said }
            }
        }
        var fired: [PlaceFire] = []
        for w in matching { fired.append(await ring(w, careEpisode: careEpisode)) }
        return fired
    }

    /// Taken away in Settings: the watch stops, nothing rings.
    public func remove(_ id: String) async {
        book.watches.removeAll { $0.id == id }
        persist()
        await stopWatching(id)
    }

    /// Delete All: every watch stops (what iOS watches for the app too, kept or not), home and work are forgotten,
    /// the file is deleted.
    public func deleteAll() async {
        let ids = Set(book.watches.map(\.id))
        book = PlaceBook()
        problem = nil
        note = nil
        save(nil)
        for id in ids.union(await watchedIds()) { await stopWatching(id) }
    }

    /// AGENT.md's places.remind turned off (review-53): every watch stops (iOS's too) and the reminders are dropped;
    /// home and work stay, as they set them. Nothing rings and iOS watches nothing.
    public func turnedOff() async {
        let ids = Set(book.watches.map(\.id))
        book.watches = []
        problem = nil
        note = nil
        persist()
        for id in ids.union(await watchedIds()) { await stopWatching(id) }
    }

    /// What Settings shows under the place reminders: why they cannot ring, in her words; nil when nothing is wrong.
    public func status() async -> String? {
        let access = await permission.access()
        if access == .denied || access == .restricted { return PlaceProblem.denied.line }
        if !book.watches.isEmpty, access == .whenInUse { return PlaceProblem.whenInUseOnly.line }
        if !book.watches.isEmpty, access == .reducedAccuracy { return PlaceProblem.preciseOff.line }
        if !book.watches.isEmpty, !(await monitor.available()) { return PlaceProblem.unavailable.line }
        return problem?.line
    }

    /// Settings' paragraph on the fallback, when region monitoring is unreliable.
    public nonisolated static let shortcutsHelp = "If a place reminder doesn't ring, Shortcuts can tell her instead: in the Shortcuts app, open Automation, add \"When I Arrive\" (or \"When I Leave\") at that place, and choose Amika's \"I'm Here\" action with the same place: home, work, or the place's name as she said it. Your reminder then rings when the automation runs."
}
