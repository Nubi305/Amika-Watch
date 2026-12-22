// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// memory.py `forget_spoken` and what it calls (review 67 A): "Forget that." is the last thing they told her, whatever kind
// of note it became, or the thing she asked them about. The rows are memory.py's row for row (MemoryParityTests). What
// only the iPhone keeps goes in the same transaction: each fact's sources, the take-back record, the owed marks, and the
// ids of the forgotten turns; then MemoryStore.onForgot tells the app (Chat, the Watch, the outbox, her booked lines).
// There is no Undo for a spoken Forget (docs/KNOWN_ISSUES.md).
import Foundation

/// One thing "that" can mean: a message of theirs, or a thread she asked about.
struct ForgetTold {
    var at: Double
    var text: String
    var turnId = ""
    var thread = ""
    var mark: String { !thread.isEmpty ? "thread:\(thread)" : !turnId.isEmpty ? "turn:\(turnId)" : "at:\(text)" }
}

extension MemoryStore {
    /// memory.py FORGET_ASK_S: her "which one?" can be answered this long.
    static let forgetAskSeconds = 300.0
    struct ForgetStillThere: Error {}

    /// Whether `forgetSpoken` would take this message (it changes nothing).
    public func isForget(_ text: String, at: Double? = nil) throws -> Bool {
        if ForgetSpoken.isWhole(text) { return true }
        lock.lock(); defer { lock.unlock() }
        let asked = try forgetAsked(at ?? clock())
        return !asked.isEmpty && ForgetSpoken.answer(text, asked.map(\.text)) != nil
    }

    /// Does what "Forget that." (or the answer to her question) asks, and reads back; nil when the message is neither.
    /// `before`: the message heard just before this one, when she may not have kept it (the hands, a Look): then she asks.
    public func forgetSpoken(_ text: String, at: Double? = nil, turnId: String? = nil, before: String? = nil) throws -> ForgetSaid? {
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clock(), turnId = turnId.map { Py.prefix($0, 80) }
        if let turnId, (try forgetMeta("forget_done") ?? "").components(separatedBy: "\n").contains(turnId) { return ForgetSaid(state: .none) }
        if let named = ForgetSpoken.topics(in: text), named.rest.isEmpty {  // her-sense: the whole message names the thing
            do { return try forgetNamed(named.topics, ask: text, rest: "", at: at, turnId: turnId) } catch { return ForgetSaid(state: .failed) }
        }
        let said = try turnId.flatMap { try read("SELECT at FROM turns WHERE turn_id = ? LIMIT 1", [.text($0)]).first?[0].real }
        let asked = try forgetAsked(said ?? at), strict = ForgetSpoken.isStrict(text)
        var picked: [ForgetTold]?
        if !asked.isEmpty {
            if let answer = ForgetSpoken.answer(text, asked.map(\.text)) {
                if answer.isEmpty {
                    try forgetMark([], at, turnId)
                    return ForgetSaid(state: .kept)
                }
                picked = answer.map { asked[$0] }
            } else if !strict {
                try forgetMark([], at, nil)
                return nil
            }
        } else if !strict {
            return nil
        }
        if picked == nil {
            let (found, sure) = try lastTold(text, at, turnId, before)
            if found.isEmpty {
                try forgetMark([], at, turnId)
                return ForgetSaid(state: .none)
            }
            if !sure {
                try forgetMark(found, at, turnId)
                return ForgetSaid(state: .ask, name: ForgetSpoken.nameOfAll(found[0].text),
                                  other: found.count > 1 ? ForgetSpoken.nameOfAll(found[1].text) : "", choice: found.count > 1)
            }
            picked = found
        }
        do {
            return try forgetAll(picked ?? [], at, turnId)
        } catch {  // a full or locked disk: nothing went (one transaction), and she says so
            return ForgetSaid(state: .failed)
        }
    }

