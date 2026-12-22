// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// The Watch with no iPhone in reach (docs/briefs/watch-alone.md step 2, docs/CRISIS.md "On the Watch"): the typed turns
// kept for it, on disk, and their words read by the full crisis screen when its file is here. What is decided is
// AmikaCore's WatchLone; the turn on screen is WatchViewModel's (its watch-alone part).
import AmikaCore
import Foundation
import Observation
import WatchKit
import os

@MainActor
@Observable
final class WatchLoneStore {
    static let shared = WatchLoneStore()

    private(set) var outbox: WatchLoneOutbox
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
    }

    // MARK: their words read

    /// Off the main thread, at most WatchLone.readBound. `late`: the full screen's flag, when it came after the answer.
    func read(_ text: String, late: @escaping @MainActor @Sendable (CareNotice) -> Void) async -> WatchLone.Reading {
        let wipe = wipes
        let reading = await WatchLone.read(text, with: screen, on: queue, late: Self.onMain(late) { [weak self] in self?.wipes == wipe })
        let screen = screen
        queue.async { if screen.fileIsBad { WatchCrisisScreen.shared.fileIsBad() } }
        if WKApplication.shared().applicationState == .background { leftFront() }  // read for Siri, or they lowered the wrist
        return reading
    }

    /// Built off the main actor: the screen's queue calls it (docs/ISOLATION.md).
    nonisolated private static func onMain(_ late: @escaping @MainActor @Sendable (CareNotice) -> Void,
                                           if current: @escaping @MainActor @Sendable () -> Bool) -> @Sendable (CareNotice) -> Void {
        { care in Task { @MainActor in if current() { late(care) } } }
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

    /// Delete All: the kept turns, in memory and on disk, and the turn before that the screen holds.
    func wipe() {
        wipes += 1
        outbox.removeAll()
        sending = nil
        defaults.removeObject(forKey: WatchLoneOutbox.storageKey)
        let screen = screen
        queue.async {  // after a read under way
            screen.forget()
            screen.letGo()
        }
    }

    private func save() {
        guard Self.saves else { return }
        if outbox.turns.isEmpty {
            defaults.removeObject(forKey: WatchLoneOutbox.storageKey)
        } else if let data = try? JSONEncoder().encode(outbox) {
            defaults.set(data, forKey: WatchLoneOutbox.storageKey)
        }
    }
}
