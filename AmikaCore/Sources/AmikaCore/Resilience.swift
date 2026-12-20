import Foundation

// Resilience (docs/SPEC_STATUS.md 2.9): what the apps say and do when the network, the Bridge, WatchConnectivity or
// the device itself is not as it should be. Plain values in, the spec's words out; the apps only feed it what
// NWPathMonitor, WCSession and ProcessInfo report (AmikaPhone/Services/PhoneResilience.swift,
// AmikaWatch/Services/WatchResilience.swift). Texts come from ErrorMatrix where a row exists; the others are the
// spec's own lines, each named by its section.

// MARK: - the network path (spec 16.3 Airplane, 16.10 "iPhone WiFi off", 21.4)

/// What NWPath says, as plain values (NWPath itself is Apple-only).
public struct NetworkPathSnapshot: Sendable, Equatable {
    /// `path.status == .satisfied`.
    public var satisfied: Bool
    /// `path.usesInterfaceType(.wifi)`.
    public var wifi: Bool
    /// `path.usesInterfaceType(.cellular)`.
    public var cellular: Bool
    /// `path.usesInterfaceType(.other)`: a VPN tunnel (Tailscale) on the iPhone; the iPhone's link on the Watch.
    public var other: Bool
    /// `!path.availableInterfaces.isEmpty`: with Airplane Mode on (and Wi-Fi not turned back on) there is none.
    public var hasAnyInterface: Bool

    public init(satisfied: Bool, wifi: Bool = false, cellular: Bool = false, other: Bool = false, hasAnyInterface: Bool = true) {
        self.satisfied = satisfied
        self.wifi = wifi
        self.cellular = cellular
        self.other = other
        self.hasAnyInterface = hasAnyInterface
    }
}

public enum NetworkState: String, Sendable, Equatable, CaseIterable {
    /// Before the first path update.
    case unknown
    case wifi, cellular
    /// Online by another way (wired, a tunnel only).
    case other
    /// Spec 16.10 "iPhone WiFi off": no usable path, but a radio is there.
    case noInternet
    /// Spec 16.3: no usable path and no interface at all. iOS has no public Airplane Mode API; this is the sign it
    /// leaves (a Wi-Fi-only iPad with Wi-Fi off looks the same: accepted, the result is the same "offline").
    case airplane

    public static func of(_ path: NetworkPathSnapshot) -> NetworkState {
        guard path.satisfied else { return path.hasAnyInterface ? .noInternet : .airplane }
        if path.wifi { return .wifi }
        if path.cellular { return .cellular }
        return .other
    }

    public var isOffline: Bool { self == .noInternet || self == .airplane }

    /// Spec 21.4: "On cellular, digest fetch = 1/hour."
    public var isCellular: Bool { self == .cellular }

    /// The digest banner's link (DigestBanner.make); nil while online or unknown.
    public var digestLink: DigestLink? {
        switch self {
        case .airplane: .airplane
        case .noInternet: .failed(.iPhoneWiFiOff)
        case .unknown, .wifi, .cellular, .other: nil
        }
    }
}

// MARK: - why the Bridge does not answer (spec 16.10 rows "Bridge down", "PC asleep"; 23.5-f "Bridge sleeping")

public enum BridgeDownCause: String, Sendable, Equatable, CaseIterable {
    /// The iPhone itself is offline: nothing to retry until the network is back.
    case noInternet, airplane
    /// The iPhone is on the home network and the Bridge does not answer: the PC is asleep or off.
    case pcAsleep
    /// Anything else: away from home, the Bridge stopped, a broken answer.
    case offline

    /// `unreachable`: the request got no answer at all (BridgeError.unreachable), as opposed to a bad one.
    /// `onHomeNetwork`: PublicWiFi's verdict is `.home`; nil when it cannot tell.
    public static func of(network: NetworkState, unreachable: Bool, onHomeNetwork: Bool?) -> BridgeDownCause {
        switch network {
        case .airplane: return .airplane
        case .noInternet: return .noInternet
        case .unknown, .wifi, .cellular, .other: break
        }
        return unreachable && onHomeNetwork == true ? .pcAsleep : .offline
    }

    /// Whether checking again on a timer makes sense (spec 16.3 Airplane: "no retry loop").
    public var retriesOnTimer: Bool { self == .pcAsleep || self == .offline }
}

