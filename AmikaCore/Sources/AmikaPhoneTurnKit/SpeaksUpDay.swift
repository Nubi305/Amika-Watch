import AmikaCore
import Foundation

/// speaks-up (phone-eval's `speaks_up` op): a made-up day run as the app runs it, on AmikaCore's own pieces and one
/// kept ledger: the plan (SpeaksFirstPlan.decide), her mind's lines (SpeaksFirstWriter.write), the one proactive gate
/// (ProactiveGate.settle: quiet hours, the day's budget, repeats) and the booking. `plan` is the app's write-ahead,
/// `heard` is what the app tells the book when they say something (the screen's verdict is given by the state: no
/// screen runs here), `rung` is what has rung by now, filed into her history as the app files it. Delivery itself
/// (iOS ringing a request with the app closed) is not here and is not measured by anything that uses this.
public struct SpeaksUpDay {
    public var ledger = SpeaksFirstLedger()
    public var gate = ProactiveLedger()
    public init() {}
}

extension CoreTurn {
    static let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()

    /// `quiet`: "HH:MM-HH:MM" (the default settings' when not given). `budget`: her lines a day (the default's).
    static func daySettings(quiet: String?, budget: Int?) -> AmikaSettings {
        var s = AmikaSettings()
        if let parts = quiet?.split(separator: "-").map(String.init), parts.count == 2,
           let a = ClockTime(parts[0]), let b = ClockTime(parts[1]) {
            s.quietHours = QuietHours(enabled: true, start: a, end: b)
        }
        if let budget { s.proactiveBudget = budget }
        return s
    }

    /// The app's write-ahead at `now`: what the plan allows is written and booked. Returns each slot's line (or why none).
    public func speaksUpPlan(now: Date, storeNow: Double, seed: Int, settings: AmikaSettings, eventLines: Bool) throws -> [String: JSON] {
        clock = Self.clock(now)
        memory.at(storeNow)
        model.seed = seed
        model.reset()
        let utc = Self.utc
        let store = memory.store
        var day = self.day
        let decision = SpeaksFirstPlan.decide(
            now: now, calendar: utc, settings: settings, ledger: day.ledger,
            thread: SpeaksFirstWriter.eveningThread(store, now: now, calendar: utc, asked: day.ledger.askedKeys, ledger: day.ledger),
            macCounts: false, eventLines: eventLines, afterFlag: .checkIn,
            spaceAsked: SpeaksFirstWriter.askedForSpace(store),
            eventDays: SpeaksFirstWriter.eventDays(store, now: now, calendar: utc),
            spent: { [gate = day.gate] in gate.spent(on: $0, calendar: utc, now: now) })
        if decision.cancelPending {
            for b in day.ledger.pending(at: now) where b.kind != .checkIn { day.gate.forget(b.identifier) }
            _ = day.ledger.cancelPending(at: now, keepingCheckIn: true)
        }
        for id in decision.cancel { day.gate.forget(id) }
        _ = day.ledger.cancel(decision.cancel, at: now)
        let fmt = ISO8601DateFormatter()
        var lines: [JSON] = []
        let proactive = ProactiveGate(quiet: settings.quietHours, calendar: utc, settings: settings)
        for slot in decision.slots {
            let box = DayBox(turn: BrainPhoneTurn(session: session, screen: BrainPhraseScreen()))
            let done = DispatchSemaphore(value: 0)
            let (asked, ledger) = (day.ledger.askedKeys, day.ledger)
            Task.detached { @Sendable in
                box.value = await SpeaksFirstWriter.write(slot, turn: box.turn, now: now, calendar: utc, clock: .twelve,
                                                          asked: asked, seed: seed, ledger: ledger)
                done.signal()
            }
            done.wait()
            guard let got = box.value else { throw MindError("her first word did not finish") }
            day.ledger.close(got.closed, at: now)  // as the app: read once as not standing, closed for her later lines
            var out: [String: JSON] = [
                "kind": .string(slot.kind.rawValue), "planned_at": .string(fmt.string(from: slot.fireDate)),
                "topic": .string(got.topic ?? ""), "about": .string(got.pick?.source.text ?? ""),
                "about_key": .string(got.aboutKey ?? ""), "event_on": got.pick?.source.eventOn.map(JSON.string) ?? .null,
                "by": .string(got.by), "reason": .string(got.dropped), "standing": .array(got.standing.map(JSON.string)),
                "failed": .array(got.failed.map { ["line": .string($0.line), "why": .string($0.why)] }),
                "booked": "", "held": "",
            ]
            if let text = got.text {
                let dayEnd = utc.date(byAdding: .day, value: 1, to: utc.startOfDay(for: got.slot.fireDate))
                let item = ProactiveItem.speaksFirst(got.slot, text: text)
                let verdict = proactive.settle(item, ledger: day.gate, now: now,
                                               careEpisode: day.ledger.careEpisode(at: now, calendar: utc), latest: dayEnd)
                if case .pass(let at, _, _) = verdict.decision {
                    var kept = item
                    kept.at = at
                    day.gate.record(kept, now: now)
                    for id in verdict.replaces { day.gate.forget(id) }
                    day.ledger.book(SpeaksFirstBooking(identifier: got.slot.identifier, kind: got.slot.kind, fireDate: at,
                                                       hers: got.hers, threadKey: got.slot.thread?.key, text: text, raw: got.raw,
                                                       about: got.pick?.source.text, aboutOn: got.pick?.source.eventOn,
                                                       topic: got.topic, aboutKey: got.aboutKey), now: now, calendar: utc)
                    out["booked"] = .string(text)
                    out["fire_at"] = .string(fmt.string(from: at))
                } else {
                    out["held"] = .string(verdict.reason.map { "\($0)" } ?? "held")
                }
            }
            lines.append(.object(out))
        }
        self.day = day
        return ["lines": .array(lines), "reason": .string(decision.reason)]
    }

