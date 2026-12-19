// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// ways-in step 2 (docs/briefs/ways-in.md): an errand recorded on the Watch arrives as a file (WatchConnectivity
// transferFile, which wakes this app in the background). It is read into memory and its file deleted at once; the
// recording goes through the one door as a turn of the Watch's (`turn(text:pcm:source:)`: transcribed on this iPhone,
// the crisis screen first, then her hands under AGENT.md's switches, then her mind), and the Watch gets back where it
// stands: thinking when it starts, then done, needs you or blocked, with one line and her choices (AmikaCore
// ErrandRouting). A flagged errand gets the fixed crisis reply and its own card, never her words. Seen once only
// (ErrandInbox). NOT MEASURED: a background wake long enough to transcribe and answer, on a real iPhone (docs/LAB.md).
import Foundation
import UIKit
import AmikaCore

@MainActor
final class PhoneWristErrands {
    static let shared = PhoneWristErrands()
    private var inbox = ErrandInbox()

    /// The folder a delivered recording is moved to before the delegate returns (Caches: never backed up).
    nonisolated static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("errands", isDirectory: true)
    }

    /// In the WCSession delegate, before it returns (the system deletes the delivered file then): moves it to Caches.
    /// nil when it could not be kept; the Watch keeps its copy until a result comes, and sends it again later.
    nonisolated static func keep(_ file: URL, _ capture: ErrandCapture) -> URL? {
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let kept = folder.appendingPathComponent(capture.fileName)
        try? manager.removeItem(at: kept)
        do {
            try manager.moveItem(at: file, to: kept)
            return kept
        } catch {
            return nil
        }
    }

    /// One errand: read, deleted, run through the door once, and answered to the Watch.
    func run(_ capture: ErrandCapture, file: URL) async {
        let bytes = try? Data(contentsOf: file)
        try? FileManager.default.removeItem(at: file)  // their voice is in memory only from here
        guard inbox.first(capture.id) else { return }
        guard let model = PhoneIntentDoor.model else { return }  // not started yet: the Watch sends it again later
        model.errandBegan(capture.id)
        let now = { Date().timeIntervalSince1970 }
        model.errandToWatch(ErrandResultPush(id: capture.id, stage: .thinking, line: "", timestamp: now()))
        var reader = WavStreamReader(sampleRate: Int(capture.sampleRate))
        let pcm = bytes.flatMap { try? reader.feed($0) } ?? Data()
        // The turn may outlast the wake WatchConnectivity gave: ask for the background time iOS allows.
        let task = UIApplication.shared.beginBackgroundTask(withName: "amika.errand")
        defer { if task != .invalid { UIApplication.shared.endBackgroundTask(task) } }
        let first = FirstScreen()
        let done = pcm.isEmpty ? nil : await model.turn(text: nil, pcm: pcm, source: .watch) { first.told($0) }
        let screen = first.screen
        let turn = done.map { ErrandRouting.Turn(line: $0.line.text, kind: $0.kind, hands: $0.hands) }
        var card: CrisisCard?
        if case .flagged(let care) = screen { card = CrisisCard.forReply(care, settings: model.settings) }
        let push = ErrandRouting.result(id: capture.id, heard: done != nil || screen != nil, screen: screen, turn: turn,
                                        card: card, now: now())
        model.errandToWatch(push)
        ReminderIndex.refresh()  // a reminder it set is in Spotlight's copy too
    }

    /// Delete All: anything still in the folder (a recording that arrived while the wipe ran).
    func wipe() {
        try? FileManager.default.removeItem(at: Self.folder)
        inbox = ErrandInbox()
    }
}

/// The errand turn's first screen, as the door tells it (later tells change nothing on the wrist).
@MainActor
private final class FirstScreen {
    private(set) var screen: TurnDoor.Screened?
    func told(_ result: TurnDoor.Screened) { if screen == nil { screen = result } }
}
