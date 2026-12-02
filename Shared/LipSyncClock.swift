// Lite Amika's lip-sync while her reply plays (AmikaCore LipSync, from Kokoro's phoneme durations; docs/LITE.md).
// The Watch starts it when her audio starts playing; AmikaFace reads it while she is talking and otherwise flaps
// her mouth as before. Widgets and complications never start it, so they always flap (still frames anyway).
import Foundation
import AmikaCore

@MainActor
final class LipSyncClock {
    static let shared = LipSyncClock()

    private var sync: LipSync?
    private var startedAt: Date?

    func start(_ sync: LipSync?, at now: Date = Date()) {
        self.sync = sync
        startedAt = sync == nil ? nil : now
    }

    func stop() {
        sync = nil
        startedAt = nil
    }

    /// Her mouth's openness at `date`, or nil (no lip-sync running, or it is over).
    func openness(at date: Date) -> Double? {
        guard let sync, let startedAt else { return nil }
        return sync.openness(at: date.timeIntervalSince(startedAt))
    }
}
