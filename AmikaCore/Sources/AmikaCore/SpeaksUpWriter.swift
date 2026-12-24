import Foundation

// speaks-up (D-27851): the writing side. For one slot: the closed rules pick candidates (SpeaksUp.candidates); her mind
// is asked, with no persona, whether the first still stands given what they said since (one word); her mind then writes
// one sentence inside the frame, with her persona, as her open greeting is written (straight to her model: nothing goes
// to her memory or her history until the line rings); the check holds the sentence to their words; after `SpeaksUp.tries`
// failures the fixed plain line of the same kind stands in, so a day with something to say is never silent.

public enum SpeaksUpWriter {
    /// What her memory gives the pick for a ring.
    public static func candidates(_ store: MemoryStore, kind: SpeaksFirstKind, ring: Date, calendar: Calendar,
                                  asked: Set<String> = [], ledger: SpeaksFirstLedger? = nil) -> [SpeaksUpPick] {
        let ringDay = SpeaksFirstOpening.iso(ring.timeIntervalSince1970, calendar)
        let found = SpeaksFirstWriter.sources(store, ringDay: ringDay)
        let facts = (try? store.facts()) ?? []
        let said = facts.filter { $0.kind == "said" && ($0.eventOn ?? "").isEmpty }
            .map { SpeaksFirstSource(key: $0.key, text: $0.text, eventOn: nil, at: $0.at) }
        var past = ledger?.speaksUp(calendar: calendar) ?? SpeaksUpPast()
        past.asked.formUnion(asked)
        // a thing she asked about in a conversation (her memory's own follow-up) is asked
        past.asked.formUnion(((try? store.threads()) ?? []).filter { $0.state == "asked" }.map(\.key))
        past.flags += (try? store.flaggedTimes()) ?? []
        return SpeaksUp.candidates(kind: kind, ring: ring, calendar: calendar, dated: found.dated, said: said,
                                   heard: SpeaksFirstWriter.heard(store), notes: SpeaksFirstWriter.notes(store),
                                   people: ((try? store.people()) ?? []).map(\.name), care: CareSubjects.read(store),
                                   past: past, flaggedKeys: (try? store.flaggedFacts()) ?? [],
                                   own: facts.filter { $0.kind == "said" }.map(\.text))
    }

    enum Asked { case text(String), cancelled, failed }

    /// Her model's answer to `messages`, up to `limit` characters. Cancelled: a turn of theirs began.
    static func ask(_ model: any BrainModel, _ messages: [BrainMessage], limit: Int) async -> Asked {
        var raw = ""
        do {
            for try await piece in model.stream(messages) {
                if Task.isCancelled { return .cancelled }
                raw += BrainSegmentStream.unmarked(piece)
                if raw.count > limit { break }
            }
        } catch {
            return Task.isCancelled ? .cancelled : .failed
        }
        // a cancelled task's stream ends as a finished one does: what it gave is no line of hers (a turn of theirs began)
        if Task.isCancelled { return .cancelled }
        return .text(raw)
    }

    /// How many candidates her mind is asked about before the slot is left empty.
    static let reads = 3

