// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Amika's art from your PC, the iPhone side (docs/ALIVE.md "Art from your PC"). When the Bridge answers its health
// check, the iPhone asks for the pack's index (GET /art/manifest). If the version changed, it downloads the phone
// target and the target that suits the paired Watch's screen (the Watch says which in art_pack_hello), only the files
// whose hash changed, checks each SHA-256, and switches to the new pack only when it is whole (AmikaCore
// ArtPackStore, which protects every folder and file as it makes them). A failed download, or no pack on the PC
// (404 no_art_pack), discards staged files and keeps what is kept. Then it sends the Watch its target with
// transferFile. Delete All removes it here and on the Watch, stops a download in flight, and the pack downloads again
// at the next successful health check (not at the Watch's hello right after).
// Nothing about the files (names, sizes) is logged.
import Foundation
import Observation
import SwiftUI
import WatchConnectivity
import WidgetKit
import AmikaCore

@MainActor
@Observable
final class ArtPackSync {
    static let shared = ArtPackSync()

    /// For Settings: what this iPhone keeps ("phone", "watch-45"), and whether a download runs.
    private(set) var keptTargets: [String] = []
    /// Anything of the pack on disk (a kept pack, or files of an unfinished download): Settings offers to remove it.
    private(set) var onDisk = false
    private(set) var syncing = false
    private(set) var lastProblem: String?
    /// Bumped by Delete All: a sync that started before it does not commit or send what it downloaded.
    private var generation = 0
    /// After Delete All, only the next successful health check downloads again (not the Watch's hello right after).
    private var waitForNextConnection = false

    /// The Bridge client, when one is configured (set by PhoneModel): a Watch that says hello with a target this
    /// iPhone does not keep yet starts a download without waiting for the next health check.
    var client: (@MainActor () -> BridgeClient?)?

    private static let watchTargetsKey = "amika.artPack.watchTargets"
    private static let watchVersionKey = "amika.artPack.watchVersion"

    /// The paired Watch's targets, nearest to its screen first (from its hello).
    private var watchTargets: [String] {
        get { UserDefaults.standard.stringArray(forKey: Self.watchTargetsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: Self.watchTargetsKey) }
    }

    /// The pack version the Watch said it keeps.
    private var watchVersion: String? {
        get { UserDefaults.standard.string(forKey: Self.watchVersionKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.watchVersionKey) }
    }

    private init() {
        keptTargets = Self.kept()
        onDisk = ArtPackFiles.store?.hasFiles ?? false
    }

    private static func kept() -> [String] {
        (ArtPackFiles.store?.installed()?.targets.keys).map { Array($0).sorted() } ?? []
    }

    /// The Bridge answered its health check: fetch the index and download what changed. Safe to call often.
    func connected(client: BridgeClient) async {
        waitForNextConnection = false
        await sync(client: client)
    }

    /// Fetches the index and downloads what changed. A failed or abandoned download leaves no staged files (the store
    /// protects them while they exist).
    func sync(client: BridgeClient) async {
        guard !syncing, !waitForNextConnection, let store = ArtPackFiles.store else { return }
        syncing = true
        let started = generation
        defer {
            syncing = false
            onDisk = store.hasFiles
        }
        do {
            guard let index = try await client.artIndex() else {
                store.discardStaging()
                lastProblem = nil  // no pack on the PC: keep what is here (Delete All removes it)
                sendWatchIfNeeded()
                return
            }
            let plan = ArtPackPlan.targets(in: index, watchTargets: watchTargets)
            let wanted = [plan.phone, plan.watch].compactMap { $0 }
            let installed = store.installed()
            if ArtPackPlan.needsUpdate(index, wanted: wanted, installed: installed) {
                for item in ArtPackPlan.downloads(index, wanted: wanted, installed: installed) {
                    let data = try await client.artFile(target: item.target, name: item.file.name)
                    guard generation == started else { throw CancellationError() }
                    try store.stage(version: index.version, target: item.target, file: item.file, data: data)
                }
                guard generation == started else { throw CancellationError() }
                let targets = index.targets.filter { wanted.contains($0.key) }
                try store.commit(version: index.version, targets: targets)
                changed()
            }
            lastProblem = nil
        } catch is CancellationError {
            if generation != started { ArtPackFiles.deleteAll() } else { store.discardStaging() }
            return
        } catch ArtPackStore.Problem.hashMismatch {
            store.discardStaging()
            lastProblem = "A file from your PC didn't match its checksum. Amika keeps the art she had."
        } catch {
            store.discardStaging()
            lastProblem = "Couldn't download Amika's art. She keeps the art she had."
        }
        sendWatchIfNeeded()
    }

