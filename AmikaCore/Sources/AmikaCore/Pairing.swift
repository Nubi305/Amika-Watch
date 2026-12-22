import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Pair by QR (docs/V15_DESIGN.md section 4, steal list #30). The PC shows
// `amika://pair?v=1&n=<bridge name>&u=<url1>,<url2>&t=<token>`; the iPhone scans it, tries each URL in order with
// `POST /pair/verify {token, device_name}`, and gets `{api_key, bridge_name, urls}` once. The key is never in the QR.

/// A scanned pairing code, checked before anything is sent anywhere.
public struct PairingLink: Equatable, Sendable {
    public static let supportedVersion = 1
    public static let maxLength = 2048

    public let version: Int
    public let bridgeName: String
    /// The URLs the iPhone may use, in the Bridge's order, with any that BridgeURLPolicy refuses already removed.
    public let urls: [URL]
    public let token: String
    /// URLs from the code that were left out (e.g. plain HTTP to a public host), so the UI can say so.
    public let skipped: [String]

    public enum ParseError: Error, Equatable, Sendable {
        case notAmikaCode
        case tooNew(Int)
        case missingToken
        case noUsableURL

        public var userMessage: String {
            switch self {
            case .notAmikaCode: "That's not an Amika pairing code. On the Mac, open http://localhost:8000/pair"
            case .tooNew: "This Bridge is newer than the app - update Amika on your iPhone"
            case .missingToken: "The pairing code is damaged - make a new one on the Mac"
            case .noUsableURL: "The code has no address this iPhone can use - check the Bridge's network, or enter it by hand"
            }
        }
    }

    public static func parse(_ text: String) throws(ParseError) -> PairingLink {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= maxLength, let parts = URLComponents(string: trimmed),
              parts.scheme?.lowercased() == "amika", parts.host?.lowercased() == "pair" else { throw .notAmikaCode }
        // Read the raw (still percent-encoded) fields: a literal comma in `u` separates URLs, an encoded one (%2C)
        // belongs to a URL, so split first and decode each part after.
        var fields: [String: String] = [:]
        for item in parts.percentEncodedQueryItems ?? [] where fields[item.name] == nil { fields[item.name] = item.value ?? "" }
        guard let versionText = fields["v"], let version = Int(versionText), version >= 1 else { throw .notAmikaCode }
        guard version <= supportedVersion else { throw .tooNew(version) }
        guard let token = fields["t"]?.removingPercentEncoding, isToken(token) else { throw .missingToken }

        let (urls, skipped) = usableURLs(fields["u"] ?? "")
        guard !urls.isEmpty else { throw .noUsableURL }
        let decodedName = (fields["n"] ?? "").replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? ""
        let name = String(decodedName.filter { !$0.isNewline }.prefix(64)).trimmingCharacters(in: .whitespaces)
        return PairingLink(version: version, bridgeName: name.isEmpty ? "Amika Bridge" : name, urls: urls, token: token, skipped: skipped)
    }

    /// The Bridge's URL list (`u` in the QR and in the Bonjour TXT record): comma-separated, each percent-encoded.
    /// Keeps the order; leaves out what BridgeURLPolicy refuses, URLs with credentials, queries or fragments.
    static func usableURLs(_ list: String) -> (urls: [URL], skipped: [String]) {
        var urls: [URL] = []
        var skipped: [String] = []
        for encoded in list.split(separator: ",").map(String.init) where !encoded.isEmpty {
            let raw = encoded.removingPercentEncoding ?? encoded
            guard let url = URL(string: raw), url.query == nil, url.fragment == nil, url.user == nil else {
                skipped.append(raw)
                continue
            }
            if case .rejected = BridgeURLPolicy.check(url) { skipped.append(raw); continue }
            if !urls.contains(url) { urls.append(url) }
        }
        return (urls, skipped)
    }

    /// base64url, 16-64 characters (the Bridge sends 22: 128 bits).
    static func isToken(_ text: String) -> Bool {
        (16...64).contains(text.count) && text.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "-" || $0 == "_"
        }
    }
}

public struct PairVerifyRequest: Codable, Equatable, Sendable {
    public var token: String
    public var deviceName: String

    public init(token: String, deviceName: String) {
        self.token = token
        self.deviceName = String(deviceName.prefix(64))
    }

    enum CodingKeys: String, CodingKey {
        case token
        case deviceName = "device_name"
    }
}

public struct PairVerifyResponse: Codable, Equatable, Sendable {
    public var apiKey: String
    public var bridgeName: String
    public var urls: [String]

    enum CodingKeys: String, CodingKey {
        case apiKey = "api_key"
        case bridgeName = "bridge_name"
        case urls
    }
}