/// When the iPhone asks the Bridge's /health next (spec 17.3: every 5 minutes; spec 16.10 "Bridge down": "Retry every
/// 5 min, backoff"). The delays are ErrorMatrix's `.bridgeDown` policy, so there is one copy of the numbers.
public struct BridgeRetrySchedule: Sendable, Equatable {
    /// Health checks that failed in a row.
    public private(set) var failures = 0

    public init() {}

    public mutating func record(bridgeUp: Bool) {
        failures = bridgeUp ? 0 : failures + 1
    }

    /// Seconds until the next check; nil = no timer, wait for the network to come back.
    public func nextCheck(network: NetworkState) -> TimeInterval? {
        guard !network.isOffline else { return nil }
        let policy = ErrorMatrix.row(.bridgeDown).retry
        guard failures > 0 else { return policy.delay(attempt: 0) }
        return policy.delay(attempt: failures - 1)
    }
}

// MARK: - public Wi-Fi (spec 16.13, 20.1 threat 7)

/// An IPv4 network: "192.168.1.0/24".
public struct IPv4Subnet: Sendable, Equatable {
    public var network: UInt32
    public var prefix: Int

    public init?(address: String, netmask: String) {
        guard let a = IPv4Subnet.parse(address), let m = IPv4Subnet.parse(netmask) else { return nil }
        self.init(address: a, netmask: m)
    }

    /// From the numbers getifaddrs gives (host byte order).
    public init?(address a: UInt32, netmask m: UInt32) {
        let bits = m.nonzeroBitCount
        // A real netmask is ones then zeros.
        guard bits > 0, bits < 32, m == ~UInt32(0) << UInt32(32 - bits) else { return nil }
        network = a & m
        prefix = bits
    }

    /// From its own text form ("192.168.1.0/24").
    public init?(_ text: String) {
        let parts = text.split(separator: "/")
        guard parts.count == 2, let a = IPv4Subnet.parse(String(parts[0])), let bits = Int(parts[1]), (1...31).contains(bits)
        else { return nil }
        let mask = ~UInt32(0) << UInt32(32 - bits)
        network = a & mask
        prefix = bits
    }

    public var text: String {
        let n = network
        return "\(n >> 24 & 255).\(n >> 16 & 255).\(n >> 8 & 255).\(n & 255)/\(prefix)"
    }

    public func contains(_ host: String) -> Bool {
        guard let a = IPv4Subnet.parse(host) else { return false }
        return a & (~UInt32(0) << UInt32(32 - prefix)) == network
    }

    static func parse(_ text: String) -> UInt32? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var value: UInt32 = 0
        for part in parts {
            guard !part.isEmpty, part.count <= 3, part.allSatisfy({ $0.isASCII && $0.isNumber }), let byte = UInt32(part), byte <= 255
            else { return nil }
            value = value << 8 | byte
        }
        return value
    }
}

/// Spec 20.1 threat 7: "If Phone is on public WiFi, Bridge must warn"; spec 16.13: "Never send API key over HTTP on
/// public WiFi." iOS gives an app no network name without an entitlement, so "home" is the Wi-Fi subnet the Bridge
/// last answered on, remembered by the app. Checked on every path change, not only when the URL is typed.
public enum PublicWiFi {
    /// Spec 20.1 threat 7, word for word.
    public static let warning = "You are on public WiFi - Use Tailscale or VPN, not HTTP"
    /// Shown under it in Settings: the way out when the home network itself changed (a new router).
    public static let newRouterHint = "New router at home? Save & Test Connection again."

    public enum Verdict: String, Sendable, Equatable {
        /// HTTPS, not on Wi-Fi, or a VPN tunnel is up: nothing to warn about.
        case notNeeded
        /// The subnet the Bridge last answered on.
        case home
        /// A different Wi-Fi than home (or one the Bridge's address is not on): warn, and send no plain HTTP.
        case publicWiFi
        /// Cannot tell yet (no home remembered, or the Wi-Fi address is not known).
        case unknown
    }