    /// The line for `slot`, or nil when a turn of theirs began while she wrote (nothing is booked; tried again later).
    static func write(_ slot: SpeaksFirstSlot, session: BrainSession, store: MemoryStore, calendar: Calendar,
                      asked: Set<String>, ledger: SpeaksFirstLedger?, seed: Int?, closed: Set<String> = []) async -> SpeaksFirstWritten? {
        let nothing = slot.kind == .morning ? "no opener" : "no thread"
        // `closed`: things this write-ahead already read as not standing (one reading holds for all its lines)
        let picks = candidates(store, kind: slot.kind, ring: slot.fireDate, calendar: calendar, asked: asked, ledger: ledger)
            .filter { pick in pick.source.map { !closed.contains($0.key) } ?? true }
        guard !picks.isEmpty else { return SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: nothing) }
        let heardAll = SpeaksFirstWriter.heard(store)
        // the ledger's memory of it: a thing once read as not standing stays closed until a new line of theirs bears on it
        let shutBefore = ledger?.closedThings ?? [:]
        let open = picks.filter { pick in
            guard let s = pick.source, let at = shutBefore[s.key] else { return true }
            return !SpeaksUp.laterWords(s, heard: heardAll.filter { $0.at > at }).isEmpty
        }
        guard !open.isEmpty else { return SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: "nothing stands") }
        if Task.isCancelled { return nil }
        guard !picks.isEmpty else { return SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: nothing) }
        let heard = heardAll
        var standing: [String] = []
        var shut: [String] = []
        var chosen: SpeaksUpPick?
        for pick in open.prefix(reads) {
            if let source = pick.source {
                let later = SpeaksUp.laterWords(source, heard: heard)
                if SpeaksUp.changedInWords(source, heard: heard) {
                    // moved, pushed, postponed or called off by name: closed by their words, her mind not asked
                    standing.append("\(pick.topic.rawValue): changed in their words")
                    shut.append(source.key)
                    continue
                } else if later.isEmpty {
                    standing.append("\(pick.topic.rawValue): ON, nothing later bears on it")
                } else {
                    // a question about how it went is asked twice, in two framings (found on her real mind: it read the
                    // plan as OFF and "how it went" as ON for the same words): is the plan as it was, then may she ask
                    var readings: [SpeaksUp.Standing] = []
                    let framings = pick.topic == .went || (pick.topic == .person && !(source.eventOn ?? "").isEmpty) ? [true, false] : [false]
                    var unread = false
                    for plan in framings {
                        switch await ask(session.model, SpeaksUp.standingPrompt(pick, later: later, ring: slot.fireDate, calendar: calendar, plan: plan), limit: 24) {
                        case .cancelled: return nil
                        case .failed: unread = true
                        case .text(let raw): readings.append(SpeaksUp.standing(raw))
                        }
                        if unread || readings.last != .on { break }
                    }
                    if unread { standing.append("\(pick.topic.rawValue): not read"); continue }  // not known to stand: silent
                    let read = readings.last ?? .unsure
                    standing.append("\(pick.topic.rawValue): \(read.rawValue)")
                    if read != .on { shut.append(source.key); continue }
                }
            }
            chosen = pick
            break
        }
        guard let pick = chosen else {
            var none = SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: "nothing stands")
            none.standing = standing
            none.closed = shut
            return none
        }
        let held = session.persona.userName.trimmingCharacters(in: .whitespaces)
        let people = ((try? store.people()) ?? []).map(\.name)
        let form = seed ?? Int(SpeaksFirstOpening.iso(slot.fireDate.timeIntervalSince1970, calendar).replacingOccurrences(of: "-", with: "")) ?? 0
        var failed: [SpeaksUpFailed] = []
        var passed: String?, raw = "", prompt: [BrainMessage] = []
        // a sore subject, or a sentence with no word of its own to name: the fixed line, her mind not asked
        let writes = !pick.sore && !pick.unsure && (pick.source.map { !MemoryRules.topic($0.text).isEmpty } ?? true)
        if writes {
            let persona = session.persona
            var lead = [BrainMessage(role: "system", content: persona.stablePrompt())]
            for (user, her) in persona.examples {
                lead += [BrainMessage(role: "user", content: user), BrainMessage(role: "assistant", content: her)]
            }
            let block = persona.nowBlock(BrainClock.at(slot.fireDate, timeZone: calendar.timeZone))
            tries: for attempt in 0..<SpeaksUp.tries {
                let instruction = SpeaksUp.instruction(pick, ring: slot.fireDate, calendar: calendar, heldName: held.isEmpty ? nil : held,
                                                       plainer: attempt > 0)
                prompt = lead + [BrainMessage(role: "user", content: block + "\n\n" + instruction)]
                switch await ask(session.model, prompt, limit: 400) {
                case .cancelled: return nil
                case .failed: break tries
                case .text(let said):
                    raw = said
                    switch SpeaksUp.check(said, pick: pick, ring: slot.fireDate, calendar: calendar, heldName: held.isEmpty ? nil : held, people: people) {
                    case .pass(let text): passed = text; break tries
                    case .drop(let why): failed.append(SpeaksUpFailed(line: SpeaksFirstGate.clean(said), why: why))
                    }
                }
            }
        }
        let text = passed ?? SpeaksUp.fixed(pick, seed: form)
        var booked = slot
        booked.thread = pick.asks ? pick.source.map { SpeaksFirstThread(key: $0.key, text: $0.text) } : nil
        let legacy = pick.source.map {
            SpeaksFirstPick(source: $0, thing: "", relation: pick.topic == .today || pick.topic == .eve ? .onTheDay : $0.eventOn == nil ? .open : .dayAfter,
                            line: text, asks: pick.asks, owned: pick.owner == nil)
        }
        var out = SpeaksFirstWritten(slot: booked, text: text, raw: BrainReply.tagged([BrainSegment(text, BrainRules.defaultEmotion)]),
                                     hers: true, dropped: "", said: raw.isEmpty ? [] : [BrainSegment(SpeaksFirstGate.clean(raw), BrainRules.defaultEmotion)],
                                     prompt: prompt, pick: legacy)
        (out.topic, out.aboutKey, out.by, out.failed, out.standing) = (pick.topic.rawValue, pick.source?.key, passed == nil ? "fixed" : "mind", failed, standing)
        out.closed = shut
        return out
    }
}
