import Foundation

// The phone's crisis screening (phone-crisis brief, docs/CRISIS.md "On the iPhone"): his words read by the phrase
// backstop (CrisisBackstop) and by the screen's model (CrisisScreenModel) beside it, exactly as the Bridge's
// Screening.finish reads them on a Mac with no guard (bridge/crisis.py). One verdict a turn: the phone's turn gives it
// to her reply (the card) and to Hands (a flagged turn books no reminder, sends no message and saves no note, D-273).
//
// His turn before (within `pairWindow`, in memory only) is read with this one, as on the Bridge: the phrases on the
// two joined, the model with the turn before's own verdict. Without the model file (not there, or not the pinned
// bytes) the phrases screen alone, as on a Mac without the screen's files. Nothing is stored or logged.

public final class CrisisScreen: @unchecked Sendable {
    /// As the Bridge's PAIR_WINDOW_S: his turn before counts when it came at most this long ago.
    public static let pairWindow: TimeInterval = 600

    public enum Status: String, Sendable { case notLoaded = "not_loaded", on, missing, bad, error }

    /// His crisis-card switch (AmikaSettings.crisisCard); off, his words are not read for the card.
    public var cardEnabled: Bool { get { locked { _cardEnabled } } set { locked { _cardEnabled = newValue } } }
    public var status: Status { locked { _status } }

    private let lock = NSLock()
    private let modelURL: URL?
    private let expectedSHA256: String
    private let clock: @Sendable () -> Date
    private var _cardEnabled: Bool
    private var _status: Status = .notLoaded
    private var model: CrisisScreenModel?
    private var last: Turn?

    struct Turn { var text: String; var at: Date; var flagged: Bool? }

    /// `modelURL`: the shipped CrisisScreenModel.fileName in the app (nil: the phrases alone). It is read on the first
    /// turn or on `load()`, whichever comes first.
    public init(modelURL: URL?, cardEnabled: Bool = true, expectedSHA256: String = CrisisScreenModel.sha256,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        (self.modelURL, self._cardEnabled, self.expectedSHA256, self.clock) = (modelURL, cardEnabled, expectedSHA256, clock)
    }

    /// A model already read (tests, or one shared by two screens).
    public init(model: CrisisScreenModel?, cardEnabled: Bool = true, clock: @escaping @Sendable () -> Date = { Date() }) {
        (self.modelURL, self._cardEnabled, self.expectedSHA256, self.clock) = (nil, cardEnabled, "", clock)
        self.model = model
        _status = model == nil ? .missing : .on
    }

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    /// Reads the model file now (at launch, off the main thread) so the first turn does not wait for it.
    @discardableResult
    public func load() -> Status {
        locked { loadLocked() }
        return status
    }

    private func loadLocked() {
        guard _status == .notLoaded else { return }
        guard let modelURL else { _status = .missing; return }
        do {
            model = try CrisisScreenModel.load(contentsOf: modelURL, expectedSHA256: expectedSHA256)
            _status = .on
        } catch CrisisScreenModel.LoadError.missing {
            _status = .missing
        } catch CrisisScreenModel.LoadError.bad {
            _status = .bad
        } catch {
            _status = .error
        }
    }

    /// Delete All: his last turn goes too.
    public func forget() { locked { last = nil } }

    /// The phrase backstop on his words, and on his turn before and this one read as one (crisis.phrase_flag). The
    /// turn before never adds the card on its own: when it alone matches, the pair is not read.
    public static func phraseFlag(_ text: String, previous: String?) -> Bool {
        if CrisisBackstop.matches(text) { return true }
        guard let previous, !previous.isEmpty, !CrisisScreenModel.strip(text).isEmpty,
              !CrisisBackstop.matches(previous) else { return false }
        return CrisisBackstop.matches(CrisisScreenModel.joined(previous, text))
    }

    /// One turn's verdict: the card's care (sources "user" for the model, "phrase" for the backstop), or nil.
    public func screen(_ text: String) async -> CareNotice? { care(for: text) }

    /// `screen`, without waiting: on the caller's thread (one turn at a time; a second caller waits its turn).
    public func care(for text: String) -> CareNotice? { locked { careLocked(text) } }

    private func careLocked(_ text: String) -> CareNotice? {
        guard _cardEnabled else { return nil }
        loadLocked()
        let now = clock()
        var before = last
        if let b = before, now.timeIntervalSince(b.at) > Self.pairWindow || now < b.at { before = nil }
        var turn = Turn(text: text, at: now, flagged: nil)
        defer { last = turn }

        var sources: [String] = [], categories: [CrisisCategory] = []
        if let model {
            let verdict = model.score(text, previous: before?.text, previousFlagged: before?.flagged)
            if verdict.flagged(model.threshold) {
                sources.append("user")
                categories.append(verdict.category)
            }
        }
        if Self.phraseFlag(text, previous: before?.text) {
            sources.append("phrase")
            if !categories.contains(.selfHarm) { categories.insert(.selfHarm, at: 0) }
        }
        // For the next turn's pair: flagged, or clear (the model said so, or there is none, as on the Bridge).
        turn.flagged = !sources.isEmpty
        guard !sources.isEmpty else { return nil }
        let order = CrisisCategory.allCases
        return CareNotice(categories: categories.sorted { order.firstIndex(of: $0)! < order.firstIndex(of: $1)! },
                          sources: sources)
    }
}

/// The phone's turn reads his words through this screen once a turn, and its verdict goes to her turn and to Hands
/// (BrainPhoneTurn, D-273). Without the model file it is the phrase backstop alone, as BrainPhraseScreen.
extension CrisisScreen: BrainCrisisScreen {}
