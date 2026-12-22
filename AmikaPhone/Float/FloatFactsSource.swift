// The field report on build 51 (docs/briefs/float.md): what her window's line may say, read from what the app already
// has: what she is doing, the reminders and alarms they set, the messages the Mac's digest brought since they left the
// app, their calendar (only when they let her read it), the leave times already worked out, her last reply. Nothing is
// fetched for it but the digest, and only from their own Mac. The words are AmikaCore's (FloatStatus.swift).
import Foundation
import UIKit
import AmikaCore

/// One reading of the app for her window.
struct FloatReading {
    var state: PetState
    var voiceOn: Bool
    var facts: FloatFacts
}

@MainActor
enum FloatFactsSource {
    static weak var model: PhoneModel?
    /// Whom she is sending a reply to right now (their confirmed reply, on its way).
    static var replyingTo: String?
    /// When they last left the app: messages after it are new.
    static var leftAt: Date?
    /// How they show notification previews (read with her booked lines, each minute). Hidden until known.
    static var previews = FloatPreviews.never
    /// The calendar and the leave times are read at most once a minute.
    private static var day: (at: Date, next: [FloatFacts.Next])?
    private static let dayKept: TimeInterval = 60

    static func read(_ now: Date) -> FloatReading? {
        guard let model else { return nil }
        let locked = !UIApplication.shared.isProtectedDataAvailable
        let state = model.petState
        let facts = FloatFacts(doing: FloatFacts.doing(state, replyingTo: replyingTo),
                               due: due(now), messages: messages(model), next: next(model, now),
                               lastReply: lastReply(model), hidden: locked || previews == .never)
        return FloatReading(state: state, voiceOn: model.settings.voice, facts: facts)
    }

    static func left(at date: Date) {
        leftAt = date
        day = nil
    }

    private static func due(_ now: Date) -> [FloatFacts.Due] {
        let hands = PhoneHands.shared
        let coming = hands.ledger.pending(now: now).filter { $0.fireAt - now.timeIntervalSince1970 <= FloatStatus.dueSoon }
        return (coming + hands.firedReminders(now: now)).map {
            // A timer's own text is what it says when it rings; the line has its own words for that.
            FloatFacts.Due(id: $0.id, kind: $0.kind, text: $0.name ?? ($0.kind == .timer ? "" : $0.text),
                           at: Date(timeIntervalSince1970: $0.fireAt))
        }
    }

    /// People they know, waiting since they left. Not one that reads like orders to an AI (D-53).
    private static func messages(_ model: PhoneModel) -> [FloatFacts.Message] {
        guard let leftAt else { return [] }
        return (model.digest?.items ?? [])
            .filter { $0.senderKnown && $0.urgency != .suspicious && $0.urgency != .done && ($0.receivedDate ?? .distantPast) > leftAt }
            .map { FloatFacts.Message(id: $0.id, sender: $0.senderName) }
    }

    private static func next(_ model: PhoneModel, _ now: Date) -> [FloatFacts.Next] {
        let day: [FloatFacts.Next]
        if let kept = self.day, now >= kept.at, now.timeIntervalSince(kept.at) < dayKept {
            day = kept.next
        } else {
            var events: [CalendarEvent] = []
            if model.settings.calendarContext, case .read(let read) = PhoneMorningDay.events(from: now, to: now.addingTimeInterval(FloatStatus.ahead)) {
                events = read.filter { !$0.isAllDay }
            }
            day = events.map { FloatFacts.Next(title: $0.title, at: $0.start, leaveAt: PhoneLeaveTime.leaveAt(title: $0.title, start: $0.start)) }
            self.day = (now, day)
        }
        let set = PhoneHands.shared.ledger.pending(now: now)
            .filter { $0.kind != .timer && $0.fireAt - now.timeIntervalSince1970 > FloatStatus.dueSoon }
            .map { booking -> FloatFacts.Next in
                let words = booking.name ?? booking.text
                return FloatFacts.Next(title: words.isEmpty ? (booking.kind == .alarm ? "Alarm" : "Reminder") : words,
                                       at: Date(timeIntervalSince1970: booking.fireAt))
            }
        return day + set
    }

    /// Her last line in the chat; never one from a care turn.
    private static func lastReply(_ model: PhoneModel) -> FloatFacts.Said? {
        guard let line = model.chat.last(where: { $0.fromAmika }), line.care == nil else { return nil }
        return FloatFacts.Said(text: line.text, at: line.at)
    }

    /// The digest again (each few minutes while she floats, so a new message shows); the phone's own data rules hold.
    static func refreshMessages() {
        guard let model, model.macPaired else { return }
        Task { await model.refreshDigest() }
    }

    // MARK: her voice

    private static var settings: AmikaSettings { model?.settings ?? AmikaSettings() }

    /// Whether her voice may sound in the window now (FloatSpoken.voiceMayPlay): read when there is something to say.
    static func voiceMayPlay(care: Bool, at now: Date) -> Bool {
        FloatSpoken.voiceMayPlay(on: true, care: care, presence: PhoneProactive.presence,
                                 quiet: settings.quietHours.contains(now, calendar: .current),
                                 snoozedUntil: PhoneProactive.ledger.snoozedUntil, now: now)
    }

    /// Asks the one proactive gate for a spoken update; true: say it now, and it is counted. A pass without her voice
    /// (a call, the car) is given back: the line in the window has already said it.
    static func admit(_ item: ProactiveItem, care: Bool) -> Bool {
        let verdict = PhoneProactive.admit(item, settings: settings, careEpisode: care, latest: item.at, now: item.at)
        guard case .pass(_, _, let voice) = verdict.decision else { return false }
        if voice { PhoneProactive.commit(item.id) } else { PhoneProactive.release(item.id) }
        return voice
    }
}
