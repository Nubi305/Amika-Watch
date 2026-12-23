// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// memory.py `forget_spoken` and what it calls (review 67 A and its follow-up): "Forget that." is always about their last
// message before it. She asks, with their words in the question; only a clear yes deletes that message and what came from
// it. The rows are memory.py's row for row (MemoryParityTests). What only the iPhone keeps goes in the same transaction:
// each fact's sources, the take-back record, the owed marks, and the ids of the forgotten turns; then
// MemoryStore.onForgot tells the app (Chat, the outbox, her booked lines). There is no Undo for a spoken Forget
// (docs/KNOWN_ISSUES.md).
import Foundation

extension MemoryStore {
    /// memory.py FORGET_ASK_S: her question can be answered this long.
    static let forgetAskSeconds = 300.0
    struct ForgetStillThere: Error {}

    /// Whether `forgetSpoken` may take this message (it changes nothing).
    public func isForget(_ text: String, at: Double? = nil) throws -> Bool {
        if ForgetSpoken.isWhole(text) { return true }
        lock.lock(); defer { lock.unlock() }
        return try forgetAsked(at ?? clock()) != nil && ForgetSpoken.answer(text) != nil
    }

    /// Does what "Forget that." (or the answer to her question) asks, and reads back; nil when the message is neither: it
    /// drops the question. Never a flagged message, one with words of crisis, or one in a care episode (`later`).
    /// `before`: the message heard just before this one, which her memory may not hold (the hands, a Look). `care`: the
    /// app knows that a care episode is on.
    public func forgetSpoken(_ text: String, at: Double? = nil, turnId: String? = nil, before: String? = nil, care: Bool = false) throws -> ForgetSaid? {
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clock(), turnId = turnId.map { Py.prefix($0, 80) }
        if let turnId, try forgetDone().contains(turnId) { return ForgetSaid(state: .none) }  // this very message was done already
        if let named = ForgetSpoken.topics(in: text), named.rest.isEmpty {  // her-sense: the whole message names the thing
            do {
                if try holdsNamed(named.topics, at: at, care: care) {
                    try forgetMark(nil, at, nil, turnId)
                    return ForgetSaid(state: .later)
                }
                return try forgetNamed(named.topics, ask: text, rest: "", at: at, turnId: turnId)
            } catch { return ForgetSaid(state: .failed) }
        }
        let asked = try forgetAsked(at), strict = ForgetSpoken.isStrict(text)
        let answer = asked == nil || strict ? nil : ForgetSpoken.answer(text)
        let last = strict || answer != nil ? try lastSaid(at, turnId, before.map { Py.prefix($0, 80) }) : nil
        if !strict, answer == nil || asked == nil || last == nil || last?.id != asked?.about {
            if asked != nil { try forgetMark(nil, at, nil, nil) }
            return nil
        }
        if answer == false {
            try forgetMark(nil, at, nil, turnId)
            return ForgetSaid(state: .kept)
        }
        if try care || careUntil(at: at) != nil || last.map({ try isHard($0.id, $0.said) }) == true {
            try forgetMark(nil, at, nil, turnId)
            return ForgetSaid(state: .later)
        }
        guard let last else {
            try forgetMark(nil, at, nil, turnId)
            return ForgetSaid(state: .none)
        }
        guard answer == true else {
            try forgetMark(last.id, at, turnId, turnId)
            return ForgetSaid(state: .ask, quote: ForgetSpoken.quote(last.said), isPrivate: ForgetSpoken.isPrivate(last.said))
        }
        do {
            return try forgetMessage(last.id, at, turnId, asking: asked?.asking ?? "")
        } catch {  // a full or locked disk: nothing went (one transaction), and she says so; her question stands
            if let turnId, !turnId.isEmpty { try? setForgetMeta("forget_done", (forgetDone() + [turnId]).suffix(50).joined(separator: "\n")) }
            return ForgetSaid(state: .failed)
        }
    }

    /// The iPhone's turn (BrainPhoneTurn.snapshots `closing`): what `forgetSpoken` did, and `failed` when it could not run
    /// at all for a plain "Forget that."; nil: an ordinary message.
    public func closeForget(_ text: String, turnId: String, before: String?, care: Bool = false) -> ForgetSaid? {
        do { return try forgetSpoken(text, turnId: turnId, before: before, care: care) } catch { return ForgetSpoken.isWhole(text) ? ForgetSaid(state: .failed) : nil }
    }

    /// memory.py `_is_hard`: a message her voice never deletes: flagged, around a flagged one, or with words of crisis:
    /// the memory rule's, and the phrase screen's, for a flag that is late or missing.
    func isHard(_ turnId: String, _ text: String) throws -> Bool {
        if MemoryRules.distress.test(text) || CrisisScreen.phraseFlag(text, previous: nil) { return true }
        return !(try read("SELECT 1 FROM flagged_turns WHERE turn_id = ? UNION SELECT 1 FROM care_turns WHERE turn_id = ?",
                          [.text(turnId), .text(turnId)])).isEmpty
    }

