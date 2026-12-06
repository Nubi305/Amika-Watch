import Foundation

// The phone's crisis screening (phone-crisis brief, docs/CRISIS.md "On the iPhone"): the user's words read by the
// phrase backstop (CrisisBackstop) and by the screen's model (CrisisScreenModel) beside it, exactly as the Bridge's
// Screening.finish reads them on a Mac with no guard (bridge/crisis.py). One verdict a turn: the phone's turn gives it
// to her reply (the card) and to Hands (a flagged turn books no reminder, sends no message and saves no note, D-273).
//
// The user's turn before (within `pairWindow`, in memory only) is read with this one, as on the Bridge: the phrases on the
// two joined, the model with the turn before's own verdict. Without the model file (not there, or not the pinned
// bytes) the phrases screen alone, as on a Mac without the screen's files. Nothing is stored or logged.

public final class CrisisScreen: @unchecked Sendable {
    /// As the Bridge's PAIR_WINDOW_S: the user's turn before counts when it came at most this long ago.
    public static let pairWindow: TimeInterval = 600

    public enum Status: String, Sendable { case notLoaded = "not_loaded", on, missing, bad, error }

    /// Set once at init: off, the user's words are not read. The app's shared screen is always on: the phone's
    /// verdict feeds Hands' holds whatever the user's crisis-card switch says, and the switch is applied to the card
    /// alone (CrisisScreenChoice.care). Nothing changes it later, so no caller can switch the holds off for later
    /// turns.
    public let cardEnabled: Bool
    public var status: Status { locked { _status } }
    /// Whether the model file was read (tests: a file that is not the pinned one never is).
    var modelLoaded: Bool { locked { model != nil } }
    /// Whether the file was read on the main thread (nil: not read). Tests: the launch's load never is.
    var loadRanOnMainThread: Bool? { locked { _loadRanOnMainThread } }

    private let lock = NSLock()
    private let modelURL: URL?
    private let expectedSHA256: String
    private let clock: @Sendable () -> Date
    private var _status: Status = .notLoaded
    private var model: CrisisScreenModel?
    private var last: Turn?
    /// The turn before `last`: what a second reading of `last`'s turn is paired with (fable-review-core round 3, C-4).
    private var beforeLast: Turn?

    /// Set by TurnVerdicts while it screens other words for a turn already screened (the Lite path's second
    /// transcription): the words are read with the turn before that turn, and they take its first reading's place as
    /// the turn before for the next turn, never becoming its own turn before.
    @TaskLocal public static var rereading = false
    /// When the call for this reading began (DispatchTime uptime, ns), set by TurnVerdicts: a call begun before
    /// Delete All reads its words alone and leaves the pair state as forget() left it (fable-review-core 12-2).
    @TaskLocal public static var begun: UInt64?
    private var _loadRanOnMainThread: Bool?

    struct Turn { var text: String; var at: Date; var flagged: Bool? }

    /// `modelURL`: the shipped CrisisScreenModel.fileName in the app (nil: the phrases alone). It is read on the first
    /// turn or on `load()`, whichever comes first.
    public init(modelURL: URL?, cardEnabled: Bool = true, expectedSHA256: String = CrisisScreenModel.sha256,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        (self.modelURL, self.cardEnabled, self.expectedSHA256, self.clock) = (modelURL, cardEnabled, expectedSHA256, clock)
        if modelURL == nil { _status = .missing }  // no file in the app: phrases only, known at once
    }

