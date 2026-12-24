import Foundation

/// The last checkup reports on this iPhone (docs/briefs/checkup.md item 2): the newest 5, in one file in Application
/// Support, kept out of backups by the app. Delete All removes them (and Settings' own Delete). Each keeps its time for
/// the list on screen and for "since the last checkup"; the time is never in the shared text.
public final class CheckupStore: @unchecked Sendable {
    public struct Entry: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var at: Date
        public var report: CheckupReport
        public init(id: String, at: Date, report: CheckupReport) { (self.id, self.at, self.report) = (id, at, report) }
    }

    public static let kept = 5
    public static let fileName = "checkups.json"

    public let file: URL
    private let lock = NSLock()

    public init(folder: URL) { file = folder.appendingPathComponent(Self.fileName) }

    /// Newest first.
    public func entries() -> [Entry] {
        lock.lock(); defer { lock.unlock() }
        return readLocked()
    }

    /// The last whole checkup ("since the last checkup" counts from it; a run of her hands alone is not one).
    public var lastAt: Date? { entries().first { $0.report.handsOnly != true }?.at }

    /// The newest row of each thing her hands do, from the reports kept here (HandsCan).
    public var proofs: [HandsProof] {
        var newest: [HandsAbility: HandsProof] = [:]
        for proof in entries().flatMap(\.report.hands) where newest[proof.ability] == nil { newest[proof.ability] = proof }
        return HandsAbility.allCases.compactMap { newest[$0] }
    }

    @discardableResult
    public func add(_ report: CheckupReport, at: Date, id: String = UUID().uuidString) -> [Entry] {
        lock.lock(); defer { lock.unlock() }
        let all = Array(([Entry(id: id, at: at, report: report)] + readLocked()).prefix(Self.kept))
        if let data = try? JSONEncoder().encode(all) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        return all
    }

    public func deleteAll() {
        lock.lock(); defer { lock.unlock() }
        try? FileManager.default.removeItem(at: file)
    }

    private func readLocked() -> [Entry] {
        guard let data = try? Data(contentsOf: file), let all = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return all.sorted { $0.at > $1.at }
    }
}