/// What pairing gives the app to save: the URL that answered, the key (for the Keychain), and the Bridge's name.
public struct PairingResult: Equatable, Sendable {
    public let bridgeURL: URL
    public let apiKey: String
    public let bridgeName: String
    /// BridgeURLPolicy's warning for the chosen URL (plain HTTP on the LAN), if any.
    public let warning: String?
}

public enum PairingError: Error, Equatable, Sendable {
    /// The Bridge said the code is wrong, used or expired.
    case codeExpired
    /// Too many wrong codes or keys from this phone: blocked for 10 minutes.
    case rateLimited
    /// No URL in the code answered; each entry is the URL that was tried.
    case unreachable([String])
    case invalidResponse

    public var userMessage: String {
        switch self {
        case .codeExpired: "That code was already used or has expired - make a new one on the Mac"
        case .rateLimited: "Too many wrong codes - Bridge blocked this phone for 10 minutes"
        case .unreachable: "Couldn't reach the Bridge - is the iPhone on the same Wi-Fi as the Mac?"
        case .invalidResponse: "Bridge sent something unexpected - Update the Bridge"
        }
    }
}

/// Tries each URL of the code in order. A URL that cannot be reached moves on to the next one; an answer from the
/// Bridge (right or wrong code) ends the search, because every URL leads to the same Bridge and the same token.
public struct Pairer: Sendable {
    private let transport: HTTPTransport
    private let timeout: TimeInterval

    public init(transport: HTTPTransport, timeout: TimeInterval = 5) {
        self.transport = transport
        self.timeout = timeout
    }

    public func pair(_ link: PairingLink, deviceName: String) async throws(PairingError) -> PairingResult {
        let body: Data
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            body = try encoder.encode(PairVerifyRequest(token: link.token, deviceName: deviceName))
        } catch {
            throw .invalidResponse
        }
        var tried: [String] = []
        for base in link.urls {
            tried.append(base.absoluteString)
            let target = base.absoluteString.hasSuffix("/") ? "\(base.absoluteString)pair/verify" : "\(base.absoluteString)/pair/verify"
            guard let url = URL(string: target) else { continue }
            let response: HTTPResponse
            do {
                response = try await transport.send(HTTPRequest(method: "POST", url: url, headers: ["Content-Type": "application/json"],
                                                                body: body, timeout: timeout))
            } catch {
                continue
            }
            switch response.status {
            case 200:
                guard let answer = try? JSONDecoder().decode(PairVerifyResponse.self, from: response.body), !answer.apiKey.isEmpty else {
                    throw .invalidResponse
                }
                var warning: String?
                if case .lanHTTP(let text) = BridgeURLPolicy.check(base) { warning = text }
                let name = answer.bridgeName.isEmpty ? link.bridgeName : answer.bridgeName
                return PairingResult(bridgeURL: base, apiKey: answer.apiKey, bridgeName: name, warning: warning)
            case 401: throw .codeExpired
            case 429: throw .rateLimited
            default: continue  // something else on that address (another program on the port, a captive portal)
            }
        }
        throw .unreachable(tried)
    }
}

/// The pairing step of onboarding and of Settings > Pair Bridge. The onboarding flow itself lives elsewhere; this
/// is only the step's own states, so the screen and the tests share one source of truth.
public enum PairingStep: Equatable, Sendable {
    case scanning
    /// A code was read; the user sees the Bridge name and URLs and confirms before anything is sent.
    case confirm(PairingLink)
    case connecting(PairingLink)
    case paired(PairingResult)
    case failed(String, canRescan: Bool)

    public enum Event: Equatable, Sendable {
        case scanned(String)
        case confirmed
        case cancelled
        case finished(PairingResult)
        case failed(PairingError)
        case cameraDenied
    }

    public func next(_ event: Event) -> PairingStep {
        switch (self, event) {
        case (.scanning, .scanned(let text)):
            do {
                return .confirm(try PairingLink.parse(text))
            } catch {
                return .failed(error.userMessage, canRescan: true)
            }
        case (.scanning, .cameraDenied):
            return .failed("Camera not allowed - enable it in iPhone Settings, or enter the Bridge address by hand", canRescan: false)
        case (.confirm(let link), .confirmed):
            return .connecting(link)
        case (.confirm, .cancelled), (.failed, .cancelled):
            return .scanning
        case (.connecting, .finished(let result)):
            return .paired(result)
        case (.connecting, .failed(let error)):
            return .failed(error.userMessage, canRescan: error != .rateLimited)
        default:
            return self
        }
    }
}

/// Pairing by a code when a Bridge is already paired (inject-guard): the code replaces it, so the screen says which one
/// goes and what the new one will be sent, and asks again. A code can be anyone's: a sticker, a picture in a chat.
public struct PairingReplace: Equatable, Sendable {
    /// The paired Bridge's host, as the screen names it.
    public let current: String
    public let new: String