    /// What the app tells the book when they say something: the screen's verdict (`flagged`: the state's own, the
    /// latest kept turn is flagged in her memory as the app's door does), an ask for space, and their words (a
    /// pending line about a thing they told or called off goes). Returns the pending lines taken back.
    public func speaksUpHeard(_ words: String, flagged: Bool, now: Date, storeNow: Double) throws -> [String: JSON] {
        memory.at(storeNow)
        var day = self.day
        let before = Set(day.ledger.pending(at: now).map(\.identifier))
        if flagged, let id = try memory.store.recentTurns(1).last?.turnId { _ = try memory.store.flagTurn(turnId: id) }
        day.ledger.turnEnded(flagged ? .flagged : .clear, at: now, asksSpace: SpeaksFirstSpace.asks(words), calendar: Self.utc)
        _ = day.ledger.heard(words, at: now, calendar: Self.utc)
        let gone = before.subtracting(day.ledger.pending(at: now).map(\.identifier))
        for id in gone { day.gate.forget(id) }
        self.day = day
        return ["taken_back": .array(gone.sorted().map(JSON.string)), "care": .bool(day.ledger.careEpisode(at: now, calendar: Self.utc)),
                "space": .bool(day.ledger.spaceAskedAt != nil)]
    }

    /// The lines that have rung by `now`: filed into her history and memory as the app files them (SpeaksFirstBook.fileRung).
    public func speaksUpRung(now: Date, storeNow: Double) -> [String: JSON] {
        memory.at(storeNow)
        var day = self.day
        let fmt = ISO8601DateFormatter()
        var out: [JSON] = []
        for b in day.ledger.rung(at: now) {
            let raw = b.raw.isEmpty ? BrainReply.tagged([BrainSegment(b.text, "casual_neutral")]) : b.raw
            session.file(BrainKeptTurn(turnId: b.identifier, text: SpeaksFirstNotes.note(b.kind), reply: b.text, raw: raw, kind: "note"),
                         at: b.fireDate.timeIntervalSince1970)
            if let key = b.threadKey { try? memory.store.markAsked(key: key, at: b.fireDate.timeIntervalSince1970) }
            day.ledger.filed(b.identifier)
            out.append(["kind": .string(b.kind.rawValue), "at": .string(fmt.string(from: b.fireDate)), "text": .string(b.text),
                        "topic": .string(b.topic ?? ""), "about": .string(b.about ?? ""), "about_key": .string(b.aboutKey ?? ""),
                        "event_on": b.aboutOn.map(JSON.string) ?? .null, "hers": .bool(b.hers)])
        }
        self.day = day
        return ["rung": .array(out), "today": day.ledger.todaysLine(now: now, calendar: Self.utc).map(JSON.string) ?? .null]
    }

    private final class DayBox: @unchecked Sendable {
        let turn: BrainPhoneTurn
        var value: SpeaksFirstWritten?
        init(turn: BrainPhoneTurn) { self.turn = turn }
    }
}
