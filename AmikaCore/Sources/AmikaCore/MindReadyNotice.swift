import Foundation

/// "Her mind is ready" shows once per download, however often the app starts (docs/briefs/ship-fix.md 7). Before
/// this the app showed it whenever her mind went from not ready to ready while it ran, and every launch begins
/// not ready until her file has been checked: the notice came back on each launch, days after the download.
///
/// The rule: a download seen running is awaited by its file's checksum, kept across launches; the notice shows
/// when that same file is ready, and the wait is over. A mind that was already there awaits nothing.
public struct MindReadyNotice: Equatable, Sendable {
    /// The download whose end has not been told yet (its file's checksum); kept in the app's defaults.
    public var awaiting: String?

    public init(awaiting: String? = nil) { self.awaiting = awaiting }

    /// One look at her mind's download. True: show the notice now (once: the wait ends with it).
    /// `download`: the chosen mind's file checksum; nil when no mind is offered.
    public mutating func see(ready: Bool, downloading: Bool, download: String?) -> Bool {
        guard let download, !download.isEmpty else { return false }
        if downloading, !ready { awaiting = download }
        guard ready, let awaited = awaiting else { return false }
        awaiting = nil
        return awaited == download  // another mind's download that never ended is not this one's news
    }

    /// Delete All: nothing is awaited.
    public mutating func forget() { awaiting = nil }
}
