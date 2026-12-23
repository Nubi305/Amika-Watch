import Foundation

/// Her art pack lives in the App Group's folder, which her widgets can read, or in the app's own folder when the build
/// has no group. A pack a build without the group kept would be out of sight once a build has it: she would turn into the
/// glow and ask to be imported again (review-68). So the app reads the better of the two folders at once, and moves the
/// pack to the group once: copied and checked file by file, switched to, checked again, and only then is the old one
/// deleted. Stopped anywhere, one whole pack is left and the next launch finishes.
public enum ArtPackMove {
    public enum Outcome: Sendable, Equatable {
        /// The app's own folder holds no pack, or nothing can be decided yet.
        case nothing
        /// The app's pack is the group's now, and the app's folder is gone.
        case moved
        /// The group's pack was the newer one: the app's older copy is gone.
        case droppedOlder
        /// It could not be copied whole (no space, a damaged file): it stays where it is, and she is drawn from there.
        case failed
    }

    /// Whether the app's own folder is the one to read and write: a pack that is all there beats one that is not, then
    /// the one kept last wins. The same version in both is the group's.
    public static func appFolderWins(app: ArtPackStore, group: ArtPackStore) -> Bool {
        guard let appAt = app.keptAt else { return false }
        guard let groupAt = group.keptAt else { return true }
        let appWhole = app.isWhole, groupWhole = group.isWhole
        guard appWhole == groupWhole else { return appWhole }
        return appWhole && app.installed()?.version != group.installed()?.version && appAt > groupAt
    }

    /// Slow (every byte is hashed): never on the main thread, and never beside another writer of these folders.
    public static func run(from app: ArtPackStore, into group: ArtPackStore) -> Outcome {
        guard app.root.standardizedFileURL != group.root.standardizedFileURL, app.hasFiles else { return .nothing }
        app.finishSwitch()
        group.finishSwitch()
        guard app.keptAt != nil else {
            if group.isIntact { app.deleteAll() }  // what a delete that was stopped left behind
            return .nothing
        }
        guard appFolderWins(app: app, group: group) else {
            guard group.isIntact else { return .nothing }
            app.deleteAll()
            return .droppedOlder
        }
        guard let pack = app.installed() else { return .failed }
        do {
            for (target, listed) in pack.targets {
                for file in listed.files {
                    guard let url = app.fileURL(target: target, name: file.name) else { throw ArtPackStore.Problem.incomplete }
                    try group.stage(version: pack.version, target: target, file: file, from: url)
                }
            }
            try group.commit(version: pack.version, targets: pack.targets, source: pack.source)
        } catch {
            group.discardStaging()
            return .failed
        }
        guard group.installed() == pack, group.isIntact else { return .failed }
        app.deleteAll()
        return .moved
    }
}

extension ArtPackStore {
    /// When the kept pack was committed; nil with none.
    var keptAt: Date? {
        let record = current.appendingPathComponent("pack.json").path
        return (try? FileManager.default.attributesOfItem(atPath: record))?[.modificationDate] as? Date
    }

    /// Every file of the kept pack is there at its size (cheap).
    var isWhole: Bool {
        guard let pack = installed() else { return false }
        return pack.targets.allSatisfy { target, listed in listed.files.allSatisfy { isWhole(target: target, name: $0.name) } }
    }

    /// Every file of the kept pack has the bytes it was checked with (slow).
    var isIntact: Bool {
        guard let pack = installed() else { return false }
        return pack.targets.allSatisfy { target, listed in
            listed.files.allSatisfy { file in
                guard let url = fileURL(target: target, name: file.name), let data = try? Data(contentsOf: url) else { return false }
                return data.count == file.bytes && AmikaSHA256.hex(data) == file.sha256
            }
        }
    }
}
