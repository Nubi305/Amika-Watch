import Foundation
import Testing
@testable import AmikaCore

// A pack kept by a build without the App Group, once a build has the group (review-68). Made-up bytes, own folders;
// "kept at" is set by the test, never the clock (R-024).

@Suite("Art pack: from the app's folder to the App Group's")
struct ArtPackMoveTests {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("artmove-\(UUID().uuidString)", isDirectory: true)
    var app: ArtPackStore { ArtPackStore(root: base.appendingPathComponent("app/ArtPack", isDirectory: true)) }
    var group: ArtPackStore { ArtPackStore(root: base.appendingPathComponent("group/ArtPack", isDirectory: true)) }

    /// Keeps the made-up pack `tag` in `store`, as if at `time`.
    private func keep(_ tag: String, in store: ArtPackStore, at time: Double, source: String? = nil) throws {
        let (target, data) = ArtPackTests.target(tag)
        for file in target.files {
            try store.stage(version: ArtPackTests.version(tag), target: "phone", file: file, data: try #require(data[file.name]))
        }
        try store.commit(version: ArtPackTests.version(tag), targets: ["phone": target], source: source)
        try setKept(store, time)
    }

    private func setKept(_ store: ArtPackStore, _ time: Double) throws {
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: time)],
                                              ofItemAtPath: store.current.appendingPathComponent("pack.json").path)
    }

    private func overwrite(_ name: String, in store: ArtPackStore, with text: String) throws {
        try Data(text.utf8).write(to: try #require(store.fileURL(target: "phone", name: name)))
    }

    private var wins: Bool { ArtPackMove.appFolderWins(app: app, group: group) }
    private func move() -> ArtPackMove.Outcome { ArtPackMove.run(from: app, into: group) }

    @Test func aPackInTheAppsFolderMovesToTheGroupOnce() throws {
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(!wins && move() == .nothing)
        try keep("a", in: app, at: 1_000, source: ArtPackImport.source)
        let kept = app.installed()
        #expect(wins)  // drawn from there until it has moved: never the glow
        #expect(move() == .moved)
        #expect(!wins && group.installed() == kept && group.isIntact && kept?.source == ArtPackImport.source)
        #expect(!app.hasFiles && !FileManager.default.fileExists(atPath: app.root.path))
        #expect(move() == .nothing && group.installed() == kept)
    }

    @Test func withAPackInBothTheNewerWins() throws {
        defer { try? FileManager.default.removeItem(at: base) }
        try keep("old", in: group, at: 1_000)
        try keep("new", in: app, at: 2_000)
        #expect(wins && move() == .moved)
        #expect(group.installed()?.version == ArtPackTests.version("new") && group.isIntact && !app.hasFiles)

        try setKept(group, 5_000)
        try keep("older", in: app, at: 3_000)
        #expect(!wins && move() == .droppedOlder)
        #expect(group.installed()?.version == ArtPackTests.version("new") && group.isIntact && !app.hasFiles)
    }

    /// Stopped at each step, a whole pack is always the one that is read, and the next run finishes.
    @Test func stoppedAnywhereSheKeepsHerArtAndTheNextLaunchFinishes() throws {
        defer { try? FileManager.default.removeItem(at: base) }
        let (target, data) = ArtPackTests.target("new")
        // While copying: one file staged.
        try keep("old", in: group, at: 1_000)
        try keep("new", in: app, at: 2_000)
        try group.stage(version: ArtPackTests.version("new"), target: "phone", file: target.files[0],
                        data: try #require(data[target.files[0].name]))
        #expect(wins && app.isIntact)
        // While switching: the group's old pack is gone and the new one is not in its place yet.
        try FileManager.default.moveItem(at: group.current, to: group.next)
        #expect(wins && app.isIntact)
        #expect(move() == .moved && group.installed()?.version == ArtPackTests.version("new") && group.isIntact)
        #expect(!group.root.appendingPathComponent("staging").hasItems && !group.root.appendingPathComponent("next").hasItems)
        // After switching, before the old one was deleted: the same version in both.
        try keep("new", in: app, at: 9_000)
        #expect(!wins && move() == .droppedOlder && !app.hasFiles && group.isIntact)
    }

    /// While the old one is being deleted: a half-deleted folder never beats the whole one.
    @Test func aHalfDeletedOldFolderNeverWins() throws {
        defer { try? FileManager.default.removeItem(at: base) }
        try keep("new", in: group, at: 2_000)
        try keep("other", in: app, at: 3_000)
        try FileManager.default.removeItem(at: try #require(app.fileURL(target: "phone", name: "base.png")))
        #expect(!wins && move() == .droppedOlder && group.isIntact && !app.hasFiles)
        try keep("other", in: app, at: 3_000)
        try FileManager.default.removeItem(at: app.current.appendingPathComponent("pack.json"))
        #expect(!wins && move() == .nothing && group.isIntact && !app.hasFiles)
    }

    @Test func aDamagedPackIsNeverMovedOverAWholeOneNorDeletedForADamagedOne() throws {
        defer { try? FileManager.default.removeItem(at: base) }
        // The same size with other bytes: only the hash sees it. Nothing changes, and the group's old pack stays.
        try keep("old", in: group, at: 1_000)
        try keep("new", in: app, at: 2_000)
        try overwrite("base.png", in: app, with: "BASE new")
        #expect(move() == .failed && app.keepsPack && group.installed()?.version == ArtPackTests.version("old") && group.isIntact)
        // The group's copy of the same version cut short: the app's whole one wins and heals it.
        try keep("same", in: app, at: 3_000)
        try keep("same", in: group, at: 4_000)
        try overwrite("base.png", in: group, with: "cut")
        #expect(wins && move() == .moved && group.isIntact && !app.hasFiles)
        // Changed at the same size in the group: the app's copy is not deleted for it.
        try keep("last", in: app, at: 5_000)
        try setKept(group, 6_000)
        try overwrite("base.png", in: group, with: "BASE same")
        #expect(move() == .nothing && app.isIntact)
    }

    /// The group's folder can't be written (no space, no access): the pack stays and is read where it is.
    @Test func whenItCannotBeCopiedItStaysWhereItIs() throws {
        defer { try? FileManager.default.removeItem(at: base) }
        try keep("a", in: app, at: 1_000)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try Data("in the way".utf8).write(to: base.appendingPathComponent("group"))
        #expect(move() == .failed && wins && app.isIntact)
    }
}

private extension URL {
    var hasItems: Bool { !((try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []).isEmpty }
}
