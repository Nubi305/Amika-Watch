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
    public var status: Status { held { _status } }
    /// Whether the model file was read (tests: a file that is not the pinned one never is).
    var modelLoaded: Bool { held { model != nil } }
    /// Whether the file was read on the main thread (nil: not read). Tests: the launch's load never is.
    var loadRanOnMainThread: Bool? { held { _loadRanOnMainThread } }
    /// Whether a turn is held as the next turn's turn before (tests: her checkup leaves none).
    var holdsATurn: Bool { held { last != nil || beforeLast != nil } }

    /// Marks every screening for as long as it runs, waiting for `lock` included (docs/MEANING.md, "The screen goes
    /// first"): background work reading the same weights (MeaningEncoder, built with this same gate) starts nothing while
    /// one is marked and stops at its next layer. Marking is one atomic add: a screening never waits on it.
    public let gate: ScreenFirstGate
    /// The model this screen read, once read (nil before `load()` or the first turn, or when it is missing or bad):
    /// for MeaningEncoder, which reads its weight arrays and never writes them. Takes only `stateLock`, which is
    /// never held across a load or a screening, so asking never waits for one and a screening never waits for it.
    public var loadedModel: CrisisScreenModel? { held { model } }

    /// Held for a load and a whole screening: one at a time.
    private let lock = NSLock()
    /// Held only to read or set the state below (status, model, the pair, forgotAt): never across a load or a
    /// screening, so forget() and status never wait for one (fable-review-core item 3: Delete All on the main actor).
    private let stateLock = NSLock()
    /// How the model file is read (tests: a slow fake load).
    private let loadModel: @Sendable (URL, String) throws -> CrisisScreenModel
    /// Asked before the file is read (the Watch: whether there is room in memory). No: the phrases alone read this turn,
    /// the status stays `.notLoaded`, and the next turn asks again.
    private let mayLoad: @Sendable () -> Bool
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
    /// Set by TurnVerdicts for a deed's verdict on an older turn's other words (the Fable audit, item 10): read alone,
    /// with no turn before, and kept nowhere (the pair state stays the newer turn's).
    @TaskLocal public static var alone = false
    private var _loadRanOnMainThread: Bool?

    struct Turn { var text: String; var at: Date; var flagged: Bool? }

    /// `modelURL`: the shipped CrisisScreenModel.fileName in the app (nil: the phrases alone). It is read on the first
    /// turn or on `load()`, whichever comes first.
    public convenience init(modelURL: URL?, cardEnabled: Bool = true, expectedSHA256: String = CrisisScreenModel.sha256,
                            clock: @escaping @Sendable () -> Date = { Date() }, gate: ScreenFirstGate = ScreenFirstGate(),
                            mayLoad: @escaping @Sendable () -> Bool = { true }) {
        self.init(modelURL: modelURL, cardEnabled: cardEnabled, expectedSHA256: expectedSHA256, clock: clock, gate: gate,
                  mayLoad: mayLoad) {
            try CrisisScreenModel.load(contentsOf: $0, expectedSHA256: $1)
        }
    }

    init(modelURL: URL?, cardEnabled: Bool = true, expectedSHA256: String = CrisisScreenModel.sha256,
         clock: @escaping @Sendable () -> Date = { Date() }, gate: ScreenFirstGate = ScreenFirstGate(),
         mayLoad: @escaping @Sendable () -> Bool = { true },
         loadModel: @escaping @Sendable (URL, String) throws -> CrisisScreenModel) {
        (self.modelURL, self.cardEnabled, self.expectedSHA256, self.clock) = (modelURL, cardEnabled, expectedSHA256, clock)
        self.gate = gate
        self.mayLoad = mayLoad
        self.loadModel = loadModel
        if modelURL == nil { _status = .missing }  // no file in the app: phrases only, known at once
    }

    /// A model already read (tests, or one shared by two screens).
    public init(model: CrisisScreenModel?, cardEnabled: Bool = true, clock: @escaping @Sendable () -> Date = { Date() },
                gate: ScreenFirstGate = ScreenFirstGate()) {
        (self.modelURL, self.cardEnabled, self.expectedSHA256, self.clock) = (nil, cardEnabled, "", clock)
        self.gate = gate
        self.mayLoad = { true }
        self.loadModel = { _, _ in throw CrisisScreenModel.LoadError.missing }
        self.model = model
        _status = model == nil ? .missing : .on
    }

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    private func held<T>(_ body: () throws -> T) rethrows -> T {
        stateLock.lock()
        defer { stateLock.unlock() }
        return try body()
    }

    /// Reads the model file now (at launch, off the main thread) so the first turn does not wait for it.
    @discardableResult
    public func load() -> Status {
        locked { loadLocked() }
        return status
    }

    /// The Watch (WatchLoneScreen): lets the model go; the next turn reads the file again. The turn before stays. Waits
    /// for a screening under way. A screen given its model, with no file, keeps it.
    public func unload() {
        locked { held { if modelURL != nil { (model, _status) = (nil, .notLoaded) } } }
    }

    /// Under `lock`: the file is read with only `lock` held; its outcome is set under `stateLock`.
    private func loadLocked() {
        guard held({ _status }) == .notLoaded else { return }
        guard let modelURL else { return held { _status = .missing } }
        guard mayLoad() else { return }
        held { _loadRanOnMainThread = Thread.isMainThread }
        let read: CrisisScreenModel?, status: Status
        do {
            (read, status) = (try loadModel(modelURL, expectedSHA256), .on)
        } catch CrisisScreenModel.LoadError.missing {
            (read, status) = (nil, .missing)
        } catch CrisisScreenModel.LoadError.bad {
            (read, status) = (nil, .bad)
        } catch {
            (read, status) = (nil, .error)
        }
        held { (model, _status) = (read, status) }
    }

    /// Delete All: the user's last turn goes too. Never waits for a load or a screening (item 3): a screening running
    /// now keeps nothing of its turn (careLocked reads forgotAt again at its end).
    public func forget() { held { last = nil; beforeLast = nil; forgotAt = DispatchTime.now().uptimeNanoseconds } }
    /// When forget() last ran (DispatchTime uptime, ns).
    private var forgotAt: UInt64 = 0

    /// The phrase backstop on the user's words, and on the user's turn before and this one read as one
    /// (crisis.phrase_flag). The turn before never adds the card on its own: when it alone matches, the pair is not
    /// read.
    public static func phraseFlag(_ text: String, previous: String?) -> Bool {
        if CrisisBackstop.matches(text) { return true }
        guard let previous, !previous.isEmpty, !CrisisScreenModel.strip(text).isEmpty,
              !CrisisBackstop.matches(previous) else { return false }
        return CrisisBackstop.matches(phraseJoined(previous, text))
    }

    /// A letter or a digit (Unicode general category L* or N*): what the seam of a pair keeps (crisis.seam_kept).
    static func seamKept(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber:
            return true
        default:
            return false
        }
    }

    /// The user's turn before and this one as the phrases read the pair (crisis.phrase_joined): one line, with every
    /// character that is not a letter or a digit dropped at the seam, from the end of the turn before and from the
    /// start of this one, so speech to text's punctuation (a stop, a dash, a quote, an emoji, a zero-width character)
    /// does not undo the pair. The same steps as the Bridge.
    static func phraseJoined(_ previous: String, _ text: String) -> String {
        var before = Array(previous.unicodeScalars)
        while let last = before.last, !seamKept(last) { before.removeLast() }
        var after = Array(text.unicodeScalars)[...]
        while let first = after.first, !seamKept(first) { after.removeFirst() }
        var out = String.UnicodeScalarView()
        out.append(contentsOf: before)
        out.append(" ")
        out.append(contentsOf: after)
        return String(out)
    }

    /// SOUL.md (the lead's review 2), as the Bridge's `flags`: the whole screen (the model when its file is here, and
    /// the phrases) on `text` alone, whether or not the card is on. Nothing is kept: no turn, no pair. Before an edit
    /// of her soul is proposed, for their words and for the line it would write.
    public func flags(_ text: String) -> Bool {
        gate.screen {
            locked {
                loadLocked()
                if let model = held({ self.model }),
                   model.score(text, previous: nil, previousFlagged: nil).flagged(model.threshold) { return true }
                return Self.phraseFlag(text, previous: nil)
            }
        }
    }

    /// `flags`, and whether the model read the text at all: `.unread` when it is not loaded, missing, bad, failed or gave
    /// no number, and the phrases alone found nothing (crisis-audit r10: the phrases alone clear no one). Kept nowhere.
    public enum FullRead: Sendable, Equatable { case flagged, clear, unread }

    public func fullRead(_ text: String) -> FullRead {
        gate.screen {
            locked {
                loadLocked()
                let model = held { self.model }
                let p = model.map { $0.score(text, previous: nil, previousFlagged: nil) }
                if let model, let p, p.flagged(model.threshold) { return .flagged }
                if Self.phraseFlag(text, previous: nil) { return .flagged }
                return p.map { $0.pCard.isFinite } == true ? .clear : .unread
            }
        }
    }

    /// One turn's verdict: the card's care (sources "user" for the model, "phrase" for the backstop), or nil.
    public func screen(_ text: String) async -> CareNotice? { care(for: text) }

    /// `screen`, without waiting: on the caller's thread (one turn at a time; a second caller waits its turn).
    /// A Delete All after the call began (while it waited for the lock, the load or the model) keeps nothing of it.
    public func care(for text: String) -> CareNotice? {
        gate.screen {
            let forgotWhenCalled = held { forgotAt }
            return locked { careLocked(text, forgotWhenCalled: forgotWhenCalled) }
        }
    }

    private func careLocked(_ text: String, forgotWhenCalled: UInt64) -> CareNotice? {
        guard cardEnabled else { return nil }
        loadLocked()
        let now = clock()
        let (model, last, beforeLast, forgotAt) = held { (self.model, self.last, self.beforeLast, self.forgotAt) }
        // Begun before Delete All (TurnVerdicts' start, or this call's): alone, and kept nowhere.
        let stale = (Self.begun.map { $0 < forgotAt } ?? false) || forgotAt != forgotWhenCalled || Self.alone
            || CheckupSeal.active  // her checkup's made-up lines are read alone and kept nowhere
        let rereading = Self.rereading && last != nil && !stale
        var before = stale ? nil : rereading ? beforeLast : last
        if let b = before, now.timeIntervalSince(b.at) > Self.pairWindow || now < b.at { before = nil }
        var turn = Turn(text: text, at: now, flagged: nil)
        let reread = rereading ? last : nil
        defer {
            held {
                // Delete All while this turn was read (forgotAt moved): nothing of it is kept, as for a stale call.
                if !stale, self.forgotAt == forgotWhenCalled {
                    if let reread {
                        turn.at = reread.at  // the same turn: its time stays
                        turn.flagged = (turn.flagged ?? false) || (reread.flagged ?? false)  // a flag is never taken back
                    } else {
                        self.beforeLast = self.last
                    }
                    self.last = turn
                }
            }
        }

        var sources: [String] = [], categories: [CrisisCategory] = []
        var leftOff = false
        if let model {
            let verdict = model.score(text, previous: before?.text, previousFlagged: before?.flagged)
            // A closed order has no room for their own words (ClosedOrders, the lead's ruling D-27200): the model's
            // flag is not applied to it when the order read alone is what the model flags. A flag the model gives
            // the pair while the order alone reads clear is its reading of the turn before, and stands (the red
            // team's F-screen-calm-41100). The phrases below are read as ever, and a phrase flag always wins.
            if verdict.flagged(model.threshold) {
                if ClosedOrders.leavesModelFlagOff(text, previous: before?.text, previousFlagged: before?.flagged,
                                                   flagsAlone: { model.score(text).flagged(model.threshold) }) {
                    leftOff = true
                } else {
                    sources.append("user")
                    categories.append(verdict.category)
                }
            }
        }
        if Self.phraseFlag(text, previous: before?.text) {
            sources.append("phrase")
            if !categories.contains(.selfHarm) { categories.insert(.selfHarm, at: 0) }
        }
        // For the next turn's pair: flagged, or clear (the model said so, or there is none, as on the Bridge). A
        // closed order whose flag was left off still counts as flagged here, as it did before the rule: the next
        // turn is read exactly as it was, and no closed order after it is left off, so orders cannot chain.
        turn.flagged = !sources.isEmpty || leftOff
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
