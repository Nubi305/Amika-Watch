import AmikaCore
import Foundation

/// A deterministic random source (SplitMix64), so a seeded simulation repeats exactly.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// Uniform in [0, 1).
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

/// One direction of a message link: messages leave one after another (throughput), then fly (latency ± jitter);
/// some are lost. All numbers are assumptions, stated in the report next to every result.
public struct LinkModel: Codable, Sendable, Equatable {
    public var latencyMs: Double
    public var jitterMs: Double
    public var bytesPerSecond: Double
    public var loss: Double
    /// Bytes a message costs beyond its audio (keys, ids, plist framing). An estimate.
    public var overheadBytes: Int

    public init(latencyMs: Double, jitterMs: Double = 0, bytesPerSecond: Double, loss: Double = 0, overheadBytes: Int = 250) {
        self.latencyMs = latencyMs
        self.jitterMs = jitterMs
        self.bytesPerSecond = bytesPerSecond
        self.loss = loss
        self.overheadBytes = overheadBytes
    }

    public var summary: String {
        String(format: "%.0f ms ± %.0f ms one way, %.0f KB/s, %.1f%% loss", latencyMs, jitterMs, bytesPerSecond / 1000, loss * 100)
    }
}

/// A serial link in virtual time. `send` returns the arrival time, or nil when the message is lost.
public struct SerialLink: Sendable {
    public let model: LinkModel
    private var freeAt: Double = 0

    public init(model: LinkModel) { self.model = model }

    public mutating func send(at time: Double, bytes: Int, rng: inout SeededRandom) -> Double? {
        let start = max(time, freeAt)
        let wire = Double(bytes + model.overheadBytes) / model.bytesPerSecond
        freeAt = start + wire
        let jitter = model.jitterMs > 0 ? (rng.unit() * 2 - 1) * model.jitterMs / 1000 : 0
        let lost = model.loss > 0 && rng.unit() < model.loss
        return lost ? nil : freeAt + max(0, model.latencyMs / 1000 + jitter)
    }
}

/// The whole chain's link assumptions.
public struct LinkProfile: Codable, Sendable, Equatable {
    public var name: String
    /// Watch -> iPhone (WatchConnectivity sendMessage).
    public var up: LinkModel
    /// iPhone -> Watch.
    public var down: LinkModel
    /// iPhone <-> Bridge on home Wi-Fi: round trip and throughput each way (added around a real localhost HTTP call).
    public var lanRttMs: Double
    public var lanUpBytesPerSecond: Double
    public var lanDownBytesPerSecond: Double

    public var summary: String {
        "Watch->iPhone \(up.summary); iPhone->Watch \(down.summary); LAN RTT \(Int(lanRttMs)) ms, "
            + String(format: "%.1f MB/s up, %.1f MB/s down", lanUpBytesPerSecond / 1e6, lanDownBytesPerSecond / 1e6)
    }

    static func wc(_ kbps: Double, latency: Double, jitter: Double, loss: Double) -> LinkModel {
        LinkModel(latencyMs: latency, jitterMs: jitter, bytesPerSecond: kbps * 1000, loss: loss)
    }

    /// Assumed typical: WatchConnectivity ~60 ms one way, 120 KB/s; Wi-Fi LAN 4 ms RTT, 2.5 MB/s. Not measured.
    public static let lan = LinkProfile(name: "lan", up: wc(120, latency: 60, jitter: 20, loss: 0),
                                        down: wc(120, latency: 60, jitter: 20, loss: 0),
                                        lanRttMs: 4, lanUpBytesPerSecond: 2_500_000, lanDownBytesPerSecond: 2_500_000)
    /// Same, with 2% of WatchConnectivity messages lost.
    public static let lossy = LinkProfile(name: "lossy", up: wc(120, latency: 60, jitter: 20, loss: 0.02),
                                          down: wc(120, latency: 60, jitter: 20, loss: 0.02),
                                          lanRttMs: 4, lanUpBytesPerSecond: 2_500_000, lanDownBytesPerSecond: 2_500_000)
    /// A slow Bluetooth-only link: 40 KB/s, below the 48 KB/s the mic produces.
    public static let slow = LinkProfile(name: "slow", up: wc(40, latency: 90, jitter: 30, loss: 0),
                                         down: wc(40, latency: 90, jitter: 30, loss: 0),
                                         lanRttMs: 4, lanUpBytesPerSecond: 2_500_000, lanDownBytesPerSecond: 2_500_000)
    /// CI gate: no jitter, a fixed seed decides the losses.
    public static let ci = LinkProfile(name: "ci", up: wc(120, latency: 60, jitter: 0, loss: 0),
                                       down: wc(120, latency: 60, jitter: 0, loss: 0),
                                       lanRttMs: 4, lanUpBytesPerSecond: 2_500_000, lanDownBytesPerSecond: 2_500_000)
    public static let ciLossy = LinkProfile(name: "ci-lossy", up: wc(120, latency: 60, jitter: 0, loss: 0.05),
                                            down: wc(120, latency: 60, jitter: 0, loss: 0.05),
                                            lanRttMs: 4, lanUpBytesPerSecond: 2_500_000, lanDownBytesPerSecond: 2_500_000)

    public static let all = [lan, lossy, slow, ci, ciLossy]
}
