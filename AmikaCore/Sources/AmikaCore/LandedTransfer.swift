import Foundation

// A transfer the background session finished while nothing waited for it (fable-review-app item 9). iOS deletes the
// file at `location` when the delegate callback returns, and before this the app moved it to tmp/ModelTransfers and
// remembered it only in memory: if the app ended before the next start(), the 2.5 GB download began again. Now the
// callback moves the file into Application Support/PhoneModels/landed (not tmp, which iOS may purge) and writes a
// record next to it, atomically, before it returns. The next transfer call takes the record; ModelFetcher then puts the
// bytes in its .part file and checks the SHA-256 as for any transfer, so a wrong or partial file is never used.
// A transfer cut short with resume data and no one waiting keeps that resume data the same way.
// Not measured on a device: whether iOS relaunches the app for the session's events after it ended.

public struct LandedTransferStore: Sendable {
    public let directory: URL
    private let seal: @Sendable (URL) throws -> Void

    struct Record: Codable, Equatable {
        var file: String?
        var startsAt: Int
        var finalURL: URL?
        var resumeData: Data?
        /// Bytes the resume data stands for.
        var bytes: Int?
    }

    public init(directory: URL, seal: @escaping @Sendable (URL) throws -> Void = { _ in }) {
        self.directory = directory
        self.seal = seal
    }

    var recordURL: URL { directory.appendingPathComponent("landed.json") }

    /// Inside didFinishDownloadingTo: moves the finished file here and records it before the callback returns.
    /// Replaces any earlier record (and its file): only the newest transfer counts.
    public func keep(file location: URL, startsAt: Int, finalURL: URL?) throws -> ModelTransfer {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        discard()
        sweep(keeping: nil)
        let kept = directory.appendingPathComponent(UUID().uuidString)
        try fm.moveItem(at: location, to: kept)
        try? seal(kept)
        try write(Record(file: kept.lastPathComponent, startsAt: startsAt, finalURL: finalURL, resumeData: nil))
        return ModelTransfer(file: kept, startsAt: startsAt, finalURL: finalURL)
    }

    /// A transfer cut short while no one waited: its resume data, for the next start.
    public func keepInterrupted(resumeData: Data, bytes: Int? = nil) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        discard()
        sweep(keeping: nil)
        try write(Record(file: nil, startsAt: 0, finalURL: nil, resumeData: resumeData, bytes: bytes))
    }

    /// Bytes the kept transfer holds (0 when not known), without taking it; nil when there is none.
    public func held() -> Int? {
        guard let data = try? Data(contentsOf: recordURL),
              let record = try? JSONDecoder().decode(Record.self, from: data) else { return nil }
        guard let name = record.file else { return record.resumeData == nil ? nil : record.bytes ?? 0 }
        let path = directory.appendingPathComponent(name).path
        return (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue
    }

    /// The kept transfer, once; the record goes. Nil when there is none, or its file is gone (already used, or removed
    /// with the model files). Every other file in the folder goes: one taken earlier whose app ended before the model
    /// was put together has no record, and would otherwise stay (up to 2.5 GB).
    public func take() -> Result<ModelTransfer, ModelTransportError>? {
        guard let data = try? Data(contentsOf: recordURL),
              let record = try? JSONDecoder().decode(Record.self, from: data) else {
            try? FileManager.default.removeItem(at: recordURL)
            sweep(keeping: nil)
            return nil
        }
        try? FileManager.default.removeItem(at: recordURL)
        sweep(keeping: record.file)
        if let name = record.file {
            let file = directory.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: file.path) else { return nil }
            return .success(ModelTransfer(file: file, startsAt: record.startsAt, finalURL: record.finalURL))
        }
        if let resume = record.resumeData { return .failure(.interrupted(resumeData: resume)) }
        return nil
    }

    /// Drops the record and any file it names.
    public func discard() {
        if let data = try? Data(contentsOf: recordURL),
           let record = try? JSONDecoder().decode(Record.self, from: data), let name = record.file {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
        try? FileManager.default.removeItem(at: recordURL)
    }

    /// Removes every file here but the record and `name`.
    func sweep(keeping name: String?) {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: directory.path) else { return }
        for other in names where other != "landed.json" && other != name {
            try? fm.removeItem(at: directory.appendingPathComponent(other))
        }
    }

    private func write(_ record: Record) throws {
        try JSONEncoder().encode(record).write(to: recordURL, options: .atomic)
        try? seal(recordURL)
    }
}
