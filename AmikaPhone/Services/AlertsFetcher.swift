// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Foundation
import AmikaCore

/// The `app` alert channel (docs/V15_DESIGN.md section 5): the iPhone asks the Bridge for `GET /alerts?since=` on
/// launch, each return to the foreground, at background refresh and on the hourly wake (both ride the hourly
/// piece's BGAppRefreshTask, so there is no second refresh identifier), and posts each new alert as a local
/// notification with its category's actions. Without APNs (free Apple ID, D-005) this is as soon as the app hears;
/// Bark is the channel that reaches a closed app at once.
@MainActor
final class AlertsFetcher {
    static let shared = AlertsFetcher()
    private static let cursorKey = "amika.alertsCursor"

    private weak var model: PhoneModel?
    private(set) var cursor: AlertsCursor
    private var running = false

    init() {
        let data = UserDefaults.standard.data(forKey: Self.cursorKey)
        cursor = data.flatMap { try? JSONDecoder().decode(AlertsCursor.self, from: $0) } ?? AlertsCursor()
    }

    func attach(_ model: PhoneModel) {
        self.model = model
    }

    /// Safe to call often: one fetch at a time; each alert is posted once (AlertsCursor).
    func fetch() async {
        guard let model, !running, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        running = true
        defer { running = false }
        do {
            var batch = try await model.client().alerts(since: cursor.since)
            // The first fetch after install starts from now: old alerts already reached the user through Bark or the
            // app's own earlier copy, and a pile of stale notifications helps no one.
            let firstRun = cursor.since == nil
            repeat {
                let fresh = cursor.take(batch.alerts)
                save()
                if !firstRun {
                    for var alert in fresh {
                        // Expired, or late inside quiet hours: posted passive, never dropped (AlertPostingPolicy, lead review of heart).
                        guard let kind = AlertPostingPolicy.kind(for: alert, now: Date(), quietHours: batch.quietHours) else { continue }
                        alert.kind = kind
                        await AmikaNotifications.shared.post(alert)
                    }
                }
                guard batch.alerts.count == 50 else { break }
                batch = try await model.client().alerts(since: cursor.since)
            } while true
            if firstRun {
                cursor.startIfNeeded(at: Date())
                save()
            }
        } catch {
            // The Bridge is away: the next launch, refresh or hourly wake asks again (nothing is lost, `since` holds).
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(cursor) { UserDefaults.standard.set(data, forKey: Self.cursorKey) }
    }

    func wipe() {
        cursor = AlertsCursor()
        UserDefaults.standard.removeObject(forKey: Self.cursorKey)
    }
}
