// She greets them when the app opens or comes back (docs/briefs/alive-phone.md, step 2; D-27810). When and what are
// AmikaCore's (OpenGreeting, OpenGreetingWriter; tested on Linux): her mind writes the line when it is on this phone,
// else a short rule-built line of the same moment. Here: what she knows (Chat's last line, an event of theirs that
// just ended), the checks again after the write, her line into Chat, a wave, and her voice when it is on.
//
// Opening the app is the person's prompt: this is an answer, not an unprompted line, so the proactive gate's budget
// (D-27809) is not spent. Crisis first: nothing in a care episode (R-2200), and nothing if a turn of theirs started
// or Delete All ran while she wrote.
import Foundation
import os
import AmikaCore

@MainActor
enum PhoneOpenGreeting {
    private static let lastKey = "amika.openGreeting.lastAt"
    /// Her recent openers (OpenerStore, steal sweep #10). Delete All sweeps it with the other keys.
    private static let openersKey = OpenerStore.key

    /// UI tests start from none, so a greeting does not depend on an earlier test's (OpenGreetingUITests).
    private static func openers(_ defaults: UserDefaults) -> OpenerStore {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), let data = defaults.data(forKey: openersKey),
              let store = try? JSONDecoder().decode(OpenerStore.self, from: data) else { return OpenerStore() }
        return store
    }
    /// Her drives (Drives, steal sweep #8): when each was last given to her greeting. Delete All sweeps it.
    private static func drives(_ defaults: UserDefaults) -> Drives {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), let data = defaults.data(forKey: Drives.key),
              let kept = try? JSONDecoder().decode(Drives.self, from: data) else { return Drives() }
        return kept
    }
    /// Home is on screen (first run finished): set by PhoneRootView's task.
    static var rootShown = false
    private static var running = false
    private static let voice = AVSpeechSynthesizerBox()

    /// UI tests: no greeting unless `-AmikaGreet` (other tests read Chat as they seeded it).
    private static var allowed: Bool {
        let args = ProcessInfo.processInfo.arguments
        return !args.contains("-AmikaUITest") || args.contains("-AmikaGreet")
    }

    static func opened(model: PhoneModel, now: Date = Date()) async {
        guard allowed, rootShown, !running else { return }
        running = true  // before the calendar read below: a second opening meanwhile must not greet too
        defer { running = false }
        let defaults = UserDefaults.standard
        // A UI test's greeting does not hang on the runner's real hour (R-024): no quiet hours there.
        let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")
        let quiet = !uiTest && model.settings.quietHours.contains(now, calendar: .current)
        var moment = OpenGreetingMoment(now: now, lastTalk: model.chat.last?.at,
                                        lastGreeting: defaults.object(forKey: lastKey) as? Date,
                                        endedEvent: nil,
                                        afterCare: SpeaksFirstPhone.book.ledger.endedUnanswered(at: now))
        let busy = model.phoneTurnActive || model.streaming.isBusy
        // The care episode, not the hold (review-64 MUST 1): after a flag and one clear turn, no greeting in the window.
        let care = SpeaksFirstPhone.careEpisode(at: now)
        guard OpenGreeting.due(moment, careHold: care, busy: busy, quiet: quiet) else { return }
        defaults.set(now, forKey: lastKey)  // once per opening, even if her mind is slow
        if let ended = await endedEvent(model: model, now: now) { moment.endedEvent = OpenGreeting.eventWord(ended, care: await PhoneTomorrow.sore()) }
        let wiped = DeleteAll.Unfinished.pending(.standard)
        var store = openers(defaults)
        var line = OpenGreetingLine(text: store.pick(OpenGreeting.fallbacks(moment, calendar: .current), now: now), hers: false)
        // Why now, as facts (never in care: the care episode is checked above and after the write).
        var drives = drives(defaults)
        let hour = Double(Calendar.current.component(.hour, from: now))
        let drive = drives.strongest(DriveInputs(now: now, lastTalk: moment.lastTalk, endedEvent: moment.endedEvent,
                                                 hour: hour, careHold: care || moment.afterCare))
        #if canImport(MindLlama)
        if !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") {
            PhoneHerMind.shared.prepareIfReady()
            if let turn = PhoneHerMind.shared.turn {
                line = await OpenGreetingWriter.write(moment, turn: turn, calendar: .current, openers: store, drive: drive)
            }
        }
        #endif
        // Checked again after the write (bounded: OpenGreetingWriter.limit): a flag, a turn of theirs, Delete All, or
        // quiet hours begun while she wrote mean no greeting (review-64).
        let quietNow = !uiTest && model.settings.quietHours.contains(Date(), calendar: .current)
        guard !quietNow, !SpeaksFirstPhone.careEpisode(), !model.phoneTurnActive, !model.streaming.isBusy,
              DeleteAll.Unfinished.pending(.standard) == wiped, !wiped else { return }
        AliveCue.gesture(.greeting)  // she turns to them and waves (the pack's wave clip, when it has one)
        model.addHerGreeting(line.text, at: Date())
        store.record(line.text, at: Date())
        if line.hers, let drive {   // her mind was given it: it empties
            drives.gave(drive.kind, at: Date())
            if let data = try? JSONEncoder().encode(drives) { defaults.set(data, forKey: Drives.key) }
        }
        if !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), let data = try? JSONEncoder().encode(store) {
            defaults.set(data, forKey: openersKey)
        }
        AmikaLog.app.info("greeting on open, by \(line.hers ? "her mind" : "rule", privacy: .public)")
        // Never aloud on a call or with her sound going to the car (review-64; the gate's rule for her other lines):
        // the line shows, her voice waits.
        let speaks = !uiTest && OpenGreeting.speaksAloud(voice: model.settings.voice, quiet: quietNow,
                                                         presence: PhoneProactive.presence)
        if speaks, await LiteVoice.shared.speak(line.text) == nil {
            voice.speak(line.text)  // her own voice is not on this phone yet: the system voice, her mouth moving with it
        }
    }

    /// The title of an event of theirs that ended within the last three hours, with Calendar context on and access granted.
    private static func endedEvent(model: PhoneModel, now: Date) async -> String? {
        guard model.settings.calendarContext, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return nil }
        let source = EventKitCalendarSource()
        guard source.access == .granted else { return nil }
        let ended = (await source.read(from: now.addingTimeInterval(-OpenGreeting.eventWindow - 6 * 3600), to: now) ?? [])
            .filter { !$0.isAllDay && ($0.end ?? $0.start) <= now && now.timeIntervalSince($0.end ?? $0.start) <= OpenGreeting.eventWindow }
            .max { ($0.end ?? $0.start) < ($1.end ?? $1.start) }
        return ended?.title
    }
}
