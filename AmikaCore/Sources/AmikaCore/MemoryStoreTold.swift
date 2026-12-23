import Foundation

extension MemoryStore {
    /// memory.py `_keep_the_told`: once per store (memory-max, "knowledge, not sentences"): a line she wrote of them loses
    /// its guessed "he" ("He lives in Leeds." is "They live in Leeds."), a note loses what told nothing (a question, an order,
    /// a remark to her) and goes when nothing is left, and a line her mind drew goes when the words it came from told
    /// nothing, or no liking of theirs. A line they kept themselves on the screen ("Keep") stays.
    func keepTheTold() throws {
        guard try read("SELECT 1 FROM meta WHERE name = 'told'").isEmpty else { return }
        try atomically {
            for table in ["facts", "fact_history"] {
                for row in try read("SELECT id, key, kind, text, turn_id FROM \(table) WHERE kind != 'list' ORDER BY id") {
                    let key = row[1].text ?? "", text = row[3].text ?? ""
                    var new: String? = text
                    if key.hasPrefix("life:") {  // their own words, which may open on a "he" of someone's
                        let parts = MemoryRules.sentences(text), told = parts.filter { !MemoryTold.untold($0) }
                        if table == "facts", told.count != parts.count { new = told.isEmpty ? nil : told.joined(separator: " ") }
                    } else {
                        new = MemoryTold.theyLine(text)
                    }
                    if new != nil, table == "facts", row[2].text == "learned", row[4].text != nil,
                       let said = try read("SELECT user_text FROM turns WHERE turn_id = ?", [row[4]]).first?[0].text,
                       try read("SELECT sure FROM facts WHERE id = ?", [row[0]]).first?[0].text == "suspected",
                       MemoryTold.toldIn(said).isEmpty || MemoryRules.unliked(text, said: said) { new = nil }
                    if let new {
                        guard !Py.eq(new, text) else { continue }
                        try write("UPDATE \(table) SET text = ? WHERE id = ?", [.text(new), row[0]])
                        if table == "facts" { try write("UPDATE facts SET vec = NULL WHERE id = ?", [row[0]]) }
                    } else {
                        try write("DELETE FROM facts WHERE id = ?", [row[0]])
                        try write("DELETE FROM threads WHERE key = ?", [row[1]])
                    }
                }
            }
            try write("INSERT OR REPLACE INTO meta (name, value) VALUES ('told', '1')")
        }
    }
}
