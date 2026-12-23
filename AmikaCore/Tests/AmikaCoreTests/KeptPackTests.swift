import Foundation
import Testing
@testable import AmikaCore

// Her pack's record in memory (KeptPack): a publish of the pet never reads pack.json, and no change is missed.

@Suite("Kept pack: known without reading the disk")
struct KeptPackTests {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("kept-\(UUID().uuidString)/ArtPack", isDirectory: true)

    /// The store and its record, wired as Shared/ArtPackDisplay.swift does.
    private func wired() -> (ArtPackStore, KeptPack) {
        let plain = ArtPackStore(root: root)
        let kept = KeptPack { plain.record() }
        return (ArtPackStore(root: root, changed: { kept.set($0) }), kept)
    }

    private func keep(_ tag: String, in store: ArtPackStore) throws {
        let (target, data) = ArtPackTests.target(tag)
        for file in target.files {
            try store.stage(version: ArtPackTests.version(tag), target: "phone", file: file, data: try #require(data[file.name]))
        }
        try store.commit(version: ArtPackTests.version(tag), targets: ["phone": target], source: ArtPackImport.source)
    }

    @Test func aHundredPublishesReadTheDiskOnceInAll() throws {
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        try keep("a", in: ArtPackStore(root: root))  // kept by an earlier run
        let (_, kept) = wired()
        for _ in 0..<100 { #expect(kept.version == nil) }
        #expect(kept.reads == 0 && !kept.isKnown)  // asking never reads
        #expect(kept.learn() && kept.learn() && kept.reads == 1)
        for _ in 0..<100 { #expect(kept.version == ArtPackTests.version("a")) }
        #expect(kept.reads == 1)
    }

    @Test func eachChangeIsKnownAtOnceWithoutARead() throws {
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        let (store, kept) = wired()
        #expect(kept.learn() && kept.known == .some(nil))  // read: no pack
        try keep("a", in: store)
        #expect(kept.version == ArtPackTests.version("a") && kept.known == .some(store.installed()))
        try keep("b", in: store)
        #expect(kept.version == ArtPackTests.version("b") && kept.known == .some(store.installed()))
        store.deleteAll()
        #expect(kept.isKnown && kept.version == nil)
        // A switch that was stopped between its renames, finished: the pack that was put back.
        try keep("c", in: store)
        try FileManager.default.moveItem(at: store.current, to: store.previous)
        kept.set(nil)
        store.finishSwitch()
        #expect(kept.version == ArtPackTests.version("c"))
        ArtPackErase(try #require(UserDefaults(suiteName: "kept-\(UUID().uuidString)"))).run([store], stillWriting: false)
        #expect(kept.isKnown && kept.version == nil)
        #expect(kept.reads == 1)
    }

    @Test func aCommitThatFailsChangesNothing() throws {
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        let (store, kept) = wired()
        try keep("a", in: store)
        let (target, _) = ArtPackTests.target("b")
        #expect(throws: ArtPackStore.Problem.incomplete) {
            try store.commit(version: ArtPackTests.version("b"), targets: ["phone": target])
        }
        #expect(kept.version == ArtPackTests.version("a"))
    }

    /// A change that lands while the disk is being read wins over what the read saw.
    @Test func aReadThatAChangeOvertookIsDropped() throws {
        let old = ArtPackInstalled(version: ArtPackTests.version("old"), targets: [:])
        let new = ArtPackInstalled(version: ArtPackTests.version("new"), targets: [:])
        final class Box: @unchecked Sendable { var kept: KeptPack? }
        let box = Box()
        let kept = KeptPack {
            box.kept?.set(new)  // committed while the read was under way
            return .pack(old)
        }
        box.kept = kept
        #expect(kept.learn() && kept.version == new.version)
        #expect(kept.renew() && kept.version == new.version && kept.reads == 2)
        kept.forget()
        #expect(!kept.isKnown && kept.version == nil)
        box.kept = nil
    }

    /// Before the first unlock pack.json is there and can't be read: not "no pack", and read again later.
    @Test func aRecordThatCannotBeReadIsNotNoPack() throws {
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        let (store, kept) = wired()
        let record = store.current.appendingPathComponent("pack.json")
        try FileManager.default.createDirectory(at: record, withIntermediateDirectories: true)  // a folder: there, and no data
        #expect(store.record() == .unreadable && !kept.learn() && !kept.isKnown)
        try FileManager.default.removeItem(at: record)
        try Data("no json".utf8).write(to: record)
        #expect(kept.learn() && kept.known == .some(nil))  // read, and it is no pack
        #expect(kept.reads == 2)
    }

    /// The apps' side, which Linux can't run: the publish asks memory only, and the store it writes with reports.
    @Test func thePublishAsksMemoryAndTheAppsStoreReports() throws {
        let app = PhoneHandsTurnBeginsWiringTests.root
        func text(_ path: String) throws -> String { try String(contentsOf: app.appendingPathComponent(path), encoding: .utf8) }
        let pet = try text("AmikaPhone/Pet/PhonePet.swift")
        // everywhere: every publish hands her Live Activity to PhoneHerActivity, which compares and passes her look.
        let activity = try text("AmikaPhone/Services/PhoneHerActivity.swift")
        #expect(pet.contains("PhoneHerActivity.pet(talking:"))
        #expect(activity.contains("look: ArtPackFiles.kept.version,") && activity.contains("$0.look != ArtPackFiles.kept.version"))
        for disk in ["installed", "ArtPackFiles.store", "HerLookStamp"] {
            #expect(!pet.contains(disk) && !activity.contains(disk), "\(disk)")
        }
        let files = try text("Shared/ArtPackDisplay.swift")
        #expect(files.contains("changed: { kept.set($0) })"))
        #expect(files.contains("Task.detached(priority: .utility) { kept.learn() }"))
        #expect(files.contains("static var testRoot: URL? { didSet { kept.forget() } }"))
        let finish = try AppReviewRound13WatchTests.body(of: "finishStopped", in: files)
        #expect(finish.contains("kept.forget()"))
        // Read off the main thread at launch, on both.
        #expect(try text("AmikaPhone/AmikaPhoneApp.swift").contains("await ArtPackSync.shared.launched()"))
        for file in ["AmikaPhone/Services/ArtPackSync.swift", "AmikaWatch/Services/ArtPackReceiver.swift"] {
            #expect(try AppReviewRound13WatchTests.body(of: "launched", in: try text(file)).contains("await learnKept()"), "\(file)")
        }
    }
}
