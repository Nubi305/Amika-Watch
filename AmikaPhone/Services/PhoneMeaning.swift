// Meaning vectors on the iPhone (phone-meaning; docs/MEANING.md): the app's one place that builds the meaning encoder.
// It is made from the crisis screen's already-read model (its loadedModel, never a load of its own) and the bundled
// meaning factors (PhoneModels/voice/meaning/<file>, 2.7 MB), and it always takes the screen's own gate
// (PhoneCrisisScreen.shared.gate), so a screening never waits on meaning work and meaning gives way to every one. It is
// rebuilt when the screen's model is replaced (MeaningFollowsScreen). No screen model, or no factors file: nil, and
// memory-see's sheet keeps ranking by words. Nothing here is logged.
// Recall (the wiring): `proposer` gives her turn's recall meaning's rows (MeaningRecall, waited for at most
// BrainSession.meaningWait); `afterTurn` reads new facts' vectors at utility priority after her reply, off her turn, and
// saves them to the store; `atLaunch` seeds the vectors kept there; `forgetAll` (Delete All, a memory import) drops
// every vector and ends any fill.
// Written on Linux; compiled and judged by the macOS CI. On the iPhone itself: time, memory and battery not measured.
import AmikaCore
import Foundation
import Synchronization

enum PhoneMeaning {
    /// The bundled factors, when the build put them in the app at the manifest's pinned size; else nil.
    static var factorsURL: URL? {
        guard let file = PhoneModels.manifest?.meaningFactors, let root = PhoneModels.bundledVoice else { return nil }
        let url = root.appendingPathComponent(file.local)
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue
        return size == file.size ? url : nil
    }

    /// Builds the encoder for a model and gate the crisis screen hands over; it never makes a gate of its own.
    static let follows = MeaningFollowsScreen { model, gate in
        guard let screenFile = PhoneCrisisScreen.modelURL, let factors = factorsURL else {
            throw MeaningEncoder.LoadError.missing
        }
        return try MeaningEncoder(model: model, screenFile: screenFile, factors: factors, gate: gate)
    }

    /// The ranker by meaning, for the screen as it is now (nil until its model is read, or without the factors).
    static var near: MeaningNear? { follows.near(for: PhoneCrisisScreen.shared) }

    /// The one fill running, and the ranker last seeded from the store (a rebuilt one starts empty: seeded again).
    private struct State: @unchecked Sendable { var fill: Task<Void, Never>?; var seeded: ObjectIdentifier? }
    private static let state = Mutex(State())

    /// The ranker, seeded from the store's kept vectors the first time it is seen (after a launch or a rebuild).
    static func seeded(store: MemoryStore) -> MeaningNear? {
        guard let near else { return nil }
        let id = ObjectIdentifier(near)
        let fresh = state.withLock { s -> Bool in
            guard s.seeded != id else { return false }
            s.seeded = id
            return true
        }
        if fresh, let kept = try? store.factVectors() { near.seed(kept) }
        return near
    }

    /// Her turn's recall asks this for meaning's rows; [] without a ranker, so recall goes by words alone.
    static func proposer(store: MemoryStore) -> @Sendable (String, Duration) async -> [MemoryProposal] {
        { text, within in
            guard let near = seeded(store: store) else { return [] }
            return await MeaningRecall.proposals(for: text, near: near, store: store, within: within)
        }
    }

    /// At launch: the kept vectors back into the ranker, then the facts not read yet, in the background.
    static func atLaunch(store: MemoryStore) {
        afterTurn(store: store)
    }

    /// After her reply: the facts without a vector are read at utility priority (giving way to every screening and
    /// turn, stopping in Low Power Mode) and saved to the store. One fill at a time; a new one replaces the last.
    static func afterTurn(store: MemoryStore) {
        guard let near = seeded(store: store) else { return }
        let task = Task.detached(priority: .utility) {
            guard let texts = try? store.facts().map(\.text) else { return }
            _ = try? await near.fill(texts, save: { pairs in try? store.saveVectors(pairs) })
        }
        state.withLock { s in
            s.fill?.cancel()
            s.fill = task
        }
    }

    /// Delete All and a memory import: every vector in memory goes and the fill ends (the store's own rows, vectors
    /// with them, go with its files or are replaced by the import).
    static func forgetAll() {
        let fill = state.withLock { s -> Task<Void, Never>? in
            defer { s = State() }
            return s.fill
        }
        fill?.cancel()
        near?.forgetAll()
    }
}