    /// From the Watch.
    func received(_ wire: ArtPackWire) {
        guard case .hello(let targets, let version) = wire else { return }
        watchTargets = targets
        watchVersion = version
        let installed = ArtPackFiles.store?.installed()
        if !targets.isEmpty, !targets.contains(where: { installed?.targets[$0] != nil }), let bridge = client?() {
            Task { await self.sync(client: bridge) }
        } else {
            sendWatchIfNeeded()
        }
    }

    /// Sends the Watch its target when it keeps another version (or none). Skipped while a transfer of this version
    /// is still on its way.
    func sendWatchIfNeeded() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let store = ArtPackFiles.store, let installed = store.installed(), watchVersion != installed.version,
              let target = watchTargets.first(where: { installed.targets[$0] != nil }),
              let files = installed.targets[target]?.files else { return }
        let pending = session.outstandingFileTransfers.contains { transfer in
            guard case .file(let version, _, _, _)? = ArtPackWire(dictionary: transfer.file.metadata ?? [:]) else { return false }
            return version == installed.version
        }
        guard !pending else { return }
        for file in files {
            guard let url = store.fileURL(target: target, name: file.name) else { return }
            let wire = ArtPackWire.file(version: installed.version, target: target, file: file, files: files)
            session.transferFile(url, metadata: wire.dictionary())
        }
    }

    /// Delete All: the pack on this iPhone and on the Watch. It downloads again at the next connection.
    func deleteAll() {
        generation += 1
        waitForNextConnection = true
        let session = WCSession.default
        for transfer in session.outstandingFileTransfers where ArtPackWire(dictionary: transfer.file.metadata ?? [:]) != nil {
            transfer.cancel()
        }
        ArtPackFiles.deleteAll()
        if session.activationState == .activated {
            session.transferUserInfo(ArtPackWire.delete.dictionary())
        }
        watchVersion = nil
        changed()
    }

    private func changed() {
        keptTargets = Self.kept()
        onDisk = ArtPackFiles.store?.hasFiles ?? false
        AliveArtLibrary.shared.reload()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Settings: where Amika's art comes from, and removing whatever of the pack is on disk (until the app has a Delete
/// All).
struct ArtPackRow: View {
    @State private var sync = ArtPackSync.shared
    @State private var confirm = false

    var body: some View {
        LabeledContent("Amika's art", value: summary)
            .accessibilityIdentifier("artPackStatus")
        if let problem = sync.lastProblem {
            Text(problem).font(.footnote).foregroundStyle(.secondary)
        }
        if sync.onDisk || !sync.keptTargets.isEmpty {
            Button("Remove Downloaded Art", role: .destructive) { confirm = true }
                .accessibilityIdentifier("artPackRemove")
                .confirmationDialog("Remove Amika's art from this iPhone and your Watch?", isPresented: $confirm,
                                    titleVisibility: .visible) {
                    Button("Remove Downloaded Art", role: .destructive) { sync.deleteAll() }
                } message: {
                    Text("She shows the drawn face until the art downloads again from your PC.")
                }
        }
    }

    private var summary: String {
        if sync.syncing { return "Downloading..." }
        if !sync.keptTargets.isEmpty { return "From your PC" }
        return sync.onDisk ? "Drawn face (download unfinished)" : "Drawn face"
    }
}
