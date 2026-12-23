// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// The Watch with no iPhone in reach (docs/briefs/watch-alone.md step 2, docs/CRISIS.md "On the Watch"): the typed turns
// kept for it, on disk, and their words read by the full crisis screen when its file is here. What is decided is
// AmikaCore's WatchLone; the turn on screen is WatchViewModel's (its watch-alone part).
import AmikaCore
import Foundation
import Observation
import UserNotifications
import WatchConnectivity
import WatchKit
import os

@MainActor
@Observable
final class WatchLoneStore {
    static let shared = WatchLoneStore()

    private(set) var outbox: WatchLoneOutbox
    /// The timers the Watch started by itself (WatchDeedLedger), on disk.
    private(set) var deeds: WatchDeedLedger
    /// The crisis flags the iPhone has not confirmed (WatchCareFlags), on disk.
    private(set) var flags: WatchCareFlags
    /// The kept turn on its way to the iPhone now, and what its `sentAt` was before.
    @ObservationIgnored private var sending: WatchLoneTurn?
    /// Counts Delete Alls: a read begun before one shows nothing after it.
    @ObservationIgnored private(set) var wipes = 0

    /// Its reads, its unload and Delete All go one after another here: loading the file blocks.
    @ObservationIgnored private let queue = DispatchQueue(label: "amika.watch-lone", qos: .userInitiated)
    @ObservationIgnored private let screen = WatchLoneScreen(file: WatchCrisisScreen.shared.file, hasRoom: {
        WatchScreenBars.roomToLoad(availableBytes: UInt64(os_proc_available_memory()))
    })
    @ObservationIgnored private let defaults: UserDefaults
    /// UI tests keep nothing between runs.
    private static let saves = !ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        outbox = (Self.saves ? defaults.data(forKey: WatchLoneOutbox.storageKey) : nil)
            .flatMap { try? JSONDecoder().decode(WatchLoneOutbox.self, from: $0) } ?? WatchLoneOutbox()
        deeds = (Self.saves ? defaults.data(forKey: WatchDeedLedger.storageKey) : nil)
            .flatMap { try? JSONDecoder().decode(WatchDeedLedger.self, from: $0) } ?? WatchDeedLedger()
        flags = (Self.saves ? defaults.data(forKey: WatchCareFlags.storageKey) : nil)
            .flatMap { try? JSONDecoder().decode(WatchCareFlags.self, from: $0) } ?? WatchCareFlags()
    }

    // MARK: a crisis flag told to the iPhone (review-69)

    /// The iPhone hears of the flag whatever becomes of the words. On disk first, then handed to the system, which
    /// delivers it with Amika closed here. Nothing when `reading` shows no card.
    func tellFlag(_ id: String, saidAt: TimeInterval, _ reading: WatchLone.Reading) {
        guard let flag = WatchCareFlag(id: id, saidAt: saidAt, reading: reading), flags.add(flag) else { return }
        save()
        sendFlags()
    }

    /// Every flag that waits and is not in the system's queue already: at launch, on each change of the link, in front.
    func sendFlags() {
        guard Self.saves, !flags.waiting.isEmpty, WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        let carried = WCSession.default.outstandingUserInfoTransfers.map(\.userInfo)
            .filter { $0["type"] as? String == "care_flag" }.compactMap { $0["id"] as? String }
        for flag in flags.toSend(carried: Set(carried)) { WCSession.default.transferUserInfo(WCMessage.careFlag(flag).dictionary()) }
    }

    func flagConfirmed(_ id: String) {
        flags.confirmed(id)
        save()
    }

    // MARK: their words read

    /// Off the main thread, at most WatchLone.readBound. `late`: the full screen's flag, when it came after the answer.
    func read(_ text: String, late: @escaping @MainActor @Sendable (WatchLone.Reading) -> Void) async -> WatchLone.Reading {
        let wipe = wipes
        let reading = await WatchLone.read(text, with: screen, on: queue, late: Self.onMain(late) { [weak self] in self?.wipes == wipe })
        let screen = screen
        queue.async { if screen.fileIsBad { WatchCrisisScreen.shared.fileIsBad() } }
        if WKApplication.shared().applicationState == .background { leftFront() }  // read for Siri, or they lowered the wrist
        return reading
    }

    /// Built off the main actor: the screen's queue calls it (docs/ISOLATION.md).
    nonisolated private static func onMain(_ late: @escaping @MainActor @Sendable (WatchLone.Reading) -> Void,
                                           if current: @escaping @MainActor @Sendable () -> Bool) -> @Sendable (WatchLone.Reading) -> Void {
        { reading in Task { @MainActor in if current() { late(reading) } } }
    }

    /// The model's about 118 MB are let go; the turn before stays, in memory only.
    func leftFront() {
        let screen = screen
        queue.async { screen.letGo() }
    }

    // MARK: the kept turns

    /// False when the outbox is full: the Watch says that this one is not saved. `sentAt`: it may have reached the iPhone then.
    func keep(_ turn: WatchLoneTurn, sentAt: TimeInterval? = nil) -> Bool {
        let kept = outbox.keep(turn)
        if let sentAt { outbox.sent(turn.id, now: sentAt) }
        save()
        return kept
    }

    /// The next one to send, marked as on its way; nil while one is.
    func takeNext(now: TimeInterval) -> WatchLoneTurn? {
        guard sending == nil, let turn = outbox.next else { return nil }
        sending = turn
        outbox.sent(turn.id, now: now)  // before it goes: an app killed right after knows that it may have arrived
        save()
        return turn
    }

    /// The iPhone has it (also said late, after the send was given up).
    func confirmed(_ id: String) {
        if sending?.id == id { sending = nil }
        outbox.confirmed(id)
        save()
    }

    /// The link stopped trying: it stays, and goes again when the iPhone is back.
    func gaveUp(_ id: String, mayHaveArrived: Bool) {
        guard let turn = sending, turn.id == id else { return }
        sending = nil
        if !mayHaveArrived { outbox.notSent(id, firstSentAt: turn.sentAt) }
        save()
    }

    /// Turns that can no longer be sent again without the risk of running twice: taken out, and the Watch says so.
    func dropDoubtful(now: TimeInterval) -> Bool {
        guard sending == nil, !outbox.doubtful(now: now).isEmpty else { return false }
        save()
        return true
    }

    // MARK: a timer started here (docs/briefs/watch-alone.md step 3)

    /// Starts `deed` for the kept turn `turn`: marked and in the ledger first, on disk, then booked, so a turn the iPhone
    /// gets unmarked never has a timer here. False: nothing is set, and the turn is the iPhone's to do.
    func start(_ deed: WatchLoneDeeds.Deed, for turn: String) async -> Bool {
        let booking = deed.booking, wipe = wipes
        let push = ReminderPush(id: booking.id, fireAt: booking.fireAt, text: booking.text, timestamp: Date().timeIntervalSince1970)
        guard var note = ReminderPlan.notification(for: push, now: Date()), outbox.mark(turn, done: deed.mark) else { return false }
        note.identifier = booking.notificationId
        note.body = booking.lockScreenText
        note.interruption = .timeSensitive
        deeds.add(booking, now: Date().timeIntervalSince1970)
        save()
        let booked = await ReminderBooking.bookWaiting(note)
        // Delete All, their Cancel or a late flag came while the system answered: what landed goes
        guard wipes == wipe, deeds.items.contains(where: { $0.id == booking.id }) else {
            withdraw([booking])
            return false
        }
        if !booked {
            _ = deeds.undo(turn: turn)
            outbox.unmark(turn)
            save()
        }
        return booked
    }

    /// Their Cancel on Home.
    func cancel(_ booking: HandsBooking) {
        guard deeds.remove(booking.id) != nil else { return }
        withdraw([booking])
        save()
    }

    /// The iPhone's flag for `turn`: its timer goes, waiting or rung. True when one was still to ring.
    func undo(turn: String) -> Bool {
        let gone = deeds.undo(turn: turn)
        withdraw(gone)
        save()
        return gone.contains { $0.fireAt > Date().timeIntervalSince1970 }
    }

    private func withdraw(_ bookings: [HandsBooking]) {
        let ids = bookings.map(\.notificationId), center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// The system shows the timer, with its sound.
    static func mayNotify() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized && settings.alertSetting == .enabled && settings.soundSetting == .enabled
    }

    /// Delete All: the kept turns, the timers, in memory and on disk, and the turn before that the screen holds.
    func wipe() {
        wipes += 1
        outbox.removeAll()
        sending = nil
        withdraw(deeds.items)
        deeds.removeAll()
        flags = WatchCareFlags()
        defaults.removeObject(forKey: WatchLoneOutbox.storageKey)
        defaults.removeObject(forKey: WatchDeedLedger.storageKey)
        defaults.removeObject(forKey: WatchCareFlags.storageKey)
        let screen = screen
        queue.async {  // after a read under way
            screen.forget()
            screen.letGo()
        }
    }

    private func save() {
        guard Self.saves else { return }
        put(outbox.turns.isEmpty ? nil : outbox, WatchLoneOutbox.storageKey)
        put(deeds == WatchDeedLedger() ? nil : deeds, WatchDeedLedger.storageKey)  // a cancelled timer keeps its turn
        put(flags.waiting.isEmpty ? nil : flags, WatchCareFlags.storageKey)
    }

    private func put(_ value: (some Encodable)?, _ key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else { return defaults.removeObject(forKey: key) }
        defaults.set(data, forKey: key)
    }
}
