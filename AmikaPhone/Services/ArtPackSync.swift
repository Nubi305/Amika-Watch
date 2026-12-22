// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Amika's art from your PC, the iPhone side (docs/ALIVE.md "Art from your PC"). When the Bridge answers its health
// check, the iPhone asks for the pack's index (GET /art/manifest). If the version changed, it downloads the phone
// target and the target that suits the paired Watch's screen (the Watch says which in art_pack_hello), only the files
// whose hash changed, checks each SHA-256, and switches to the new pack only when it is whole (AmikaCore
// ArtPackStore, which protects every folder and file as it makes them). A failed download, or no pack on the PC
// (404 no_art_pack), discards staged files. One "no pack" keeps the kept art (the art tools may be rewriting the
// folder); two health checks in a row saying so remove it here and on the Watch (ArtPackAbsence): art taken off the
// PC does not stay on the devices. Then it sends the Watch its target with transferFile. Removing (Delete All, or
// Remove Downloaded Art) deletes it here, stops a download in flight, and owes the Watch an art_pack_delete until the
// Watch says it keeps none (ArtPackDeleteRelay): sent now if WatchConnectivity is activated, else on activation, and
// again whenever the Watch still reports a version. The pack downloads again at the next successful health check.
// Nothing about the files (names, sizes) is logged.
//
// Or from a file, with no Mac (step 6, "Import Her Art"): a pack zip picked in Files is checked and unpacked off the
// main thread by AmikaCore ArtPackImport into the same store, replacing the kept pack whole, or changing nothing and
// saying why in one sentence. The Watch then gets its target as above. A kept pack that came from a file is never
// replaced or removed by the Bridge's sync; Remove Downloaded Art or Delete All removes it.
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import WatchConnectivity
import WidgetKit
import AmikaCore

@MainActor
@Observable
final class ArtPackSync {
    static let shared = ArtPackSync()

    /// For Settings: what this iPhone keeps ("phone", "watch-45"), and whether a download runs.
    private(set) var keptTargets: [String] = []
    /// The kept pack came from a file (Import Her Art), not from the Mac.
    private(set) var keptFromFile = false
    private(set) var importing = false
    /// Anything of the pack on disk (a kept pack, or files of an unfinished download): Settings offers to remove it.
    private(set) var onDisk = false
    private(set) var syncing = false
    private(set) var lastProblem: String?
    /// The named states the kept pack does not fill (steal sweep #18, PackState); empty with no pack.
    private(set) var missingStates: [PackState] = []
    /// Bumped by Delete All: a sync that started before it does not commit or send what it downloaded.
    private var generation = 0
    /// After Delete All, only the next successful health check downloads again (not the Watch's hello right after).
    private var waitForNextConnection = false

    /// The Bridge client, when one is configured (set by PhoneModel): a Watch that says hello with a target this
    /// iPhone does not keep yet starts a download without waiting for the next health check.
    var client: (@MainActor () -> BridgeClient?)?

    /// Set by PhoneModel: the widgets' state and the Live Activity are written again with the pack kept now.
    var lookChanged: (@MainActor () -> Void)?
    /// The kept pack's record was read, and it is the one already shown: a Live Activity started before that learns it.
    var keptRead: (@MainActor () -> Void)?

    private static let watchTargetsKey = "amika.artPack.watchTargets"
    private static let watchVersionKey = "amika.artPack.watchVersion"
    private static let relayKey = "amika.artPack.deleteRelay"
    private static let absenceKey = "amika.artPack.absence"

