import Foundation

// Whether the iPhone may talk to a Bridge at all (the app review's privacy finding A): with no Mac ever paired, the
// app's Bridge address defaulted to http://192.168.1.10:8000 and its client had no paired guard, so a turn could POST
// his words in plain HTTP to whatever device answered at that address on his Wi-Fi. A request goes out only to an
// address he saved (pairing, or Settings' Save) with a key from pairing; the example address is hint text only.

public enum BridgePairing {
    /// The example address the Bridge fields show as hint text. Never an address a request goes to.
    public static let hint = "http://192.168.1.10:8000"
    /// Why nothing went out: read as "the Mac is away", so the turn is answered on this iPhone.
    public static let notPaired = "No Mac is paired with this iPhone"

    /// The address requests may go to: the one he saved, with a key, else nil. `saved` is what Save or pairing wrote
    /// (UserDefaults "amika.bridgeURL"), not what the field holds while he types.
    public static func address(saved: String?, apiKey: String) -> URL? {
        let saved = saved?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !saved.isEmpty, !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let url = URL(string: saved), let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              url.host?.isEmpty == false else { return nil }
        return url
    }

    /// A Mac's address was saved here, whether or not its key can be read now (before the first unlock after a restart
    /// the Keychain gives none): what decides that turns may wait for a Mac. "Paired" (what the app shows) needs both.
    public static func isSetUp(saved: String?) -> Bool {
        !(saved ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public static func isPaired(saved: String?, apiKey: String) -> Bool { address(saved: saved, apiKey: apiKey) != nil }

    /// A client for the saved Bridge, or `BridgeError.unreachable(notPaired)` before anything is sent.
    public static func client(saved: String?, apiKey: String, transport: HTTPTransport) throws -> BridgeClient {
        guard let url = address(saved: saved, apiKey: apiKey) else { throw BridgeError.unreachable(notPaired) }
        return try BridgeClient(baseURL: url, apiKey: apiKey, transport: transport)
    }
}
