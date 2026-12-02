import Foundation

// Sideload expiry (spec 16.14): an app installed from Xcode with a free Apple ID stops opening after 7 days.
// Phone Settings warns 1 day before. The date comes from the app's own `embedded.mobileprovision`.

/// The parts of a provisioning profile the warning needs.
public struct ProvisioningProfile: Sendable, Equatable {
    public var name: String?
    public var teamName: String?
    public var creationDate: Date
    public var expirationDate: Date

    public init(name: String? = nil, teamName: String? = nil, creationDate: Date, expirationDate: Date) {
        self.name = name
        self.teamName = teamName
        self.creationDate = creationDate
        self.expirationDate = expirationDate
    }

    /// A free Apple ID's profile lives 7 days; a paid account's about a year. (A day of margin.)
    public var isFreeAccount: Bool { expirationDate.timeIntervalSince(creationDate) <= 8 * 86_400 }

    /// Reads an `embedded.mobileprovision`: a signed (CMS) file with an XML property list inside. Only that property
    /// list is read; the signature is not checked (it is the app's own bundle file). nil if there is none, as in a
    /// build without a profile (Simulator); whether App Store or TestFlight builds carry one was not checked.
    public static func parse(_ data: Data) -> ProvisioningProfile? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex)
        else { return nil }
        let xml = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil) as? [String: Any],
              let created = plist["CreationDate"] as? Date, let expires = plist["ExpirationDate"] as? Date
        else { return nil }
        return ProvisioningProfile(name: plist["Name"] as? String, teamName: plist["TeamName"] as? String,
                                   creationDate: created, expirationDate: expires)
    }
}

public enum SideloadExpiry {
    /// Spec 16.14: "Show expiry warning in Phone Settings 1 day before expiry."
    public static let warningWindow: TimeInterval = 86_400

    public enum Status: Sendable, Equatable {
        /// No profile found: nothing to warn about.
        case unknown
        case ok(expiresAt: Date)
        /// Within the last day; the text for Phone Settings.
        case expiringSoon(warning: String)
        case expired
    }

    public static func status(expiresAt: Date?, now: Date) -> Status {
        guard let expiresAt else { return .unknown }
        let remaining = expiresAt.timeIntervalSince(now)
        if remaining <= 0 { return .expired }
        guard remaining <= warningWindow else { return .ok(expiresAt: expiresAt) }
        let left = remaining >= 3600 ? "\(Int(remaining / 3600)) h" : "\(max(1, Int((remaining / 60).rounded(.up)))) min"
        return .expiringSoon(warning: "Amika expires in \(left) - Re-sideload from Xcode")
    }

    /// The warning line, or nil.
    public static func warning(expiresAt: Date?, now: Date) -> String? {
        if case .expiringSoon(let text) = status(expiresAt: expiresAt, now: now) { return text }
        return nil
    }
}
