// docs/briefs/crash-proof.md, crash-audit item 12: a cache that holds at most `capBytes`, dropping what was used
// longest ago. The pack's decoded images (Shared AliveImageCache) were kept without a limit, and watchOS has no
// memory warning to empty them: a large pack's faces stayed decoded until the Watch ended the app.

public struct ByteLRU<Key: Hashable, Value> {
    public let capBytes: Int
    private var kept: [Key: (value: Value, bytes: Int, used: UInt64)] = [:]
    private var tick: UInt64 = 0
    /// What it holds now, bytes.
    public private(set) var bytes = 0

    public init(capBytes: Int) { self.capBytes = max(0, capBytes) }

    public var count: Int { kept.count }

    /// The value for `key`, marked as just used.
    public mutating func value(_ key: Key) -> Value? {
        guard let entry = kept[key] else { return nil }
        tick &+= 1
        kept[key] = (entry.value, entry.bytes, tick)
        return entry.value
    }

    /// Keeps `value` (`bytes` its decoded size), then drops the least recently used until it is within the cap. A value
    /// larger than the whole cap is kept alone, so the face being drawn is never dropped while it draws.
    public mutating func insert(_ key: Key, _ value: Value, bytes: Int) {
        let size = max(0, bytes)
        if let old = kept[key] { self.bytes -= old.bytes }
        tick &+= 1
        kept[key] = (value, size, tick)
        self.bytes += size
        while self.bytes > capBytes, kept.count > 1,
              let oldest = kept.min(by: { $0.value.used < $1.value.used })?.key, oldest != key {
            self.bytes -= kept[oldest]?.bytes ?? 0
            kept[oldest] = nil
        }
    }

    public mutating func removeAll() {
        kept.removeAll()
        bytes = 0
    }
}
