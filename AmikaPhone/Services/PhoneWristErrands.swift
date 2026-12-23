// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// ways-in step 2 (docs/briefs/ways-in.md): an errand recorded on the Watch arrives as a file (WatchConnectivity
// transferFile, which wakes this app in the background). It is read into memory and its file deleted at once; the
// recording goes through the one door as a turn of the Watch's (`turn(text:pcm:source:)`: transcribed on this iPhone,
// the crisis screen first, then her hands under AGENT.md's switches, then her mind), and the Watch gets back where it
// stands: thinking when it starts, then done, needs you or blocked, with one line and her choices (AmikaCore
// ErrandRouting). A flagged errand gets the fixed crisis reply and its own card, never her words. Run once only, and
// a resend gets the same result again (ErrandInbox, review-53 MUST 2); a screen first told `unknown` is waited for
// until its late verdict, so a late flag still puts the card on the wrist (MUST 3); her choices are the bookings her
// hands listed, never words split from her line (MUST 4). NOT MEASURED: a background wake long enough to transcribe and answer, on a real iPhone (docs/LAB.md).
import Foundation
import UIKit
import AmikaCore

@MainActor
final class PhoneWristErrands {
    static let shared = PhoneWristErrands()
    private static let inboxKey = "amika.errands.inbox"
    /// The errands run and their results (no audio, no transcript: her one line and the stage), in UserDefaults, which
    /// Delete All empties; a run in progress is never saved (ErrandInbox).
    private var inbox: ErrandInbox = UserDefaults.standard.data(forKey: PhoneWristErrands.inboxKey)
        .flatMap { try? JSONDecoder().decode(ErrandInbox.self, from: $0) } ?? ErrandInbox() {
        didSet { if let data = try? JSONEncoder().encode(inbox) { UserDefaults.standard.set(data, forKey: Self.inboxKey) } }
    }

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
        guard let model = PhoneIntentDoor.model else { return }  // not started yet: nothing marked, the Watch sends it again
        let now = { Date().timeIntervalSince1970 }
        switch inbox.arrive(capture.id, now: now()) {
        case .running: return  // a resend while it runs: its result goes when it ends
        case .settled(let push):  // ran already: the same result again, so the Watch deletes its copy
            model.errandToWatch(push)
            return
        case .new: break
        }
        model.errandBegan(capture.id)
        model.errandToWatch(ErrandResultPush(id: capture.id, stage: .thinking, line: "", timestamp: now()))
        var reader = WavStreamReader(sampleRate: Int(capture.sampleRate))
        let pcm = bytes.flatMap { try? reader.feed($0) } ?? Data()
        // The turn may outlast the wake WatchConnectivity gave: ask for the background time iOS allows.
        let task = UIApplication.shared.beginBackgroundTask(withName: "amika.errand")
        defer { if task != .invalid { UIApplication.shared.endBackgroundTask(task) } }
        let first = FirstScreen()
        // care-after M5: a flag's result (the fixed crisis line and its card) goes the moment it lands, and it is the
        // errand's only one: what her mind is still making is never waited for.
        let flagged: @MainActor (TurnDoor.Screened) -> Void = { [weak self, weak model] screened in
            guard let self, let model, !first.cardSent,
                  let push = ErrandRouting.atOnce(id: capture.id, screened, settings: model.settings, now: Date().timeIntervalSince1970)
            else { return }
            first.cardSent = true
            self.inbox.settle(push)
            model.errandToWatch(push)
        }
        // care-after: no said time is told (SpeaksFirstPhone.watchSaid), so an errand never answers a check-in; a flag counts.
        let done = pcm.isEmpty ? nil : await model.turn(text: nil, pcm: pcm, source: .watch, onScreened: { first.told($0); flagged($0) },
                                                         onLate: { first.late($0); flagged($0) })
        // What the hands wait for after this turn, read before anything else can run (never from her line's words).
        let choices = ErrandChoices.waiting(listed: PhoneHands.shared.slot.asked?.among,
                                            confirming: PhoneHands.shared.after.confirm != nil || PhoneHands.shared.after.proposal != nil)
        let screen = await first.settled(within: TurnDoor.lateWait)
        guard !first.cardSent else { return ReminderIndex.refresh() }
        let turn = done.map { ErrandRouting.Turn(line: $0.line.text, kind: $0.kind, hands: $0.hands) }
        var card: CrisisCard?
        if case .flagged(let care) = screen { card = CrisisCard.forReply(care, settings: model.settings) }
        // Heard: the recording held sound. A door that took no turn says so (ErrandRouting.noTurn), never "no words".
        let push = ErrandRouting.result(id: capture.id, heard: !pcm.isEmpty, screen: screen, turn: turn,
                                        card: card, choices: choices, now: now())
        inbox.settle(push)
        model.errandToWatch(push)
        ReminderIndex.refresh()  // a reminder it set is in Spotlight's copy too
    }

    /// Delete All: anything still in the folder (a recording that arrived while the wipe ran).
    func wipe() {
        try? FileManager.default.removeItem(at: Self.folder)
        inbox = ErrandInbox()
        UserDefaults.standard.removeObject(forKey: Self.inboxKey)
    }
}

/// The errand turn's screen, as the door tells it: its first tell, and after an `unknown` its late one (review-53
/// MUST 3: a flag that comes late still reaches the wrist as the card).
@MainActor
private final class FirstScreen {
    private(set) var screen: TurnDoor.Screened?
    private var lateTold: TurnDoor.Screened?
    var cardSent = false
    func told(_ result: TurnDoor.Screened) { if screen == nil { screen = result } }
    func late(_ result: TurnDoor.Screened) { if lateTold == nil { lateTold = result } }

    /// The screen the wrist goes by: the first tell when it was flagged or clear; after an `unknown`, the late verdict,
    /// polled for until it comes or `seconds` pass (then still `unknown`: the wrist says the words are in Chat).
    func settled(within seconds: TimeInterval) async -> TurnDoor.Screened? {
        guard screen == .unknown else { return screen }
        let clock = ContinuousClock(), deadline = clock.now + .seconds(seconds)
        while lateTold == nil, clock.now < deadline { try? await Task.sleep(for: .milliseconds(200)) }
        return ErrandRouting.screen(first: screen, late: lateTold)
    }
}