    public static func verdict(bridgeURL: URL?, path: NetworkPathSnapshot, wifiSubnet: IPv4Subnet?, homeSubnet: IPv4Subnet?)
        -> Verdict
    {
        guard let bridgeURL, bridgeURL.scheme?.lowercased() == "http", let host = bridgeURL.host?.lowercased() else {
            return .notNeeded
        }
        guard path.satisfied, path.wifi, !path.other else { return .notNeeded }
        if host == "localhost" || host.hasPrefix("127.") || isTailnet(host) { return .notNeeded }
        guard let wifiSubnet else { return .unknown }
        if let homeSubnet { return wifiSubnet == homeSubnet ? .home : .publicWiFi }
        // No home remembered yet (first set-up, or after Delete All): an address that is not on this Wi-Fi cannot be
        // the Bridge at home; a name (amika.local) or an address on it may be.
        if IPv4Subnet.parse(host) != nil, !wifiSubnet.contains(host) { return .publicWiFi }
        return .unknown
    }

    /// A Tailscale address (100.64.0.0/10) or MagicDNS name: reached only through the tunnel, whatever the Wi-Fi and
    /// however iOS reports the VPN interface (review v15-resilience: `.other` for a VPN is not measured).
    static func isTailnet(_ host: String) -> Bool {
        if host.hasSuffix(".ts.net") { return true }
        guard let address = IPv4Subnet.parse(host) else { return false }
        return address >> 22 == (100 << 2 | 1)
    }

    /// The subnet to remember as home once the Bridge has answered (with the key accepted) over plain HTTP on Wi-Fi.
    public static func homeToRemember(bridgeURL: URL?, path: NetworkPathSnapshot, wifiSubnet: IPv4Subnet?) -> IPv4Subnet? {
        guard bridgeURL?.scheme?.lowercased() == "http", path.satisfied, path.wifi, !path.other else { return nil }
        return wifiSubnet
    }
}

// MARK: - digest fetches on cellular and in Low Power (spec 16.3, 21.4)

/// Spec 21.4: "If Phone is on cellular (not WiFi), fetch digest only on hourly (1/hour)." Spec 16.3 Low Power:
/// "reduce background refresh to 1/hour". A fetch the user asked for always goes.
public enum DigestFetchPolicy {
    public static let limitedInterval: TimeInterval = 3600
    /// A little slack, so the hourly wake (which the system never runs on the second) is not skipped.
    static let slack: TimeInterval = 120

    public static func shouldFetch(now: Date, lastFetch: Date?, network: NetworkState, lowPower: Bool, userAsked: Bool) -> Bool {
        if network.isOffline { return userAsked }  // an automatic fetch would only fail; a tap shows the real error
        guard !userAsked, network.isCellular || lowPower, let lastFetch else { return true }
        return now.timeIntervalSince(lastFetch) >= limitedInterval - slack
    }
}

// MARK: - what the iPhone shows (spec 16.3, 16.10, 23.5)

public enum PhoneLinkText {
    /// Spec 16.3, on both devices.
    public static let lowPower = "Low Power - hourly digest only"
    /// Spec 23.5: "Storage full - Delete old chats" + [Delete All].
    public static let storageFull = "Storage full - Delete old chats"
    public static let storageFullButton = "Delete All"

    /// The line for the Bridge not answering; nil when it answers.
    public static func bridgeDown(_ cause: BridgeDownCause) -> String {
        switch cause {
        case .airplane: DigestBanner.airplane
        case .noInternet: ErrorMatrix.row(.iPhoneWiFiOff).phoneText ?? "No internet"
        case .pcAsleep: ErrorMatrix.row(.pcAsleep).phoneText ?? "PC asleep - Wake PC to talk to Amika"
        case .offline: ErrorMatrix.row(.bridgeDown).phoneText ?? "Bridge offline - Check PC is on"
        }
    }
}

/// Home's words for this person's setup (the gap check, docs/COMPANION_NEXT.md item 7): a person who never paired a
/// Mac never meets Mac or Bridge words outside setup, and nothing says "offline" while her mind on the iPhone can
/// answer. Tested in PhoneOnlyWordingTests.
public enum PhoneOnlyWording {
    /// Home's link banner; nil when nothing should show. No Mac paired: the link is not hers to lose, so nothing.
    /// A Bridge that is simply offline stays the digest's own banner on Home (LinkBanners), as before.
    public static func linkBanner(_ cause: BridgeDownCause?, macPaired: Bool, herMindReady: Bool) -> String? {
        guard macPaired, let cause, cause != .offline else { return nil }
        return herMindReady ? macAway(cause) : PhoneLinkText.bridgeDown(cause)
    }