    /// nil when no Bridge is paired (no address or no key), or the code is for the very Bridge paired now
    /// (BonjourBridge.keepsKey: the same scheme, host and port): then one tap pairs, as before.
    public init?(savedURL: String, hasKey: Bool, link: PairingLink) {
        let saved = savedURL.trimmingCharacters(in: .whitespaces)
        guard hasKey, let host = URL(string: saved)?.host() else { return nil }
        if link.urls.allSatisfy({ BonjourBridge.keepsKey(saved: saved, picked: $0) }) { return nil }
        current = host
        // the name in the code is whoever made it's words: the address is what is true of it
        new = link.urls.first { !BonjourBridge.keepsKey(saved: saved, picked: $0) }?.host() ?? link.bridgeName
    }

    public static let title = "Replace the paired Bridge?"
    public static let button = "Replace It"
    public var warning: String {
        "This iPhone is already paired with \(current). This code replaces it: what you say to Amika and what she reads for "
            + "you will go to \(new) instead. Only go on if you made this code yourself on your Mac."
    }
}

// MARK: - Bonjour (spec 17.5: Bonjour first, QR second, manual third)

/// A Bridge found on the Wi-Fi as `_amika._tcp` (bridge/discovery.py). Its TXT record holds `api` (contract version),
/// `version` (Bridge version) and `u` (URLs, encoded as in the QR); `n` (a name) is optional. No key: after picking
/// one, the user still scans the QR or types the key.
public struct BonjourBridge: Equatable, Hashable, Sendable, Identifiable {
    public static let serviceType = "_amika._tcp"

    public let serviceName: String
    public let name: String
    public let urls: [URL]
    public var id: String { serviceName }

    /// nil when the record is from a newer Bridge, or has no URL this iPhone may use.
    public init?(serviceName: String, txt: [String: String]) {
        guard let version = Int(txt["api"] ?? txt["v"] ?? ""), version >= 1, version <= PairingLink.supportedVersion else { return nil }
        let (urls, _) = PairingLink.usableURLs(txt["u"] ?? "")
        guard !urls.isEmpty else { return nil }
        let name = String((txt["n"] ?? "").filter { !$0.isNewline }.prefix(64)).trimmingCharacters(in: .whitespaces)
        self.serviceName = serviceName
        self.name = name.isEmpty ? serviceName : name
        self.urls = urls
    }

    /// Whether picking this Bridge may keep the saved API key. The TXT record is untrusted (any device on the Wi-Fi
    /// can advertise "_amika._tcp" with any name), so the key stays only when the picked address is the one already
    /// saved (same scheme, host and port); otherwise the key is cleared and comes from the QR code or by hand.
    public static func keepsKey(saved: String, picked: URL) -> Bool {
        guard let old = URL(string: saved.trimmingCharacters(in: .whitespaces)), let oldHost = old.host(),
              let newHost = picked.host() else { return false }
        func port(_ url: URL) -> Int? { url.port ?? (url.scheme?.lowercased() == "https" ? 443 : 80) }
        return old.scheme?.lowercased() == picked.scheme?.lowercased()
            && oldHost.lowercased() == newHost.lowercased()
            && port(old) == port(picked)
    }
}

/// What the "Find your Bridge" section shows while browsing.
public enum BridgeDiscovery: Equatable, Sendable {
    /// Seconds to wait before saying nothing was found.
    public static let patience: TimeInterval = 6
    /// One short text each: as one text it was taller than the space between the bars at the largest size (1333 pt,
    /// probe runs 47538123209 and 47550242118), and Apple's audit called it clipped. Each stays under `maxParagraph`.
    public static let blockedHelpParagraphs = [
        "Bonjour blocked? Some routers and guest Wi-Fi hide other devices.",
        "Check the iPhone is on the same Wi-Fi as the Mac.",
        "Allow Local Network for Amika in iPhone Settings > Privacy.",
        "Or scan the QR code, or enter the address by hand.",
    ]
    public static var blockedHelp: String { blockedHelpParagraphs.joined(separator: " ") }
    /// The longest paragraph a screen shows as one text (about six lines at the largest accessibility size).
    public static let maxParagraph = 66

    case searching
    case found([BonjourBridge])
    /// Nothing after `patience` seconds, or the browser failed: show blockedHelp; QR and manual stay below.
    case nothingFound
    /// The user said no to Local Network access.
    case denied

    public static func state(found: [BonjourBridge], elapsed: TimeInterval, failed: Bool, denied: Bool) -> BridgeDiscovery {
        if !found.isEmpty { return .found(found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) }
        if denied { return .denied }
        if failed || elapsed >= patience { return .nothingFound }
        return .searching
    }
}
