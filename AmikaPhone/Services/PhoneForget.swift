// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// memory-see: the one place every Forget reaches on the iPhone, the screen's and "Forget that" in talk alike
// (MemoryStore.onForgot). What it reaches, and what it does not, is listed in docs/KNOWN_ISSUES.md.
import Foundation
import AmikaCore

@MainActor
enum PhoneForget {
    /// The app's model (Chat on screen). Set once at launch (AmikaPhoneApp).
    static weak var model: PhoneModel?
    /// Chat's lines a Forget took, for the screen's 10 s Undo: in RAM only (if Amika closes, they stay gone).
    private static var held: [String: [ChatLine]] = [:]

    /// The shared store (PhoneHerMind.memory) tells this of each Forget once it has committed.
    static func listen(_ store: MemoryStore) {
        store.onForgot { gone in Task { @MainActor in PhoneForget.forgot(gone) } }
    }

    static func forgot(_ gone: MemoryForgotten) {
        // Her session's history: the next prompt cannot bring it back in the same talk.
        PhoneHerMind.shared.turn?.forget(gone)
        PhoneTomorrow.clear()  // her-morning: the pack may hold it; the next read builds it without
        // The learn queue (file and a call in flight).
        Task { await PhoneMemoryAccess.forgot(gone) }
        // Chat on screen (its file follows through PhoneWiring.chatChanged), and the file itself, which may hold
        // lines not on screen.
        // What waits for the Mac or the Bridge: the outbox, the cached core facts, the Lite turns.
        PhoneBrain.shared.forget(gone)
        if let model {
            model.forgetLite(gone)
            let dropped = model.forgetChat(gone)
            if !dropped.isEmpty { held[gone.key, default: []] += dropped }
        }
        PhonePrivateFiles.chatWriter.flush()  // Chat's own write of these lines lands first (it runs off main)
        let saved = PhonePrivateFiles.read(PrivateFiles.chat, migrating: ChatCache.key)
        if saved != nil { PhonePrivateFiles.write(PrivateFiles.chat, ChatCache.forgetting(saved, gone, now: Date())) }
        // speaks-first: a follow-up line booked for a thread that went (its notification, its words in UserDefaults).
        for key in Set(gone.keys + [gone.key]) { SpeaksFirstPhone.book.forget(threadKey: key) }
        // "Forget that." said aloud: what else the message left. A reminder, timer or alarm it booked, a birthday, a
        // habit, a note of hers to raise.
        for turn in gone.spokenTurns {
            PhoneBirthdays.dropTurn(turn)
            PhoneHabits.shared.dropTurn(turn)
            PhoneHerNotes.dropTurn(turn)
        }
        if !gone.spokenTurns.isEmpty { Task { await PhoneHands.shared.forgot(turns: gone.spokenTurns) } }
    }

    /// Undo on the memory screen, within its 10 s: Chat's lines come back in their places.
    static func undo(_ gone: MemoryForgotten) {
        guard let lines = held.removeValue(forKey: gone.key) else { return }
        model?.restoreChat(lines)
    }

    /// The Undo window closed (or the screen went away): what was held goes for good.
    static func expire() { held = [:] }
}

extension PhoneModel {
    /// The Chat lines this Forget took (MemoryForgotten.reaches), removed from the screen.
    func forgetChat(_ gone: MemoryForgotten) -> [ChatLine] {
        let dropped = chat.filter { gone.reaches(turnId: $0.turnId, text: $0.text, at: $0.at.timeIntervalSince1970) }
        if !dropped.isEmpty { setChat(chat.filter { line in !dropped.contains { $0.id == line.id } }) }
        return dropped
    }

    /// Undo: the lines back, in time order.
    func restoreChat(_ lines: [ChatLine]) {
        guard !lines.isEmpty else { return }
        setChat((chat + lines).enumerated().sorted { a, b in
            a.element.at == b.element.at ? a.offset < b.offset : a.element.at < b.element.at
        }.map(\.element))
    }
}