    /// The Mac can't be reached, and she answers on the iPhone.
    public static func macAway(_ cause: BridgeDownCause) -> String {
        switch cause {
        case .airplane: "Airplane Mode - she answers on this iPhone; the Mac is out of reach"
        case .noInternet: "No internet - she answers on this iPhone; the Mac is out of reach"
        case .pcAsleep: "Mac asleep - she answers on this iPhone"
        case .offline: "Mac out of reach - she answers on this iPhone"
        }
    }

    /// Our Story is the Mac's nightly journal (docs/STORY.md): with no Mac paired there is nothing to show, so Home
    /// leaves the row out instead of "Bridge offline - Check Mac is on".
    public static func showsOurStory(macPaired: Bool) -> Bool { macPaired }

    /// Settings > Lite Amika's "Persona" and "Lite turns queued" rows: Mac concepts, shown only with a Mac.
    public static func showsLiteMacRows(macPaired: Bool) -> Bool { macPaired }

    /// The light-mode line under Chat. A person who never paired a Mac hears no Mac: light mode until her mind is
    /// ready, then nothing.
    public static func liteBanner(_ reason: LiteReason, macPaired: Bool, herMindReady: Bool) -> String? {
        if macPaired { return reason.banner }
        return herMindReady ? nil : "Light mode: short answers on this iPhone until her full mind is ready. No memory or tools."
    }
}

/// What the iPhone knows about its own link, sent to the Watch after each health check and network change.
public struct PhoneLinkReport: Sendable, Equatable {
    public var network: NetworkState
    /// nil while the Bridge answers.
    public var bridgeDown: BridgeDownCause?
    public var lowPower: Bool
    public var timestamp: TimeInterval

    /// Reports can overtake each other (a queued transfer arrives after a newer direct message): the Watch keeps
    /// the newest by the iPhone's own clock.
    public func supersedes(_ held: PhoneLinkReport?) -> Bool {
        guard let held else { return true }
        return timestamp >= held.timestamp
    }

    public init(network: NetworkState, bridgeDown: BridgeDownCause?, lowPower: Bool, timestamp: TimeInterval) {
        self.network = network
        self.bridgeDown = bridgeDown
        self.lowPower = lowPower
        self.timestamp = timestamp
    }
}

// MARK: - what the Watch shows (spec 16.3, 16.10, 17.5, 22.5, 23.5)

/// watch-link step 4: Apple's TN3135 ("Low-level networking on watchOS"), as the rule this app is built to. High-level
/// URLSession works for every app. Low-level networking (NWConnection, URLSessionWebSocketTask/StreamTask, Network
/// framework, Bonjour) works only while the app streams long-form audio, during a CallKit VoIP call (watchOS 9), or for a
/// DeviceDiscoveryUI listener; otherwise an NWConnection waits with ENETDOWN and an NWPathMonitor stays `.unsatisfied`.
/// The simulator never enforces it. Amika's Watch app uses none of it: it talks to the iPhone over WatchConnectivity
/// only (docs/WATCH_NETWORK.md), so the rule matters here for one thing, whether its path reading means anything.
public enum WatchNetworkRule {
    /// Whether a low-level path (and so an NWPathMonitor reading) is open to the app right now.
    public static func lowLevelAllowed(simulator: Bool, longFormAudio: Bool = false, voipCall: Bool = false,
                                       deviceDiscovery: Bool = false) -> Bool {
        simulator || longFormAudio || voipCall || deviceDiscovery
    }

    /// Whether the Watch's NWPathMonitor reading can be trusted. Amika's Talk session (playAndRecord, voiceChat) is
    /// not a long-form audio session and not a CallKit call, so on a real Watch this is false. Not measured on a device.
    public static func pathReadable(simulator: Bool) -> Bool { lowLevelAllowed(simulator: simulator) }

    /// What the Watch app must never use: TN3135's low-level APIs, which fail on a device outside the cases above
    /// (and BSD sockets, which never work). The source scan in WatchNetworkTests holds the app to it.
    public static let bannedInWatchApp = [
        "NWConnection", "NWListener", "NWBrowser", "NWConnectionGroup", "NWProtocolWebSocket",
        "URLSessionWebSocketTask", "webSocketTask(", "URLSessionStreamTask", "streamTask(",
        "CFStreamCreatePairWithSocket", "socket(AF_", "getaddrinfo(",
    ]
}

