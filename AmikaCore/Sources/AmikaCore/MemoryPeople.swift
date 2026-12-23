import Foundation

// memory-max step 6 (docs/MEMORY_MAX.md): a person's page on "What she remembers", and the read the routines worker has
// of what they have told her. Both are worked out from the rows as they stand and never stored, so a Forget, a Fix or a
// late flag can leave no summary of it behind.

extension MemoryScreen {
    /// What else she remembers that mentions the person of a "Wren is his sister." row, newest first: by name, or by what
    /// they are ("my sister's got a red estate") when only one person she knows is that and the words name nobody else as
    /// it. Empty for a row that is no person's.
    public static func about(_ person: MemoryEntry, in entries: [MemoryEntry]) -> [MemoryEntry] {
        typealias R = MemoryRules
        guard let me = who(person) else { return [] }
        let alone = !me.role.isEmpty
            && !entries.contains { $0.key != person.key && who($0)?.role == me.role }
        return entries.filter { e in
            guard e.key != person.key else { return false }
            let text = R.unwrapped(e.text)
            if named(me.name, in: text) { return true }
            guard alone, R.someoneByRole.finditer(text).contains(where: { role(of: $0.group(0) ?? "") == me.role }) else { return false }
            return !R.namesOfRoles(text).contains { $0.role == me.role }
        }.sorted { $0.at != $1.at ? $0.at > $1.at : $0.key < $1.key }
    }

    /// Their name as she keeps it, and the stem of what they are to them ("" when she was not told).
    private static func who(_ e: MemoryEntry) -> (name: String, role: String)? {
        guard e.kind == "person", let name = e.person, !name.isEmpty else { return nil }
        return (name, role(of: MemoryStore.relation(of: name, in: e.text)))
    }

    private static func role(of words: String) -> String {
        Py.split(words.pyLower).last.map { MemoryRules.stem(MemoryRules.ownless($0)) } ?? ""
    }

    /// Whether the name is in the words as a name: a capital, so "wren" the bird on the fence is not Wren.
    private static func named(_ name: String, in text: String) -> Bool {
        let first = MemoryRules.ownless(Py.split(MemoryRules.straight(name)).first ?? "").pyLower
        return Py.split(MemoryRules.straight(text)).contains { whole in  // by spaces: "Zoë" is one word
            let word = MemoryRules.ownless(whole.trimmingCharacters(in: .punctuationCharacters))
            return word.pyLower == first && word.unicodeScalars.first?.properties.isUppercase == true
        }
    }
}

extension MemoryScreenText {
    /// Over a person's other lines: they mention them, which is all that is claimed.
    public static func aboutTitle(_ name: String) -> String { "What mentions \(name)" }
}

/// One thing they told her in their own words, as the routines worker reads it.
public struct MemoryStatement: Sendable, Equatable {
    public let key: String
    /// Their words, without her quote around them.
    public let text: String
    public let at: Double
    /// The day it is about, when it is about one.
    public let eventOn: String?
    /// The turn it was last said in, when that turn is still kept: what a late flag or a Forget takes back.
    public let turnId: String?
}

extension MemoryStore {
    /// What they told her themselves (never what she worked out) after `after`, oldest first. Nothing said in a flagged
    /// turn or a care episode is kept, so none is here; a flag that comes later takes its statements away.
    public func statements(after: Double = 0) throws -> [MemoryStatement] {
        lock.lock(); defer { lock.unlock() }
        let flagged = try flaggedTurns()
        return try read("SELECT key, text, at, event_on, turn_id FROM facts WHERE kind = 'said' AND at > ? ORDER BY at, id", [.real(after)])
            .compactMap { row in
                if let turn = row[4].text, flagged.contains(turn) { return nil }
                return MemoryStatement(key: row[0].text ?? "", text: MemoryRules.unwrapped(row[1].text ?? ""), at: row[2].real ?? 0,
                                       eventOn: row[3].text, turnId: row[4].text)
            }
    }
}
