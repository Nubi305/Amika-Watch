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
    /// Bridge health checks and their backoff.
    static let bridge = Logger(subsystem: subsystem, category: "bridge")
    /// Launch, crash marker, storage.
    static let app = Logger(subsystem: subsystem, category: "app")
}