    private func forgetMeta(_ name: String) throws -> String? {
        try read("SELECT value FROM meta WHERE name = ?", [.text(name)]).first?[0].text
    }

    func setForgetMeta(_ name: String, _ value: String?) throws {
        if let value {
            try write("INSERT INTO meta (name, value) VALUES (?, ?) ON CONFLICT(name) DO UPDATE SET value = excluded.value", [.text(name), .text(value)])
        } else {
            try write("DELETE FROM meta WHERE name = ?", [.text(name)])
        }
    }

    /// The messages that were a "forget that" or the answer to her question (the newest 50): nothing is learned of them.
    func forgetDone() throws -> [String] {
        (try forgetMeta("forget_done") ?? "").components(separatedBy: "\n").filter { !$0.isEmpty }
    }

    /// Whether message `turnId` was a Forget that is done.
    func isForgetDone(_ turnId: String) throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        return try forgetDone().contains(Py.prefix(turnId, 80))
    }

    /// memory.py `_forget_mark`: the message she asks about and the one she asked in (ids only, never words; nil: no
    /// question), and the message that was dealt with.
    func forgetMark(_ about: String?, _ at: Double, _ asking: String?, _ turnId: String?) throws {
        try setForgetMeta("forget_ask", about.map { "\(Int(at))\n\($0)\n\(asking ?? "")" })
        if let turnId, !turnId.isEmpty {
            try setForgetMeta("forget_done", (forgetDone().filter { $0 != turnId } + [turnId]).suffix(50).joined(separator: "\n"))
        }
    }

    /// The message she asked about in the last `forgetAskSeconds`, and the one she asked in.
    private func forgetAsked(_ at: Double) throws -> (about: String, asking: String)? {
        let kept = (try forgetMeta("forget_ask") ?? "").components(separatedBy: "\n")
        guard kept.count == 3, let when = Int(kept[0]), case let since = at - Double(when), since >= 0, since <= Self.forgetAskSeconds else { return nil }
        return (kept[1], kept[2])
    }

    /// memory.py `_last_said`: their last message before this one, however short; the messages of a "forget that" itself
    /// are passed over. nil when there is none, or when the message just before is one she does not hold (`before`).
    private func lastSaid(_ at: Double, _ turnId: String?, _ before: String?) throws -> (id: String, said: String)? {
        let done = Set(try forgetDone())
        if let before, before != turnId, !done.contains(before),
           try read("SELECT 1 FROM turns WHERE turn_id = ? LIMIT 1", [.text(before)]).isEmpty { return nil }
        for row in try read("SELECT turn_id, user_text FROM turns WHERE kind = 'talk' AND at <= ? ORDER BY id DESC LIMIT 120", [.real(at)]) {
            let id = row[0].text ?? "", said = row[1].text ?? ""
            if id != turnId, !done.contains(id), !ForgetSpoken.isStrict(said) { return (id, said) }
        }
        return nil
    }

    /// memory.py `_forget_messages`: deletes the message and what came from it, and the turn she asked in, in one
    /// transaction, and reads her memory again. Every other message stays.
    private func forgetMessage(_ id: String, _ at: Double, _ turnId: String?, asking: String) throws -> ForgetSaid {
        try atomically { try unrecorded {
            func keys() throws -> Set<String> { Set(try read("SELECT key FROM facts UNION SELECT key FROM threads").compactMap { $0[0].text }) }
            let heldBefore = try keys()
            let said = try read("SELECT user_text FROM turns WHERE turn_id = ?", [.text(id)]).compactMap { $0[0].text }
            let notes = try ["facts", "fact_history"].flatMap { try read("SELECT text, turn_id FROM \($0) ORDER BY id") }
            var known = Set(notes.filter { $0[1].text != id }.map { ForgetSpoken.sameWords($0[0].text ?? "") })  // what other messages told her stays
            for row in try read("SELECT text FROM takeback WHERE tbl = 'facts' AND existed = 1 AND turn_id = ? AND (f_turn_id IS NULL OR f_turn_id != ?)",
                                [.text(id), .text(id)]) { known.insert(ForgetSpoken.sameWords(row[0].text ?? "")) }
            try unlearnTurn(id)
            let turns = Set([id] + (asking.isEmpty ? [] : [asking]))
            let texts = said + notes.filter { $0[1].text == id }.compactMap { $0[0].text }
            // the rows only the iPhone keeps, the turns by id, and whoever listens (MemoryStoreForget.swift)
            try forgetTurnsSaid(keys: heldBefore.subtracting(keys()).sorted(), words: texts, turnIds: turns, but: turnId)
            for t in turns.sorted() { try write("DELETE FROM promise_marks WHERE turn_id = ?", [.text(t)]) }
            let now = try ["facts", "fact_history", "threads"].flatMap { try read("SELECT text FROM \($0)").compactMap { $0[0].text } }
            let mine = try ["turns WHERE", "facts WHERE kind != 'list' AND", "fact_history WHERE"].contains {
                !(try read("SELECT 1 FROM \($0) turn_id = ?", [.text(id)])).isEmpty
            }
            let whole = Set(said.map(ForgetSpoken.sameWords)).subtracting(known).subtracting([""])
            if mine || now.contains(where: { whole.contains(ForgetSpoken.sameWords($0)) }) { throw ForgetStillThere() }
            let parts = Set(said.flatMap(MemoryRules.sentences).filter { MemoryRules.stems($0).count >= 2 }.map(ForgetSpoken.sameWords))
            let others = now + (try read("SELECT turn_id, user_text FROM turns").filter { $0[0].text != turnId }.compactMap { $0[1].text })
            let left = Set(others.map(ForgetSpoken.sameWords)).filter { t in parts.contains { " \(t) ".contains(" \($0) ") } }.count
            var gone: [String] = []
            for (n, text) in texts.enumerated() where !gone.contains(text) && (n < said.count || !now.contains(text)) { gone.append(text) }
            try forgetMark(nil, at, nil, turnId)
            return ForgetSaid(state: .gone, left: left, turns: turns.sorted(), texts: gone)
        } }
    }

    /// memory.py `_unlearn_turn`: what the message changed is as before: by the take-back record, and past its hours by the
    /// times and turn ids of what the message left. A plan it moved or called off, and a home or a job it replaced, come back.
    private func unlearnTurn(_ id: String) throws {
        let times = Set(try read("SELECT COALESCE(valid_from, at) FROM facts WHERE turn_id = ? AND kind != 'list'", [.text(id)]).compactMap { $0[0].real })
        _ = try takeBack(turnIds: [id])
        for row in try read("SELECT key, COALESCE(valid_from, at) FROM facts WHERE turn_id = ? AND kind != 'list' ORDER BY id", [.text(id)]) {
            try forgetRestore(row[0].text ?? "", since: row[1].real ?? 0)
        }
        try dropHistory("turn_id = ?", [.text(id)])
        try write("DELETE FROM takeback WHERE f_turn_id = ?", [.text(id)])  // nor does the record of a later write hold it
        for since in times.sorted() {
            // another message has the very same time: what closed then may be its doing
            if !(try read("SELECT 1 FROM turns WHERE at = ? AND turn_id != ? LIMIT 1", [.real(since), .text(id)])).isEmpty { continue }
            for row in try read("SELECT key FROM fact_history WHERE replaced_at = ? AND key NOT IN (SELECT key FROM facts) "
                                + "AND COALESCE(why, 'changed') IN ('changed', 'retired') ORDER BY id", [.real(since)]) {
                try forgetRestore(row[0].text ?? "", since: since)
            }
            try write("UPDATE threads SET state = CASE WHEN asked_at IS NULL THEN 'open' ELSE 'asked' END, settled_at = NULL "
                      + "WHERE settled_at = ?", [.real(since)])
        }
    }

    /// memory.py `_restore`: the fact goes, and what it replaced or closed since `since` comes back, with its thread.
    private func forgetRestore(_ key: String, since: Double) throws {
        try write("DELETE FROM facts WHERE key = ?", [.text(key)])
        try write("DELETE FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads')", [.text(key)])
        try write("DELETE FROM threads WHERE key = ? AND said_at >= ?", [.text(key), .real(since)])
        let old = try read("SELECT id, kind, text, at, replaced_at, valid_from, turn_id FROM fact_history WHERE key = ? AND replaced_at >= ? ORDER BY id LIMIT 1",
                           [.text(key), .real(since)]).first
        try dropHistory("key = ? AND replaced_at >= ?", [.text(key), .real(since)])
        guard let old else { return }
        let kind = old[1].text ?? "", text = old[2].text ?? ""
        let on = ["said", "learned"].contains(kind) ? MemoryRules.eventDay(text, said: day(old[3].real ?? 0)) : nil
        let person: MemoryValue = kind == "person" ? (Self.personHead.match(text)?.group(1)).map { .text($0) } ?? .null : .null
        try write("INSERT INTO facts (key, kind, text, at, event_on, person, vec, valid_from, turn_id) VALUES (?, ?, ?, ?, ?, ?, NULL, ?, ?)",
                  [.text(key), old[1], old[2], old[3], on.map { .text($0.iso) } ?? .null, person, old[5], old[6]])
        try write("UPDATE threads SET text = ?, event_on = ? WHERE key = ?", [.text(MemoryRules.oneLine(text)), on.map { .text($0.iso) } ?? .null, .text(key)])
        if key == "work" { try sameBoss(old[4]) }
    }
    private static let personHead = PyRegex(#"(.+?) is "#)
}