/// How the Watch itself is online, from its own NWPathMonitor.
public enum WatchOwnPath: String, Sendable, Equatable, CaseIterable {
    case unknown
    /// Through the iPhone (the path's interface is neither Wi-Fi nor cellular): the iPhone is near.
    case viaPhone
    /// On a Wi-Fi network by itself: the iPhone is off or away (spec 17.5 "Watch WiFi Without iPhone").
    case ownWiFi
    /// On its own cellular: the iPhone is far (spec 17.5 "Cellular Watch").
    case ownCellular
    case none

    /// `readable`: whether this Watch's NWPathMonitor can see a path at all (`WatchNetworkRule.pathReadable`). Where
    /// it cannot, TN3135 keeps the monitor `.unsatisfied` whatever the radios do, so an unsatisfied path says nothing
    /// and reads `.unknown`, not `.none`.
    public static func of(_ path: NetworkPathSnapshot, readable: Bool = true) -> WatchOwnPath {
        guard path.satisfied else { return readable ? .none : .unknown }
        if path.cellular { return .ownCellular }
        if path.wifi { return .ownWiFi }
        return .viaPhone
    }
}

public struct WatchLinkInputs: Sendable, Equatable {
    /// WCSession activation failed (spec 22.5 "WCSession not activated").
    public var activationFailed = false
    public var iPhoneReachable = true
    public var ownPath: WatchOwnPath = .unknown
    /// From `bridge_status`.
    public var bridgeConnected = true
    public var openAmikaConnected = true
    /// The iPhone's last report, if it sent one.
    public var phone: PhoneLinkReport?
    /// This Watch's Low Power Mode.
    public var lowPower = false
    /// "1h" (TimeText.ago), or nil when there is no digest.
    public var lastDigestAge: String?
    /// watch-link: "2h" when the iPhone's last link report and bridge status are older than LinkFreshness.maxAge;
    /// their cause is then not shown as current.
    public var statusStaleAge: String?

    public init() {}
}

public enum WatchLinkText {
    public static let iPhoneFar = "iPhone far - Amika offline"  // spec 17.5
    public static let iPhoneOff = "iPhone off - Amika offline"  // spec 17.5
    public static let bridgeSleeping = "Bridge sleeping"  // spec 23.5
    public static let brainDown = "Amika is sleeping - her brain is down"
    public static let queued = "Queued - will send when iPhone connects"  // spec 17.6
    /// A Talk turn that failed for want of the iPhone is not kept (no audio is ever stored): the user says it again.
    public static let talkAgain = "iPhone is back - Tap Talk to say it again"
    /// A queued request that still failed on its one retry (spec 22.5).
    public static let notSent = "Not sent - Open iPhone app to reconnect"
    /// watch-link step 3: a request that may have reached the iPhone (no answer came): never said as sent or not sent.
    public static let unsure = ActionNote.unsure

    /// The line for a request given up on, by its honest outcome.
    public static func gaveUp(_ outcome: ActionOutcome) -> String { outcome == .unknown ? unsure : notSent }
    /// A Look asked for while the iPhone is away: one line, instead of a failure next to a "Queued" banner.
    public static let lookWaiting = "Amika will look when your iPhone is back"
    public static let lookExpired = "Look not taken - iPhone was away too long"
    /// watch-link: the iPhone is in reach but said nothing about the Bridge for over LinkFreshness.maxAge.
    public static func statusOld(_ age: String) -> String { "Status from \(age) ago - open Amika on iPhone" }

    /// The one status line for the link, most serious first; nil when all is well.
    public static func banner(_ i: WatchLinkInputs) -> String? {
        if i.activationFailed { return ErrorMatrix.row(.wcSessionNotActivated).watchText }
        if !i.iPhoneReachable {
            switch i.ownPath {
            case .ownCellular: return i.lastDigestAge.map { "\(iPhoneFar), last digest \($0) ago" } ?? iPhoneFar
            case .ownWiFi: return iPhoneOff
            case .viaPhone: return ErrorMatrix.row(.phoneAppKilled).watchText
            case .none, .unknown: return ErrorMatrix.row(.watchBluetoothDisconnected).watchText
            }
        }
        // watch-link: a report too old to trust is not shown as current, neither "down" nor (by saying nothing) "up".
        if let age = i.statusStaleAge { return statusOld(age) }
        let cause = i.phone?.bridgeDown ?? (i.bridgeConnected ? nil : .offline)
        if let cause {
            switch cause {
            case .airplane: return withAge(DigestBanner.airplane, i.lastDigestAge)
            case .noInternet: return ErrorMatrix.row(.iPhoneWiFiOff).watchMessage(lastDigestAge: i.lastDigestAge)
            case .pcAsleep:
                // With a digest to show: "Bridge sleeping" over it (spec 23.5). With none: the Talk line (spec 16.10).
                return i.lastDigestAge == nil ? ErrorMatrix.row(.pcAsleep).watchText : withAge(bridgeSleeping, i.lastDigestAge)
            case .offline: return ErrorMatrix.row(.bridgeDown).watchMessage(lastDigestAge: i.lastDigestAge)
            }
        }
        if !i.openAmikaConnected { return brainDown }
        if i.lowPower || i.phone?.lowPower == true { return PhoneLinkText.lowPower }
        return nil
    }

