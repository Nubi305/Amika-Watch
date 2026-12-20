import AmikaCore
import Foundation

/// SOUL.md and AGENT.md on the iPhone (docs/briefs/soul.md): in the app's private files folder (PhonePrivateFiles:
/// out of backups, never in git), the same rules as amika-brain (AmikaCore Soul, AgentPolicy). Her character is read
/// from SOUL.md (written from the bundled persona.md on first start); what she may do from AGENT.md.
@MainActor
enum PhoneSoul {
    static func home() -> URL { PhonePrivateFiles.folder() }

    /// The persona.md the app carries: her original soul, the Reset target.
    static func shipped() -> String? {
        guard let folder = Bundle.main.url(forResource: "persona", withExtension: nil) else { return nil }
        return try? String(contentsOf: folder.appendingPathComponent("persona.md"), encoding: .utf8)
    }

    static func store() -> SoulStore? { shipped().map { SoulStore(home: home(), shipped: $0) } }

    /// The person's edits by talking, for the turn that is theirs (PhoneTurn) and the Save card.
    static let talk: SoulTalk? = store().map { SoulTalk(store: $0) }

    /// Her persona for a turn: the bundled files with her character from SOUL.md.
    static func persona() -> BrainPersona? {
        guard let folder = Bundle.main.url(forResource: "persona", withExtension: nil) else { return nil }
        return try? BrainPersona(folder: folder, character: store()?.character())
    }

    static func policy() -> AgentPolicy { AgentPolicy.load(home: home()) }

    static func setTool(_ id: String, _ value: String) {
        var policy = policy()
        if policy.set(id, value) { policy.write(home: home()) }
        // review-53: places.remind off stops every watch at once, not at the next event.
        if id == "places.remind", policy.gate(id) == .refuse { Task { @MainActor in await PhonePlaceReminders.shared.turnedOff() } }
    }

    /// Delete All (the lead's ruling, both ports): their soul edits and its history go, and AGENT.md is back to what
    /// ships; her original soul and today's tools are back at the next read.
    static func deleteAll() {
        talk?.forget()
        store()?.wipe()
        AgentPolicy().write(home: home())
    }
}
