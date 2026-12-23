import Foundation

// docs/briefs/reach.md step 2: a call, a text or a route asked from the Watch. The iPhone cannot bring up its call
// prompt, its message sheet or Maps while it is locked in a pocket, so it hands the Watch what to open and the Watch
// asks the person there: WKApplication.openSystemURL(_:) for tel: and sms: ("Use this method to initiate phone calls
// or send messages... the user can choose whether to continue", Apple's docs), MKMapItem.openInMaps for a route.
// One additive message type, as habits' are: an older build reads it as `.unknown(type:)` and ignores it.
// Nothing is dialed or sent by this: the Watch shows the system's own confirm, and only for a fresh link.

public enum ReachLinkMessage: Sendable, Equatable {
    public enum Mode: String, Sendable { case drive, walk, transit }

    /// iPhone -> Watch: ask them to call this number.
    case call(id: String, timestamp: TimeInterval, number: String)
    /// iPhone -> Watch: a text to this number, in their words, for their Send.
    case message(id: String, timestamp: TimeInterval, number: String, body: String)
    /// iPhone -> Watch: Maps with the way to this place.
    case maps(id: String, timestamp: TimeInterval, name: String, latitude: Double, longitude: Double, mode: Mode)

    public static let types: Set<String> = ["reach_call", "reach_message", "reach_maps"]
    /// The Watch opens a link only this fresh: an old one (queued while out of reach) opens nothing.
    public static let fresh: TimeInterval = 45

    public var type: String {
        switch self {
        case .call: "reach_call"
        case .message: "reach_message"
        case .maps: "reach_maps"
        }
    }

    public var timestamp: TimeInterval {
        switch self {
        case .call(_, let ts, _), .message(_, let ts, _, _), .maps(_, let ts, _, _, _, _): ts
        }
    }

    var fields: [String: Any] {
        switch self {
        case .call(let id, let ts, let number): ["id": id, "timestamp": ts, "number": number]
        case .message(let id, let ts, let number, let body): ["id": id, "timestamp": ts, "number": number, "body": body]
        case .maps(let id, let ts, let name, let lat, let lon, let mode):
            ["id": id, "timestamp": ts, "name": name, "latitude": lat, "longitude": lon, "mode": mode.rawValue]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        guard let id = d["id"] as? String, !id.isEmpty else { return nil }
        let ts = (d["timestamp"] as? NSNumber)?.doubleValue ?? 0
        switch type {
        case "reach_call":
            guard let number = (d["number"] as? String).flatMap(Self.digits) else { return nil }
            self = .call(id: id, timestamp: ts, number: number)
        case "reach_message":
            guard let number = (d["number"] as? String).flatMap(Self.digits) else { return nil }
            self = .message(id: id, timestamp: ts, number: number, body: String((d["body"] as? String ?? "").prefix(HandsCompose.maxBody)))
        case "reach_maps":
            guard let lat = (d["latitude"] as? NSNumber)?.doubleValue, let lon = (d["longitude"] as? NSNumber)?.doubleValue,
                  (-90...90).contains(lat), (-180...180).contains(lon) else { return nil }
            self = .maps(id: id, timestamp: ts, name: String((d["name"] as? String ?? "").prefix(60)), latitude: lat, longitude: lon,
                         mode: Mode(rawValue: d["mode"] as? String ?? "") ?? .drive)
        default: return nil
        }
    }

    /// A phone number as a link takes it: digits and a leading plus, three digits at least. Anything else is no number.
    public static func digits(_ raw: String) -> String? {
        let allowed = CharacterSet(charactersIn: "0123456789+ -().")
        guard raw.unicodeScalars.allSatisfy(allowed.contains) else { return nil }
        let kept = raw.filter(\.isNumber)
        guard (3...15).contains(kept.count) else { return nil }
        return (raw.trimmingCharacters(in: .whitespaces).hasPrefix("+") ? "+" : "") + kept
    }

    /// Whether the Watch may open it now: fresh, and not from the future.
    public func opens(at now: TimeInterval) -> Bool { now - timestamp <= Self.fresh && timestamp - now <= 5 }

    /// The system link the Watch opens for a call or a text; nil for a route (Maps takes the place itself). Only a
    /// tel: or sms: link to digits is ever built.
    public var link: URL? {
        switch self {
        case .call(_, _, let number): return Self.digits(number).flatMap { URL(string: "tel:\($0)") }
        case .message(_, _, let number, let body):
            guard let to = Self.digits(number) else { return nil }
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            let words = body.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
            return URL(string: words.isEmpty ? "sms:\(to)" : "sms:\(to)&body=\(words)")
        case .maps: return nil
        }
    }
}