    /// The delete owed to the Watch; kept across launches.
    private var relay = ArtPackDeleteRelay() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(relay), forKey: Self.relayKey) }
    }

    /// How many health checks in a row found no pack on the PC; kept across launches.
    private var absence = ArtPackAbsence() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(absence), forKey: Self.absenceKey) }
    }

    /// The paired Watch's targets, nearest to its screen first (from its hello).
    private var watchTargets: [String] {
        get { UserDefaults.standard.stringArray(forKey: Self.watchTargetsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: Self.watchTargetsKey) }
    }

    /// The pack version the Watch said it keeps.
    private(set) var watchVersion: String? {
        get { UserDefaults.standard.string(forKey: Self.watchVersionKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.watchVersionKey) }
    }

    private init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.relayKey), let kept = try? JSONDecoder().decode(ArtPackDeleteRelay.self, from: data) {
            relay = kept
        }
        if let data = defaults.data(forKey: Self.absenceKey), let kept = try? JSONDecoder().decode(ArtPackAbsence.self, from: data) {
            absence = kept
        }
        keptTargets = Self.kept()
        keptFromFile = Self.fromFile()
        onDisk = ArtPackFiles.store?.hasFiles ?? false
        Self.artCardDone(keptTargets)
        missingStates = Self.missing(keptTargets)
    }

    /// What the kept pack's targets leave unfilled (read once per change, never per frame).
    private static func missing(_ kept: [String]) -> [PackState] {
        guard !kept.isEmpty, let store = ArtPackFiles.store else { return [] }
        return PackState.missing(in: kept.compactMap { store.manifest(target: $0) })
    }

    /// A kept pack ends Home's "import her art" card for good (ArtCard: it shows once).
    private static func artCardDone(_ kept: [String]) {
        if !kept.isEmpty { UserDefaults.standard.set(true, forKey: ArtCard.doneKey) }
    }

    private static func fromFile() -> Bool { ArtPackFiles.installed?.source == ArtPackImport.source }

    private static func kept() -> [String] {
        (ArtPackFiles.installed?.targets.keys).map { Array($0).sorted() } ?? []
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
        // Art imported from a file stays until the person removes it: the Mac's pack (or its absence) does not touch it.
        if Self.fromFile() {
            sendWatchIfNeeded()
            return
        }
        syncing = true
        let started = generation
        defer {
            if generation != started { ArtPackFiles.deleteAll() }  // Delete All meanwhile: what this wrote goes too
            syncing = false
            onDisk = store.hasFiles
        }
        do {
            guard let index = try await client.artIndex() else {
                store.discardStaging()
                lastProblem = nil
                // No pack on the PC. Once: keep what is here. Twice in a row: it was taken off the PC, so it goes
                // from this iPhone and the Watch too.
                if absence.answered(hasPack: false) == .remove {
                    if store.hasFiles || watchVersion != nil { deleteAll() }
                } else {
                    sendWatchIfNeeded()
                }
                return
            }
            _ = absence.answered(hasPack: true)
            let plan = ArtPackPlan.targets(in: index, watchTargets: watchTargets)
            let wanted = [plan.phone, plan.watch].compactMap { $0 }
            let installed = ArtPackFiles.installed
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
            store.discardStaging()
            return
        } catch ArtPackStore.Problem.hashMismatch {
            store.discardStaging()
            lastProblem = "A file from your Mac didn't match its checksum. Amika keeps the art she had."
        } catch {
            store.discardStaging()
            lastProblem = "Couldn't download Amika's art. She keeps the art she had."
        }
        sendWatchIfNeeded()
    }

    /// Import Her Art: the zip at `url` (from the file importer) becomes the kept pack, or nothing changes and
    /// `lastProblem` says why. Read and unpacked off the main thread. True when the pack from this file is kept now.
    /// The one import every way in uses (Settings, the setup step, Home's card: HerLookViews.swift).
    @discardableResult
    func importPack(from url: URL) async -> Bool {
        guard !syncing, let store = ArtPackFiles.store else { return false }
        syncing = true
        importing = true
        let started = generation
        defer {
            if generation != started { ArtPackFiles.deleteAll() }  // Delete All while it unpacked: what it kept goes too
            syncing = false
            importing = false
            onDisk = store.hasFiles
            if generation != started { changed() }  // a publish in between may have shown what was unpacked
        }
        let result: Result<ArtPackInstalled, any Error> = await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return Result { try ArtPackImport.run(zip: url, into: store) }
        }.value
        guard generation == started else { return false }  // Delete All while it unpacked: the defer above removes it
        switch result {
        case .success:
            lastProblem = nil
            absence = ArtPackAbsence()
            waitForNextConnection = false
            changed()
            sendWatchIfNeeded()
            return true
        case .failure(let problem as ArtPackImport.Problem):
            lastProblem = ArtPackImport.sentence(problem)
        case .failure:
            lastProblem = "Couldn't import that file. She keeps the art she had."
        }
        return false
    }

    /// From the Watch.
    func received(_ wire: ArtPackWire) {
        guard case .hello(let targets, let version) = wire else { return }
        watchTargets = targets
        watchVersion = version
        if relay.hello(watchVersion: version) == .sendDeleteAgain {
            watchVersion = nil  // what it keeps is on its way out
            sendDeleteIfOwed()
            return
        }
        let installed = ArtPackFiles.installed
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
        guard relay.maySendArt, session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let store = ArtPackFiles.store, let installed = ArtPackFiles.installed, watchVersion != installed.version,
              let target = watchTargets.first(where: { installed.targets[$0] != nil }),
              let all = installed.targets[target]?.files else { return }
        // Clip videos stay on the iPhone: the Watch plays PNG clips only.
        let files = ArtPackWire.watchFiles(all)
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

    /// WatchConnectivity activated: a delete owed to the Watch goes now; otherwise the Watch gets its art if it lacks it.
    func sessionActivated() {
        sendDeleteIfOwed()
        sendWatchIfNeeded()
    }

    /// Queues art_pack_delete for the Watch while one is owed and the session can take it. One copy in the queue is
    /// enough: transferUserInfo keeps it until the Watch app next runs.
    private func sendDeleteIfOwed() {
        let session = WCSession.default
        guard relay.shouldSend(activated: session.activationState == .activated) else { return }
        let queued = session.outstandingUserInfoTransfers.contains { ArtPackWire(dictionary: $0.userInfo) == .delete }
        if !queued { session.transferUserInfo(ArtPackWire.delete.dictionary()) }
    }

    /// Delete All, Remove Downloaded Art, or the pack left the PC: the art goes from this iPhone and from the Watch.
    /// It downloads again at the next successful health check if the PC still has it.
    func deleteAll() {
        generation += 1
        waitForNextConnection = true
        relay.deleted()
        let session = WCSession.default
        for transfer in session.outstandingFileTransfers where ArtPackWire(dictionary: transfer.file.metadata ?? [:]) != nil {
            transfer.cancel()
        }
        ArtPackFiles.deleteAll(stillWriting: syncing)
        PhoneHerPicture.deleteCopies()
        sendDeleteIfOwed()
        watchVersion = nil
        changed()
    }

    #if DEBUG || targetEnvironment(simulator)  // the Release probe (crash-hunt) too; never a device build
    private static var uiTestPackDone = false

    /// DEBUG, `-AmikaUITestFullBodyPack` only (HomeFullBodyUITests): a made-up phone-full pack, a grey stand-in figure
    /// drawn here head to shoes (never her picture, D-009), kept as if imported from a file, so Home draws a pack's
    /// whole figure on the simulator. Once a launch.
    func installUITestFullBodyPack() {
        // `-AmikaUITestNoPack` (HomeArtCardUITests): a pack an earlier test kept on this simulator goes first, so the
        // card's "no pack" case starts with none. Once a launch.
        if !Self.uiTestPackDone, ProcessInfo.processInfo.arguments.contains("-AmikaUITestNoPack") {
            Self.uiTestPackDone = true
            ArtPackFiles.deleteAll()
            changed()
            return
        }
        guard !Self.uiTestPackDone, ProcessInfo.processInfo.arguments.contains("-AmikaUITestFullBodyPack"),
              let store = ArtPackFiles.store else { return }
        Self.uiTestPackDone = true
        let manifest = #"""
        {"schema": "amika-alive/1", "target": "phone-full", "canvas": {"width": 300, "height": 750}, "base": "base.png",
         "full_body": {"head_top_y": 20, "waist_y": 330, "feet_y": 735},
         "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                     "closed": {"file": "eyes_closed.png", "x": 120, "y": 70, "width": 60, "height": 12}}},
                    "mouth": {"default": "closed", "states": {"closed": {"file": null},
                     "a": {"file": "mouth_a.png", "x": 135, "y": 105, "width": 30, "height": 10}}}}}
        """#
        func png(_ width: CGFloat, _ height: CGFloat, _ draw: (CGContext) -> Void) -> Data {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
                .pngData { draw($0.cgContext) }
        }
        let base = png(300, 750) { c in
            c.setFillColor(UIColor.systemGray3.cgColor)
            c.fillEllipse(in: CGRect(x: 100, y: 20, width: 100, height: 120))      // head
            c.fill(CGRect(x: 135, y: 140, width: 30, height: 30))                   // neck
            c.fill(CGRect(x: 85, y: 170, width: 130, height: 170))                  // torso
            c.fill(CGRect(x: 60, y: 175, width: 25, height: 200))                   // arms
            c.fill(CGRect(x: 215, y: 175, width: 25, height: 200))
            c.fill(CGRect(x: 95, y: 340, width: 50, height: 370))                   // legs
            c.fill(CGRect(x: 155, y: 340, width: 50, height: 370))
            c.setFillColor(UIColor.systemGray.cgColor)
            c.fill(CGRect(x: 85, y: 705, width: 65, height: 30))                    // shoes
            c.fill(CGRect(x: 150, y: 705, width: 65, height: 30))
        }
        let eyes = png(60, 12) { c in c.setFillColor(UIColor.darkGray.cgColor); c.fill(CGRect(x: 0, y: 4, width: 60, height: 4)) }
        let mouth = png(30, 10) { c in c.setFillColor(UIColor.darkGray.cgColor); c.fillEllipse(in: CGRect(x: 0, y: 0, width: 30, height: 10)) }
        let files: [(String, Data)] = [("manifest.json", Data(manifest.utf8)), ("base.png", base),
                                       ("eyes_closed.png", eyes), ("mouth_a.png", mouth)]
        let listed = files.map { ArtPackIndex.File(name: $0.0, sha256: AmikaSHA256.hex($0.1), bytes: $0.1.count) }
        let version = AmikaSHA256.hex(Data(listed.map(\.sha256).joined().utf8))
        do {
            for (file, data) in zip(listed, files.map(\.1)) {
                try store.stage(version: version, target: AliveManifest.phoneFullTarget, file: file, data: data)
            }
            try store.commit(version: version, targets: [AliveManifest.phoneFullTarget: ArtPackIndex.Target(method: "layers", files: listed)],
                             source: ArtPackImport.source)
        } catch {
            store.discardStaging()
            AmikaLog.app.error("UI test full-body pack not installed: \(String(describing: error), privacy: .public)")
        }
        changed()
    }
    #endif

    private func changed() {
        keptTargets = Self.kept()
        Self.artCardDone(keptTargets)
        missingStates = Self.missing(keptTargets)
        keptFromFile = Self.fromFile()
        onDisk = ArtPackFiles.store?.hasFiles ?? false
        AliveArtLibrary.shared.reload()
        showEverywhere()
        // A booked reminder carries a copy of the old pack's picture: written again with this one's.
        PhoneHerPicture.deleteCopies()
        Task { await PhoneHands.shared.rewritePending() }
    }

    /// At launch: another build, or another pack than the last launch showed (an app update with the pack kept, a pack
    /// replaced as the app was closing): what the widgets and the Live Activity drew is drawn again.
    func launched() async {
        await learnKept()
        if ArtPackFiles.hasLeftInApp { Task { await moveToGroup() } }
    }

    /// The kept pack's record, read once off the main thread (ArtPackFiles.kept). It can't be read before the first
    /// unlock: then asked again when the app comes to the front.
    func learnKept() async {
        guard await ArtPackFiles.learnKept() else { return }
        if HerLookStamp.changedSinceLastLaunch() { showEverywhere() } else { keptRead?() }
    }

    /// A build without the App Group kept her pack in the app's own folder: moved once to the group's, where the widgets
    /// read it too. She is drawn from the old folder until then. Nothing else writes meanwhile (`syncing`).
    private func moveToGroup() async {
        guard !syncing else { return }  // a download or an import is at it: the next launch moves it
        syncing = true
        let started = generation
        let outcome = await Task.detached(priority: .utility) { ArtPackFiles.moveToGroup() }.value
        if generation != started { ArtPackFiles.deleteAll() }  // Delete All meanwhile: what was copied goes too
        syncing = false
        if generation != started {
            changed()
        } else if outcome == .moved || outcome == .droppedOlder {
            changed()
            sendWatchIfNeeded()
        }
    }

    private func showEverywhere() {
        HerLookStamp.keep()
        WidgetCenter.shared.reloadAllTimelines()
        lookChanged?()
    }
}

/// Settings: where Amika's art comes from, and removing only the art (whatever of the pack is on disk, and the
/// Watch's copy). Delete All My Amika Data removes it too.
struct ArtPackRow: View {
    @State private var sync = ArtPackSync.shared
    @State private var confirm = false
    @State private var picking = false

    var body: some View {
        LabeledContent("Amika's art", value: summary)
            .accessibilityIdentifier("artPackStatus")
        if let problem = sync.lastProblem {
            Text(problem).font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("artPackProblem")
        }
        if let missing = PackState.missingLine(sync.missingStates) {
            Text(missing).font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("artPackMissing")
        }
        // Her art with no Mac: a pack zip (layers/<target>/manifest.json and its PNGs) from Files.
        Button(WorkingCheck.lookButton) { picking = true }  // "Import Her Art", named by "Is she working?" too
            .disabled(sync.syncing)
            .accessibilityIdentifier("artPackImport")
            .herLookPicker(isPresented: $picking)  // the one picker and import (HerLookViews.swift)
        if sync.onDisk || !sync.keptTargets.isEmpty {
            Button("Remove Downloaded Art", role: .destructive) { confirm = true }
                .accessibilityIdentifier("artPackRemove")
                .confirmationDialog("Remove Amika's art from this iPhone and your Watch?", isPresented: $confirm,
                                    titleVisibility: .visible) {
                    Button("Remove Downloaded Art", role: .destructive) { sync.deleteAll() }
                } message: {
                    Text(sync.keptFromFile ? "Until you import her art again, a soft glow stands in her place."
                                           : "Until the art downloads again from your Mac, a soft glow stands in her place.")
                }
        }
    }

    private var summary: String {
        if sync.importing { return "Importing..." }
        if sync.syncing { return "Downloading..." }
        if !sync.keptTargets.isEmpty { return sync.keptFromFile ? "From a file" : "From your Mac" }
        return sync.onDisk ? "Not imported (download unfinished)" : "Not imported"
    }
}