    /// A model already read (tests, or one shared by two screens).
    public init(model: CrisisScreenModel?, cardEnabled: Bool = true, clock: @escaping @Sendable () -> Date = { Date() }) {
        (self.modelURL, self.cardEnabled, self.expectedSHA256, self.clock) = (nil, cardEnabled, "", clock)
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
        _loadRanOnMainThread = Thread.isMainThread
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

    /// Delete All: the user's last turn goes too.
    public func forget() { locked { last = nil; beforeLast = nil; forgotAt = DispatchTime.now().uptimeNanoseconds } }
    /// When forget() last ran (DispatchTime uptime, ns).
    private var forgotAt: UInt64 = 0

    /// The phrase backstop on the user's words, and on the user's turn before and this one read as one
    /// (crisis.phrase_flag). The turn before never adds the card on its own: when it alone matches, the pair is not
    /// read.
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
        guard cardEnabled else { return nil }
        loadLocked()
        let now = clock()
        let stale = Self.begun.map { $0 < forgotAt } ?? false  // begun before Delete All: alone, and kept nowhere
        let rereading = Self.rereading && last != nil && !stale
        var before = stale ? nil : rereading ? beforeLast : last
        if let b = before, now.timeIntervalSince(b.at) > Self.pairWindow || now < b.at { before = nil }
        var turn = Turn(text: text, at: now, flagged: nil)
        let reread = rereading ? last : nil
        defer {
            if !stale {
                if let reread {
                    turn.at = reread.at  // the same turn: its time stays
                    turn.flagged = (turn.flagged ?? false) || (reread.flagged ?? false)  // a flag is never taken back
                } else {
                    beforeLast = last
                }
                last = turn
            }
        }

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
        // The turn before is taken back on every crisis verdict (lead, fable-review-core round 10): whether the user's words
        // alone were flagged is no longer read.
        return CareNotice(categories: categories.sorted { order.firstIndex(of: $0)! < order.firstIndex(of: $1)! },
                          sources: sources)
    }
}

/// The phone's turn reads the user's words through this screen once a turn, and its verdict goes to her turn and to
/// Hands (BrainPhoneTurn, D-273). Without the model file it is the phrase backstop alone, as BrainPhraseScreen.
extension CrisisScreen: BrainCrisisScreen {}

/// Which screen the phone's turn uses (round 3): the model screen when its file is the pinned one, the phrase backstop
/// alone otherwise, and the line Settings shows so the phrases-only case is never silent. The app keeps one
/// CrisisScreen (PhoneCrisisScreen.shared, read once) and asks here each turn.
public enum CrisisScreenChoice {
    /// The screen for a turn. `.on`, or still loading (its first turn waits for the load, which it shares): the model
    /// screen. Missing, not the pinned bytes, or failed: BrainPhraseScreen, and the file is never read. It always
    /// screens (the verdict feeds Hands' holds, as on the Bridge); the user's card switch is applied in `care` only.
    /// Nothing is changed on `model`.
    public static func screen(_ model: CrisisScreen) -> BrainCrisisScreen {
        switch model.status {
        case .on, .notLoaded: model
        case .missing, .bad, .error: BrainPhraseScreen(cardEnabled: true)
        }
    }

    /// As `screen(_:)`: `cardEnabled` is not applied to the verdict (the holds need it whatever the switch says);
    /// pass it to `care(verdict:userText:cardEnabled:)`.
    public static func screen(_ model: CrisisScreen, cardEnabled _: Bool) -> BrainCrisisScreen { screen(model) }

    /// The card for her reply from the phone's verdict, as PhoneCare.onReply when the Bridge gave none: the verdict's
    /// card when the user's switch is on, and the medical note whatever the switch says. nil: nothing to show.
    /// `verdict` is read with the card on (holds apply whatever the switch says); the switch decides only what is
    /// shown.
    public static func care(verdict: CareNotice?, userText: String, cardEnabled: Bool) -> StreamCare? {
        let card = cardEnabled ? verdict : nil
        let medical = MedicalRule.isMedical(userText)
        guard card != nil || medical else { return nil }
        guard let card else { return StreamCare(kind: "medical", notes: ["medical"]) }
        return StreamCare(kind: card.kind, categories: card.categories.map(\.rawValue), sources: card.sources,
                          version: card.version, notes: medical ? ["medical"] : [])
    }

    /// Settings' line under the crisis card switch.
    public static func settingsLine(_ status: CrisisScreen.Status) -> String {
        switch status {
        case .on: "Crisis screen: on"
        case .notLoaded: "Crisis screen: loading"
        case .missing: "Crisis screen: phrases only (file missing)"
        case .bad: "Crisis screen: phrases only (file not the pinned one)"
        case .error: "Crisis screen: phrases only (file not read)"
        }
    }
}