    private static func withAge(_ text: String, _ age: String?) -> String {
        age.map { "\(text) - last digest \($0) ago" } ?? text
    }
}

// MARK: - WatchConnectivity as the iPhone sees it (spec 17.6 "Session Activation", 22.1, 22.5)

public struct WatchLinkStatus: Sendable, Equatable {
    public enum Activation: Sendable, Equatable {
        case notStarted
        /// `WCSession.isSupported()` is false.
        case unsupported
        case activated
        /// Activation ended in another state or with an error (WCError code, when there is one).
        case failed(code: Int?)
    }

    public var activation: Activation
    /// `WCSession.isPaired`.
    public var paired: Bool
    /// `WCSession.isWatchAppInstalled`.
    public var watchAppInstalled: Bool
    public var reachable: Bool

    public init(activation: Activation = .notStarted, paired: Bool = false, watchAppInstalled: Bool = false, reachable: Bool = false) {
        self.activation = activation
        self.paired = paired
        self.watchAppInstalled = watchAppInstalled
        self.reachable = reachable
    }

    /// Spec 17.6, word for word.
    public static let activationFailed = "WatchConnectivity failed - restart both apps"
    public static let notPaired = "No Apple Watch is paired with this iPhone"
    public static let appNotInstalled = "Amika is not on the Watch yet - install it from Xcode or the Watch app"

    /// What is wrong, for the Debug screen; nil when the session is up (reachable or not).
    public var problem: String? {
        switch activation {
        case .notStarted, .unsupported: return nil
        case .failed: return Self.activationFailed
        case .activated: break
        }
        if !paired { return Self.notPaired }
        if !watchAppInstalled { return Self.appNotInstalled }
        return nil
    }

    /// Settings > Debug rows, title and value.
    public var rows: [(title: String, value: String)] {
        let state: String
        switch activation {
        case .notStarted: state = "Not started"
        case .unsupported: state = "Not supported on this device"
        case .activated: state = "Activated"
        case .failed(let code): state = code.map { "Failed (error \($0))" } ?? "Failed"
        }
        return [("WatchConnectivity", state), ("Watch paired", paired ? "Yes" : "No"),
                ("Watch app installed", watchAppInstalled ? "Yes" : "No"), ("Watch reachable", reachable ? "Yes" : "No")]
    }
}

/// Whether the Watch may `sendMessage` now (spec 22.1: check before every send; spec 22.5 rows).
public enum WatchSendGuard {
    public enum Decision: Sendable, Equatable {
        case send
        case fail(AmikaFailure)
    }

    public static func decision(activated: Bool, reachable: Bool) -> Decision {
        guard activated else { return .fail(.wcSessionNotActivated) }
        return reachable ? .send : .fail(.iPhoneNotReachable)
    }
}

// MARK: - storage (spec 23.5 "User's iPhone storage full")

public enum StorageCheck {
    /// Below this the app says so before a save fails.
    public static let lowBytes: Int64 = 20 * 1024 * 1024

    public static func isFull(availableBytes: Int64?) -> Bool {
        guard let availableBytes else { return false }
        return availableBytes < lowBytes
    }

    /// A failed write that means "no space": NSFileWriteOutOfSpaceError (Cocoa 640) or ENOSPC / EDQUOT (POSIX 28 / 69).
    public static func isOutOfSpace(domain: String, code: Int) -> Bool {
        (domain == "NSCocoaErrorDomain" && code == 640) || (domain == "NSPOSIXErrorDomain" && (code == 28 || code == 69))
    }
}
