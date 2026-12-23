// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import os

/// Spec 16.12 / 21.1: the apps log through os.Logger, never print. One subsystem per app (its bundle identifier), one
/// category per area. Rule for every call: states, counts, error codes and message types are `.public`; anything the
/// user or Amika wrote, a name, an address or a URL is `.private` (the default for strings) or not logged at all.
enum AmikaLog {
    static let subsystem = Bundle.main.bundleIdentifier ?? "amikawatch"
    /// WatchConnectivity: activation, reachability, failed sends, the retry queue.
    static let link = Logger(subsystem: subsystem, category: "watchconnectivity")
    /// NWPathMonitor and the public Wi-Fi check.
    static let network = Logger(subsystem: subsystem, category: "network")
    /// Her art pack: what a pack holds that this app leaves out.
    static let art = Logger(subsystem: subsystem, category: "art")
    /// Bridge health checks and their backoff.
    static let bridge = Logger(subsystem: subsystem, category: "bridge")
    /// Launch, crash marker, storage.
    static let app = Logger(subsystem: subsystem, category: "app")

    /// The errorHandler for WCSession.sendMessage (spec 22.5: every one logs). Built here, outside any actor, on
    /// purpose: WCSession calls it on a background queue, and a closure literal written inside a @MainActor class is
    /// taken as main-actor code by Swift 6 and traps there (review v15-resilience B1). `then` runs on that queue too.
    nonisolated static func sendFailed(_ what: String, then: (@Sendable (Error) -> Void)? = nil) -> @Sendable (Error) -> Void {
        { error in
            link.error("sendMessage \(what, privacy: .public) failed: code \((error as NSError).code, privacy: .public)")
            then?(error)
        }
    }
}
