// Her brain on this iPhone (docs/PHONE_FIRST.md; phone-turn round 3). Written on Linux; compiled by the macOS CI.
// Once phone-ship's MindDownload has her GGUF downloaded and its SHA-256 checked, this makes her mind once:
// - PhoneMind (phone-mind: llama.cpp, MindGovernor) and phone-pocket's PhonePocket.attachMind(governor);
// - her memory: phone-memory's MemoryStore in Application Support/Memory, through MemoryStoreBrainMemory (D-352);
// - her turn: AmikaCore BrainOnIPhone.turn (her prompt, gates and memory, BrainSession), her model BrainMindModel on the
//   governor, and the bundled crisis screen PhoneCrisisScreen.shared as its BrainCrisisScreen.
// PhoneModel.answerOnIPhone asks `turn` (nil: not ready; Lite answers as before). Delete All: `wipe()`.
// Not measured: any of it on his iPhone (load time, first sound, memory).
import Foundation
import AmikaCore

/// Her memory on disk: Application Support/Memory/memory.sqlite3 (DeleteAll.Store.memory). His words are in it: kept
/// readable after first unlock (a Watch Talk with the phone locked recalls and files) and never backed up.
enum PhoneMemoryFiles {
    static func folder() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Memory", isDirectory: true)
    }

    /// The store's file, its folder made with the protection and the backup exclusion first.
    static func storeURL() -> URL {
        var folder = folder()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        return folder.appendingPathComponent("memory.sqlite3")
    }

    /// Delete All: her memory of him goes, the folder with it (SQLite's side files too).
    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder())
    }
}

#if canImport(MindLlama)
import MindLlama
import Observation
import os

@MainActor
@Observable
final class PhoneHerMind {
    static let shared = PhoneHerMind()

    /// Her turn, once her mind is made; nil until her GGUF is ready (Lite answers on the iPhone meanwhile).
    private(set) var turn: BrainPhoneTurn?
    @ObservationIgnored private var mind: PhoneMind?
    @ObservationIgnored private var store: MemoryStore?
    private static let log = Logger(subsystem: "amika.phone", category: "her-mind")

    private init() {}

    var ready: Bool { turn != nil }

    /// Makes her mind if her model file is there and checked and it is not made yet. Cheap when it is: called before
    /// each turn and when the download ends.
    func prepareIfReady() {
        guard turn == nil, let file = MindDownload.shared.file, let sha = MindDownload.shared.mind?.files.first?.sha256 else { return }
        guard let persona = try? BrainPersona.bundled(.main) else { return Self.log.error("her mind: no persona in the app") }
        let store: MemoryStore
        do {
            store = try MemoryStore(path: PhoneMemoryFiles.storeURL())
        } catch {
            return Self.log.error("her mind: memory store not opened")  // never his words or a path
        }
        let mind = mind ?? PhoneMind(model: PhoneMind.Model(path: file.path, sha256: sha))
        self.mind = mind
        PhonePocket.shared.attachMind(mind.governor)
        let model = BrainMindModel(mind.governor, prefixCount: persona.prefixMessages) { messages, prefix in
            MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix,
                        sampling: .her(seed: UInt32.random(in: 0...UInt32.max)))
        }
        self.store = store
        turn = BrainOnIPhone.turn(persona: persona, store: store, model: model, screen: PhoneCrisisScreen.shared) {
            BrainClock.at(Date(), timeZone: .current)
        }
        Self.log.info("her mind: ready")
    }

    /// Delete All: her memory of him goes (the store closed, then its files), and her turn with its history. Her mind
    /// (the model) stays loaded: it holds nothing of his; her prefix state goes with PhoneMindFiles.deleteAll.
    func wipe() {
        turn = nil
        store?.close()
        store = nil
        PhoneMemoryFiles.deleteAll()
    }
}
#else
/// Without llama.cpp linked there is no mind of hers here: Lite answers on the iPhone, as before.
@MainActor
final class PhoneHerMind {
    static let shared = PhoneHerMind()
    var turn: BrainPhoneTurn? { nil }
    var ready: Bool { false }
    func prepareIfReady() {}
    func wipe() { PhoneMemoryFiles.deleteAll() }
}
#endif
