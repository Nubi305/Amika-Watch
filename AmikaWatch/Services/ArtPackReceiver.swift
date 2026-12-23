// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Amika's art from your PC, the Watch side (docs/ALIVE.md "Art from your PC"). The Watch never talks to the Bridge:
// it tells the iPhone which targets suit its screen (art_pack_hello), receives its target's files with
// WatchConnectivity transferFile (art_pack_file metadata), keeps each one only after its SHA-256 matches, and switches
// to the new art only when the whole target is there (AmikaCore ArtPackStore). Delete All on the iPhone sends
// art_pack_delete. No file name or size is logged.
import Foundation
import WatchConnectivity
import WidgetKit
import AmikaCore

enum ArtPackReceiver {
    /// Held by whoever writes the pack off the main thread: a file from the iPhone, or the move to the group's folder.
    private static let writing = NSLock()
    /// Counts deletes, so that a move that was running when one came deletes what it copied.
    @MainActor private static var deletes = 0
    @MainActor private static var moving = false

    /// Tells the iPhone the targets for this screen and the pack version kept here. Queued (transferUserInfo), so it
    /// reaches the iPhone app whenever it next runs.
    @MainActor
    static func hello() {
        // A transfer the iPhone cancelled half way (a delete, a newer pack) leaves staged files nobody will finish.
        ArtPackFiles.store?.discardStaging(olderThan: 3600)
        guard ArtPackFiles.kept.isKnown else {
            // Read off the main thread first: "none" would have the iPhone send the whole pack again.
            Task {
                _ = await ArtPackFiles.learnKept()
                sendHello()
            }
            return
        }
        sendHello()
    }

    @MainActor
    private static func sendHello() {
        guard WCSession.default.activationState == .activated else { return }
        let wire = ArtPackWire.hello(targets: AliveArt.targets, version: ArtPackFiles.kept.version)
        WCSession.default.transferUserInfo(wire.dictionary())
    }

    /// A file from the iPhone. Runs on WatchConnectivity's queue: the file is gone once the delegate returns, so it is
    /// checked and staged here (the store protects each folder and file as it makes them). Returns true when the
    /// target became complete and was switched to.
    nonisolated static func received(_ wire: ArtPackWire, file url: URL) -> Bool {
        writing.lock()
        defer { writing.unlock() }
        guard case .file(let version, let target, let file, let files) = wire, let store = ArtPackFiles.store else { return false }
        do {
            try store.stage(version: version, target: target, file: file, from: url)
        } catch {
            return false  // a wrong hash or a bad name: dropped; the iPhone sends again after the next hello
        }
        let wanted = [target: ArtPackIndex.Target(files: files)]
        guard store.isComplete(version: version, targets: wanted) else { return false }
        do {
            try store.commit(version: version, targets: wanted)
        } catch {
            return false
        }
        return true
    }

    /// After a switch or a delete: the face, the complication and the iPhone learn about it.
    @MainActor
    static func changed() {
        AliveArtLibrary.shared.reload()
        HerLookStamp.keep()
        WidgetCenter.shared.reloadAllTimelines()
        hello()
    }

    /// At launch: another build, or another pack than the last launch showed.
    @MainActor
    static func launched() {
        Task {
            await learnKept()
            if ArtPackFiles.hasLeftInApp { await moveToGroup() }
        }
    }

    /// The kept pack's record, read off the main thread at launch, and again in front while it can't be read (before the
    /// first unlock).
    @MainActor
    static func learnKept() async {
        _ = await ArtPackFiles.learnKept()
        guard ArtPackFiles.kept.isKnown, HerLookStamp.changedSinceLastLaunch() else { return }
        HerLookStamp.keep()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// A build without the App Group kept her pack in the app's own folder: moved once to the group's, where the
    /// complications read it too. She is drawn from the old folder until then.
    @MainActor
    private static func moveToGroup() async {
        let started = deletes
        moving = true
        let outcome = await Task.detached(priority: .utility) { writing.withLock { ArtPackFiles.moveToGroup() } }.value
        if deletes != started { ArtPackFiles.deleteAll() }
        moving = false
        if deletes != started || outcome == .moved || outcome == .droppedOlder { changed() }
    }

    /// The iPhone removed the art (art_pack_delete), or Delete All on this Watch (WatchViewModel.wipeThisWatch). The
    /// hello that follows tells the iPhone the Watch keeps none, which is what stops it sending the delete again.
    @MainActor
    static func deleteAll() {
        deletes += 1
        ArtPackFiles.deleteAll(stillWriting: moving)
        changed()
    }
}

#if DEBUG && targetEnvironment(simulator)
/// The art-pack proof (docs/ALIVE.md "Proof on a simulator"). WatchConnectivity between paired simulators is not
/// reliable on CI, so a UI test hands this Watch its art without the radio: `-AmikaUITestArtPack <folder>` names a
/// folder on the Mac that holds what the Bridge served (AmikaCore ArtPackSideload). Each file goes through `received`
/// with the metadata the iPhone would send, so the hashes are checked and the target is committed exactly as after a
/// transfer. `-AmikaUITestArtPackDelete` removes the art the way `art_pack_delete` does. Never in a Release build or
/// on a real Watch. Only counts are logged (no file name, no size).
extension ArtPackReceiver {
    @MainActor
    static func uiTestSideload() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains(ArtProofArguments.watchDelete) {
            deleteAll()
            return
        }
        guard let path = ArtProofArguments.value(after: ArtProofArguments.watchPack, in: arguments) else { return }
        do {
            let deliveries = try ArtPackSideload.deliveries(folder: URL(fileURLWithPath: path, isDirectory: true),
                                                            watchTargets: AliveArt.targets)
            var switched = false
            for delivery in deliveries {
                guard let wire = ArtPackWire(dictionary: delivery.metadata) else { continue }
                if received(wire, file: delivery.file) { switched = true }
            }
            AmikaLog.app.notice("art proof sideload: \(deliveries.count, privacy: .public) files, switched \(switched, privacy: .public)")
            if switched { changed() }
        } catch {
            AmikaLog.app.error("art proof sideload failed: \(String(describing: error), privacy: .public)")
        }
    }
}
#endif
