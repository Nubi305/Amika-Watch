import Foundation

/// Keeps the Bridge's copy of the settings in step with the iPhone's (spec 16.8: the iPhone is the source of truth;
/// the Bridge needs quiet hours for alerts, which inboxes to read and the Health Context opt-in).
///
/// Pure, so the rules are tested off-device. The app asks `next(for:)` what to POST, then reports `sent` or `failed`:
/// - one POST per change, never two at once (a change made while one is in flight goes out after it, so the Bridge
///   never ends on the older copy);
/// - nothing is sent while the Bridge already has this copy, so the 5-minute health check costs no extra request;
/// - a failed POST is tried again at the next change or health check;
/// - a Bridge that may have forgotten (it came back after being unreachable, its URL or key changed, or it answered
///   409 `health_context_off`) gets the settings again after `forget()`.
public struct BridgeSettingsSync: Sendable, Equatable {
    public private(set) var acknowledged: BridgeSettings?
    public private(set) var inFlight: BridgeSettings?
    private var lastReachable: Bool?

    public init() {}

    /// What to POST now, or nil (the Bridge has it, or a POST is still in flight).
    public mutating func next(for settings: AmikaSettings) -> BridgeSettings? {
        guard inFlight == nil else { return nil }
        let wanted = BridgeSettings(settings)
        guard wanted != acknowledged else { return nil }
        inFlight = wanted
        return wanted
    }

    /// The Bridge answered 200 to `copy`.
    public mutating func sent(_ copy: BridgeSettings) {
        if inFlight == copy { inFlight = nil }
        acknowledged = copy
    }

    /// The POST of `copy` failed; it is tried again next time.
    public mutating func failed(_ copy: BridgeSettings) {
        if inFlight == copy { inFlight = nil }
    }

    /// The Bridge may no longer hold our copy: send it again at the next chance.
    public mutating func forget() { acknowledged = nil }

    /// Each health check: a Bridge that answers again after not answering may have restarted without our copy.
    public mutating func health(reachable: Bool) {
        if reachable && lastReachable == false { forget() }
        lastReachable = reachable
    }
}