    /// The iPhone's turn (BrainPhoneTurn.snapshots `closing`): what `forgetSpoken` did, and `failed` when it could not run
    /// at all for a plain "Forget that."; nil: an ordinary message.
    public func closeForget(_ text: String, turnId: String, before: String?) -> ForgetSaid? {
        do { return try forgetSpoken(text, turnId: turnId, before: before) } catch { return ForgetSpoken.isWhole(text) ? ForgetSaid(state: .failed) : nil }
    }

    /// Whether message `turnId` was a Forget that is done (or was found to have nothing to take).
    func forgetDone(_ turnId: String) throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        return (try forgetMeta("forget_done") ?? "").components(separatedBy: "\n").contains(Py.prefix(turnId, 80))
    }

    /// memory.py `_forget_in_talk`: "never mind that" inside a longer message. The notes go when it is plain what it
    /// means, and the messages stay (blind round 64-4).
    func forgetInTalk(_ text: String, at: Double, turnId: String?) throws {
        let (found, sure) = try lastTold(text, at, turnId, nil)
        if !found.isEmpty && sure { _ = try? forgetAll(found, at, nil, turns: false) }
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

    /// What she asks about (ids only, never words), and the message that was dealt with.
    func forgetMark(_ asked: [ForgetTold], _ at: Double, _ turnId: String?) throws {
        try setForgetMeta("forget_ask", asked.isEmpty ? nil : ([String(Int(at))] + asked.map(\.mark)).joined(separator: "\n"))
        if let turnId, !turnId.isEmpty {
            let done = (try forgetMeta("forget_done") ?? "").components(separatedBy: "\n").filter { !$0.isEmpty && $0 != turnId }
            try setForgetMeta("forget_done", (done + [turnId]).suffix(50).joined(separator: "\n"))
        }
    }

    private func forgetAsked(_ at: Double) throws -> [ForgetTold] {
        let kept = (try forgetMeta("forget_ask") ?? "").components(separatedBy: "\n")
        guard kept.count >= 2, let when = Int(kept[0]), case let since = at - Double(when), since >= 0, since <= Self.forgetAskSeconds else { return [] }
        var out: [ForgetTold] = []
        for mark in kept.dropFirst() {
            let cut = mark.firstIndex(of: ":") ?? mark.endIndex
            let kind = String(mark[..<cut]), name = String(mark[cut...].dropFirst())
            let sql = kind == "thread" ? "SELECT said_at, text FROM threads WHERE key = ?"
                : kind == "turn" ? "SELECT at, user_text FROM turns WHERE turn_id = ? ORDER BY id LIMIT 1" : "SELECT at, text FROM facts WHERE key = ?"
            guard let row = try read(sql, [.text(name)]).first else { return [] }  // one of them is gone: nothing to choose
            out.append(ForgetTold(at: row[0].real ?? 0, text: row[1].text ?? "", turnId: kind == "turn" ? name : "", thread: kind == "thread" ? name : ""))
        }
        return out
    }

    /// memory.py `_last_told`: what "that" can mean, and whether she can tell.
    private func lastTold(_ text: String, _ at: Double, _ turnId: String?, _ before: String?) throws -> ([ForgetTold], Bool) {
        let used = Double(try forgetMeta("forgot_at") ?? "") ?? -.infinity
        let own = try turnId.flatMap { try read("SELECT id FROM turns WHERE turn_id = ? LIMIT 1", [.text($0)]).first?[0].int }
        var rows = try read("SELECT turn_id, at, user_text FROM turns WHERE kind = 'talk' AND at <= ? AND id < ? ORDER BY id DESC LIMIT 200",
                            [.real(at), .int(own ?? Int64.max)]).map { (id: $0[0].text ?? "", at: $0[1].real ?? 0, said: $0[2].text ?? "") }
        rows.removeAll { $0.id == turnId }
        if turnId == nil, let newest = rows.first, Py.eq(newest.said, text) { rows.removeFirst() }  // this message, kept already
        var told: ForgetTold?, since: [String] = [], earlier: Double?
        for row in rows {
            if told != nil { earlier = row.at; break }
            if ForgetSpoken.tells(row.said) && !ForgetSpoken.isStrict(row.said) {
                told = ForgetTold(at: row.at, text: row.said, turnId: row.id)
            } else if ForgetSpoken.ack.fullmatch(ForgetSpoken.plain(row.said)) == nil {
                since.append(row.said)
            }
        }
        func note(_ condition: String, _ params: [MemoryValue]) throws -> ForgetTold? {
            try read("SELECT at, text FROM facts WHERE \(condition) ORDER BY at DESC, id DESC LIMIT 1", params).first
                .map { ForgetTold(at: $0[0].real ?? 0, text: $0[1].text ?? "") }
        }
        if told != nil {
            told = try note("kind = 'said' AND at > ? AND at <= ? AND (turn_id IS NULL OR turn_id NOT IN (SELECT turn_id FROM turns))",
                            [.real(rows[0].at + 60), .real(at)]) ?? told
        } else if rows.isEmpty {
            told = try note("kind = 'said' AND at <= ?", [.real(at)]) ?? note("kind IN ('core', 'person') AND at <= ?", [.real(at)])
        }
        var thread: MemoryThread?
        for t in try threads() where t.state == "asked" {
            guard let asked = t.askedAt, asked <= at, asked > used else { continue }
            if thread == nil || asked > (thread?.askedAt ?? 0) { thread = t }
        }
        let about = thread.map { ForgetTold(at: $0.saidAt, text: $0.text, thread: $0.key) }, askedAt = thread?.askedAt ?? 0
        if let about, told == nil || askedAt > told!.at { return ([about], true) }
        guard let told else { return ([], false) }
        let topic = MemoryRules.topic(told.text)
        let aside = since.contains { s in
            let t = MemoryRules.topic(s)
            return !ForgetSpoken.isStrict(s) && !t.isEmpty && t.isDisjoint(with: topic)
        }
        let heard = before.map { b in b != turnId && b != told.turnId && !rows.contains { $0.id == b } } ?? false
        if told.at <= used || aside || heard { return ([told], false) }
        if let about, askedAt > (earlier ?? told.at - Self.forgetAskSeconds), MemoryRules.topic(about.text).isDisjoint(with: topic) {
            return ([told, about], false)
        }
        return ([told], true)
    }

    /// memory.py `_forget_all`: deletes what each of `picked` left, in one transaction, and reads her memory again.
    private func forgetAll(_ picked: [ForgetTold], _ at: Double, _ turnId: String?, turns: Bool = true) throws -> ForgetSaid {
        try atomically { try unrecorded {
            let heldBefore = Set(try read("SELECT key FROM facts UNION SELECT key FROM threads").compactMap { $0[0].text })
            var gone: [String] = [], ids = Set<String>()
            for told in picked {
                let (texts, mine) = told.thread.isEmpty ? try forgetTold(told, at) : try forgetThreadRows(told.thread, at)
                gone += texts
                ids.formUnion(mine)
            }
            ids.formUnion(try forgetCopies(gone, turnId, turns))
            var cut = Set<String>()
            if turns {
                let folded = Set(gone.map(ForgetSpoken.sameWords))
                for row in try read("SELECT turn_id, user_text FROM turns") {
                    if let id = row[0].text, id != turnId, folded.contains(ForgetSpoken.sameWords(row[1].text ?? "")) { ids.insert(id) }
                }
                cut = try forgetReplies(gone, picked.map(\.at).min() ?? at, turnId, &ids)
            }
            let after = Set(try read("SELECT key FROM facts UNION SELECT key FROM threads").compactMap { $0[0].text })
            let keys = heldBefore.subtracting(after).sorted()
            // the rows only the iPhone keeps, the turns by id, and whoever listens (MemoryStoreForget.swift)
            try forgetTurnsSaid(keys: keys, words: gone, turnIds: turns ? ids : [], but: turnId)
            for id in ids.sorted() where turns { try write("DELETE FROM promise_marks WHERE turn_id = ?", [.text(id)]) }
            let (left, still) = try forgetLeft(gone, turnId, turns)
            if still { throw ForgetStillThere() }
            try setForgetMeta("forgot_at", "\(at)")
            try forgetMark([], at, turnId)
            return ForgetSaid(state: .gone, name: picked.count == 1 ? ForgetSpoken.nameOfAll(picked[0].text) : "", left: left,
                              turns: ids.sorted(), cut: cut.sorted(), texts: gone)
        } }
    }

    /// memory.py `_forget_replies`.
    private func forgetReplies(_ gone: [String], _ since: Double, _ turnId: String?, _ ids: inout Set<String>) throws -> Set<String> {
        let topic = gone.reduce(into: Set<String>()) { $0.formUnion(MemoryRules.topic($1)) }
        func numbers(_ t: String) -> Set<String> { Set(Self.twoDigits.finditer(t).compactMap { $0.group(0) }) }
        let mine = gone.reduce(into: Set<String>()) { $0.formUnion(numbers($1)) }
        var cut = Set<String>()
        for row in try read("SELECT turn_id, user_text, reply_text FROM turns WHERE kind = 'talk' AND at >= ?", [.real(since)]) {
            guard let id = row[0].text, id != turnId, !ids.contains(id) else { continue }
            let said = row[1].text ?? "", reply = row[2].text ?? ""
            let number = !mine.isDisjoint(with: numbers(reply)), hers = MemoryRules.topic(reply)
            if !ForgetSpoken.tells(said), number || !MemoryRules.topic(said).union(hers).isDisjoint(with: topic) {
                ids.insert(id)
            } else if number || hers.intersection(topic).count >= 2 {
                cut.insert(id)
                try write("UPDATE turns SET reply_text = '', reply_raw = '' WHERE turn_id = ?", [.text(id)])
            }
        }
        return cut
    }
    private static let twoDigits = PyRegex(#"\d{2,}"#)

    /// memory.py `_forget_left`: how many other things they said hold a sentence of it, and whether any note is still one.
    private func forgetLeft(_ gone: [String], _ turnId: String?, _ turns: Bool) throws -> (Int, Bool) {
        let whole = Set(gone.map(ForgetSpoken.sameWords))
        let parts = Set(gone.flatMap(MemoryRules.sentences).filter { MemoryRules.stems($0).count >= 2 }.map(ForgetSpoken.sameWords))
        var texts = try ["facts", "fact_history", "threads"].flatMap { try read("SELECT text FROM \($0)").compactMap { $0[0].text } }
        if turns { texts += try read("SELECT turn_id, user_text FROM turns").filter { $0[0].text != turnId }.compactMap { $0[1].text } }
        let folded = texts.map(ForgetSpoken.sameWords)
        let holding = Set(folded.filter { t in parts.contains { " \(t) ".contains(" \($0) ") } })
        return (holding.count, folded.contains(where: whole.contains))
    }

    /// memory.py `_forget_told`: every note the message made goes, and what it changed is as before.
    private func forgetTold(_ told: ForgetTold, _ at: Double) throws -> ([String], Set<String>) {
        let tid = told.turnId
        var gone = [told.text], ids: Set<String> = tid.isEmpty ? [] : [tid]
        var slots = Set(MemoryRules.factsFrom(told.text).map(\.key))
        slots.formUnion(MemoryRules.peopleFrom(told.text, known: [:]).map { "person:\(MemoryRules.straight($0.name).lowercased())" })
        var own = Set(MemoryRules.chunksFrom(told.text).map { MemoryRules.keyFor($0, "life") })
        own.formUnion(slots.filter { k in
            let head = k.split(separator: ":", maxSplits: 1).first.map(String.init) ?? k
            return head != "person" && !MemoryRules.coreKeys.contains(head)
        })
        var made = Set<String>()
        if tid.isEmpty {  // no message kept: the notes filed with it
            own.formUnion(try read("SELECT key FROM facts WHERE kind = 'said' AND text = ?", [.text(told.text)]).compactMap { $0[0].text })
            slots.formUnion(try read("SELECT key FROM facts WHERE kind IN ('core', 'person') AND at = ?", [.real(told.at)]).compactMap { $0[0].text })
        } else {
            made.formUnion(try read("SELECT key FROM facts WHERE turn_id = ? AND kind != 'list'", [.text(tid)]).compactMap { $0[0].text })
        }
        let mine = own.union(slots).union(made)
        var keys = try read("SELECT key FROM facts WHERE kind != 'list' ORDER BY id").compactMap { $0[0].text }.filter(mine.contains)
        let topic = MemoryRules.topic(told.text)
        for row in try read("SELECT key, text FROM facts WHERE kind = 'learned' AND turn_id IS NULL AND at >= ? AND at <= ?", [.real(told.at), .real(at)]) {
            let need = min(2, topic.count)
            if need > 0, MemoryRules.topic(row[1].text ?? "").intersection(topic).count >= need { keys.append(row[0].text ?? "") }
        }
        if !tid.isEmpty {  // an event it moved, filed with no message id (an older store)
            for row in try read("SELECT h.key, h.text FROM fact_history h JOIN facts f ON f.key = h.key WHERE f.turn_id IS NULL "
                                + "AND f.kind = 'said' AND h.replaced_at = f.at AND f.at >= ? AND f.at <= ? ORDER BY h.id", [.real(told.at), .real(at)]) {
                let about = MemoryRules.topic(row[1].text ?? "").subtracting(MemoryRules.changeWords).subtracting(MemoryRules.cancelWords)
                let key = row[0].text ?? "", need = min(2, about.count)
                if !keys.contains(key), need > 0, about.intersection(topic).count >= need { keys.append(key) }
            }
        }
        // what it closed: called off, or no longer so
        let closed = try read("SELECT key, text FROM fact_history WHERE replaced_at >= ? AND replaced_at <= ? AND "
                              + "COALESCE(why, 'changed') IN ('changed', 'retired') ORDER BY id", [.real(told.at), .real(at)]).compactMap { row -> String? in
            guard let key = row[0].text, try read("SELECT 1 FROM facts WHERE key = ?", [.text(key)]).isEmpty,
                  !MemoryRules.topic(row[1].text ?? "").isDisjoint(with: topic) else { return nil }
            return key
        }
        let threads = Set(try read("SELECT key FROM threads").compactMap { $0[0].text })
        var seen = Set<String>()
        for key in keys + closed where threads.contains(key) && seen.insert(key).inserted {
            let (texts, more) = try forgetThreadRows(key, at)
            gone += texts
            ids.formUnion(more)
        }
        seen = []
        let many = keys.count > 1
        for key in keys where seen.insert(key).inserted {
            guard let row = try read("SELECT kind, text, turn_id, COALESCE(valid_from, at) FROM facts WHERE key = ?", [.text(key)]).first else { continue }
            let from = row[3].real ?? 0, theirs = row[2].text
            if !own.contains(key), let theirs, !tid.isEmpty, theirs != tid, from >= told.at { continue }
            if from < told.at, !own.contains(key), many { continue }  // known before, only named again here ("my sister Nora")
            try forgetRestore(key, since: try firstSaid(key, row[1].text ?? "", told))
            gone.append(row[1].text ?? "")
        }
        for key in closed where !threads.contains(key) { try forgetRestore(key, since: told.at) }
        return (gone, ids)
    }

    /// memory.py `_first_said`.
    private func firstSaid(_ key: String, _ text: String, _ told: ForgetTold) throws -> Double {
        let said = Set(ForgetSpoken.telling(told.text).map(ForgetSpoken.sameWords))
        let times = try read("SELECT at, text FROM facts WHERE kind = 'said' UNION ALL SELECT at, user_text FROM turns").compactMap { row -> Double? in
            guard let at = row[0].real, at < told.at, !said.isDisjoint(with: ForgetSpoken.telling(row[1].text ?? "").map(ForgetSpoken.sameWords)) else { return nil }
            return at
        }
        guard let first = times.min(),
              try read("SELECT 1 FROM fact_history WHERE key = ? AND replaced_at > ? AND replaced_at <= ? AND text != ?",
                       [.text(key), .real(first), .real(told.at), .text(text)]).isEmpty else { return told.at }
        return first
    }

    /// memory.py `_forget_copies`: the same sentence said in another message goes too, or she would still know it.
    private func forgetCopies(_ gone: [String], _ turnId: String?, _ turns: Bool) throws -> Set<String> {
        let said = Set(gone.flatMap(ForgetSpoken.telling).map(ForgetSpoken.sameWords))
        for row in try read("SELECT key, text, at FROM facts WHERE kind = 'said'") {
            let sentences = MemoryRules.sentences(row[1].text ?? "")
            let kept = sentences.filter { !said.contains(ForgetSpoken.sameWords($0)) }
            if kept.count < sentences.count { try keepRest(row[0].text ?? "", kept, row[2].real ?? 0) }
        }
        func holds(_ text: String) -> Bool { MemoryRules.sentences(text).contains { said.contains(ForgetSpoken.sameWords($0)) } }
        for row in try read("SELECT id, text FROM fact_history WHERE kind = 'said'") where holds(row[1].text ?? "") { try dropHistory("id = ?", [row[0]]) }
        guard turns else { return [] }
        return Set(try read("SELECT turn_id, user_text FROM turns").filter { $0[0].text != turnId && holds($0[1].text ?? "") }.compactMap { $0[0].text })
    }

    /// memory.py `_keep_rest`: a note some sentences went from; the rest stays, its day and thread worked out again.
    func keepRest(_ key: String, _ kept: [String], _ saidAt: Double) throws {
        if kept.isEmpty { return try forgetKey(key) }
        try dropHistory("key = ?", [.text(key)])
        try write("DELETE FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads')", [.text(key)])
        let rest = MemoryRules.oneLine(kept.joined(separator: " ")), on = day(saidAt)
        let eventDay = MemoryRules.eventDay(rest, said: on), found = MemoryRules.threadOf(rest, saidOn: on)
        try write("UPDATE facts SET text = ?, event_on = ?, vec = NULL WHERE key = ?", [.text(rest), eventDay.map { .text($0.iso) } ?? .null, .text(key)])
        if let found {
            try write("UPDATE threads SET text = ?, event_on = ? WHERE key = ?", [.text(rest), found.day.map { .text($0.iso) } ?? .null, .text(key)])
        } else {
            try write("DELETE FROM threads WHERE key = ?", [.text(key)])
        }
    }

    /// memory.py `_restore`: the fact goes, and what it replaced or closed since `since` comes back.
    private func forgetRestore(_ key: String, since: Double) throws {
        let now = try read("SELECT text FROM facts WHERE key = ?", [.text(key)]).first?[0]
        try write("DELETE FROM facts WHERE key = ?", [.text(key)])
        try write("DELETE FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads')", [.text(key)])
        if let now { try dropHistory("key = ? AND text = ?", [.text(key), now]) }
        let old = try read("SELECT id, kind, text, at, replaced_at, valid_from, turn_id FROM fact_history WHERE key = ? AND replaced_at >= ? ORDER BY id LIMIT 1",
                           [.text(key), .real(since)]).first
        try dropHistory("key = ? AND replaced_at >= ?", [.text(key), .real(since)])
        guard let old else { return }
        let kind = old[1].text ?? "", text = old[2].text ?? ""
        let on = ["said", "learned"].contains(kind) ? MemoryRules.eventDay(text, said: day(old[3].real ?? 0)) : nil
        let person: MemoryValue = kind == "person" ? (Self.personHead.match(text)?.group(1)).map { .text($0) } ?? .null : .null
        try write("INSERT INTO facts (key, kind, text, at, event_on, person, vec, valid_from, turn_id) VALUES (?, ?, ?, ?, ?, ?, NULL, ?, ?)",
                  [.text(key), old[1], old[2], old[3], on.map { .text($0.iso) } ?? .null, person, old[5], old[6]])
        if key == "work" { try sameBoss(old[4]) }
    }
    private static let personHead = PyRegex(#"(.+?) is "#)
}
