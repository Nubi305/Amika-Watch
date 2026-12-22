// Her art on the Mac (docs/MAC_APP.md): the pack the Bridge serves, fetched by the Mac itself. What to download, the
// hashes, staging and committing are AmikaCore's (MacArtPack, ArtPackStore; tested on Linux). The players
// (Shared/AliveAvatar.swift) then draw it as on the iPhone, decoding the images with AppKit.
import Foundation
import Observation
import AmikaCore

@MainActor
@Observable
final class MacArtSync {
    static let shared = MacArtSync()

    private(set) var syncing = false
    private(set) var problem: String?
    /// The players can draw the kept pack: its base image decodes on this Mac.
    private(set) var drawn = false
    private(set) var onDisk = false

    @ObservationIgnored private var lastCheck: Date?
    /// Bumped by Delete All: a download that started before it leaves nothing behind.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private let defaults = UserDefaults.standard

    private init() { look() }

    var statusLine: String { MacArtPack.statusLine(drawn: drawn, syncing: syncing, onDisk: onDisk) }

    private var absence: ArtPackAbsence {
        get { defaults.data(forKey: MacDefaults.artAbsence).flatMap { try? JSONDecoder().decode(ArtPackAbsence.self, from: $0) } ?? ArtPackAbsence() }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: MacDefaults.artAbsence) }
    }

    /// The Bridge answered: fetch the index and what changed, at most every few minutes (`force` skips the wait).
    func connected(client: BridgeClient, force: Bool = false) async {
        guard !syncing, force || MacArtPack.shouldCheck(last: lastCheck, now: Date()), let store = ArtPackFiles.store else { return }
        syncing = true
        lastCheck = Date()
        let started = generation
        let result = await MacArtPack.sync(client: client, store: store, absence: absence)
        syncing = false
        guard generation == started else {
            // Delete All came while this ran: nothing of the download stays.
            ArtPackFiles.deleteAll()
            look()
            return
        }
        absence = result.absence
        switch result.outcome {
        case .updated, .removed:
            problem = nil
            AliveArtLibrary.shared.reload()
        case .upToDate, .noPackKept:
            problem = nil
        case .failed(let line):
            problem = line
        }
        look()
    }

    /// Delete All: her art goes from this Mac. It downloads again at a later check if the Bridge still has it.
    func deleteAll() {
        generation += 1
        lastCheck = nil
        problem = nil
        ArtPackFiles.deleteAll(stillWriting: syncing)
        AliveArtLibrary.shared.reload()
        look()
    }

    private func look() {
        onDisk = ArtPackFiles.store?.hasFiles ?? false
        let art = AliveArtLibrary.shared.art
        drawn = art.map { $0.image($0.manifest.base) != nil } ?? false
    }
}
