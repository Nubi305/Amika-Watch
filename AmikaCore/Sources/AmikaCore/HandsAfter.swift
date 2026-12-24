import Foundation

// Round 28 (the lead's gap check, docs/COMPANION_NEXT.md): what the hands did can be taken back. A cancel that takes
// more than one booking asks first ("Cancel all 3 timers …? Say yes to cancel them."), and the last thing the hands did
// can be undone on the next turn, inside 10 seconds ("undo that"), or by the button on her reply. Right after a
// booking, a whole "cancel" or "never mind" takes that booking back (the lead's ruling with talk-flow's stop phrases).
// Each waits for the very next turn only; the words are a closed list, said as the whole turn (D-434). Holds bookings
// (to put back what was cancelled), never their words.

public struct HandsAfter: Sendable, Equatable {
    /// What the hands did on a turn.
    public struct Act: Sendable, Equatable {
        public let booked: [HandsBooking]
        public let cancelled: [HandsBooking]
        public let at: Date
    }

    /// A cancel of more than one that she asked them to confirm.
    public struct Confirm: Sendable, Equatable {
        public let bookings: [HandsBooking]
        public let kind: HandsBooking.Kind
        public let at: Date
    }

    /// What their turn does with what waits.
    public enum Step: Sendable, Equatable {
        /// Take back the last act: cancel what it booked, book again what it cancelled.
        case undo(Act)
        /// They said yes: cancel these.
        case confirmed([HandsBooking])
        /// They said no to the confirm.
        case declined
        /// Round 30: "undo that" after the 10 s: nothing is undone, and she says so.
        case tooLate(Act)
        /// errands step 1: their yes to the event she read back: add it.
        case add(CalendarDraft)
        /// errands step 1: their no to it.
        case addDeclined
        /// errands step 2: their yes to clearing this list; their no; a whole "clear it" after she read or changed it.
        case clear(String)
        case clearDeclined
        case clearAsked(String)
        /// ask-right step 6: their yes to the alarm or timer she offered after a question about one ("Want me to set
        /// one for tomorrow at 8am?"); their no.
        case offered(HandsBooking)
        case offerDeclined
    }

    /// errands steps 1 and 2: an event she read back, or a list she asked to clear, waiting for their yes.
    public struct Proposal: Sendable, Equatable {
        public let draft: CalendarDraft?
        public let clear: String?
        public let at: Date
        /// ask-right step 6: an alarm or a timer she offered to set (HandsDid): booked only on their whole yes.
        public var offer: HandsBooking?
    }
    public private(set) var proposal: Proposal?
    /// errands step 2: the list she just read or changed, for a whole "clear it" on the very next turn.
    public struct Shown: Sendable, Equatable {
        public let name: String
        public let at: Date
    }
    public private(set) var listShown: Shown?

    public private(set) var act: Act?
    public private(set) var confirm: Confirm?
    /// Turns begun since the act or the confirm: each waits for the very next turn only.
    public private(set) var begun = 0
    /// Round 30: the last act, kept past the turn and the 10 s (not their words) so a late "undo that" is told it is too
    /// late rather than handed to her mind. Gone after `lateFor`, after an undo, and on Delete All (`wipe`).
    public private(set) var lastAct: Act?

    /// An undo by word or button, inside this long from the act.
    public static let undoFor: TimeInterval = 10
    /// A whole "cancel" / "never mind" right after a booking, and a confirm: inside this long (as the which-one slot).
    public static let answerFor: TimeInterval = 120
    /// A whole "undo that" this long after her last act is told it is too late (round 30); after it, her mind's.
    public static let lateFor: TimeInterval = 600

    public init() {}

    /// Every turn's entry (PhoneHands.turnBegins).
    public mutating func began() { begun += 1 }

    /// The hands booked or cancelled on this turn: it can be undone on the next one. A turn that did neither leaves
    /// nothing to undo.
    public mutating func did(booked: [HandsBooking], cancelled: [HandsBooking], now: Date) {
        confirm = nil
        proposal = nil
        act = booked.isEmpty && cancelled.isEmpty ? nil : Act(booked: booked, cancelled: cancelled, at: now)
        if let act { lastAct = act }
        begun = 0
    }

    /// She asked them to confirm a cancel of these.
    public mutating func asksConfirm(_ bookings: [HandsBooking], kind: HandsBooking.Kind, now: Date) {
        guard bookings.count > 1 else { return }
        act = nil
        proposal = nil
        confirm = Confirm(bookings: bookings, kind: kind, at: now)
        begun = 0
    }

    /// A flagged turn, or the Mac takes the turn: nothing waits (a late "undo that" is still told it is too late).
    public mutating func forget() {
        act = nil
        confirm = nil
        proposal = nil
        listShown = nil
        begun = 0
    }

    /// Delete All: nothing of what she did is kept.
    public mutating func wipe() {
        forget()
        lastAct = nil
    }

    func fresh(_ at: Date, within: TimeInterval, now: Date) -> Bool {
        begun <= 1 && now >= at && now.timeIntervalSince(at) <= within
    }

    /// The last act can be undone (the button on her reply, or "undo that"): the very next turn, inside 10 s.
    public func canUndo(now: Date) -> Bool {
        guard let act else { return false }
        return fresh(act.at, within: Self.undoFor, now: now)
    }

    /// Something of the hands' waits for their next words: a confirm, a booking a whole "cancel" takes back, or an
    /// undo. talk-flow's stop phrases leave the turn to the hands while this is true (with the which-one slot:
    /// PhoneHands.awaitsAnswer).
    public func awaitsAnswer(now: Date) -> Bool {
        if let confirm, fresh(confirm.at, within: Self.answerFor, now: now) { return true }
        if let proposal, fresh(proposal.at, within: Self.answerFor, now: now) { return true }
        if let listShown, fresh(listShown.at, within: Self.answerFor, now: now) { return true }
        if let act, !act.booked.isEmpty, fresh(act.at, within: Self.answerFor, now: now) { return true }
        return canUndo(now: now)
    }

    /// The button on her reply: the last act, when it can still be undone. Taken once.
    public mutating func undo(now: Date) -> Act? {
        guard canUndo(now: now), let act else { return nil }
        forget()
        lastAct = nil
        return act
    }

    /// Round 30: the button pressed after the 10 s: her too-late line while her last act is recent, else nil.
    public func lateLine(now: Date) -> String? {
        guard !canUndo(now: now), let lastAct, now >= lastAct.at, now.timeIntervalSince(lastAct.at) <= Self.lateFor else { return nil }
        return Self.tooLateLine(lastAct)
    }

    // The closed lists (D-434: the whole turn, after the closed leads and tails below; nothing else is read).
    static let undoWords: [[String]] = [["undo"], ["undo", "that"], ["undo", "undo"], ["undo", "last", "action"], ["undo", "the", "last", "action"],
        ["undo", "my", "last", "one"], ["undo", "your", "last", "one"], ["undo", "what", "you", "did"], ["undo", "what", "you", "just", "did"], ["undo", "it"], ["undo", "this"], ["undo", "the", "last", "one"],
                                        ["undo", "the", "last", "thing"], ["undo", "what", "you", "just", "did"], ["undo", "that", "one"],
                                        ["take", "that", "back"], ["take", "it", "back"],
                                        ["reverse", "that"], ["reverse", "it"], ["revert", "that"], ["revert", "it"]]
    /// After a cancel only: what they want back is what was cancelled.
    static let backWords: [[String]] = [["put", "it", "back"], ["put", "them", "back"], ["put", "that", "back"], ["bring", "it", "back"],
                                        ["bring", "them", "back"], ["bring", "that", "back"]]
    /// Right after a booking only: the booking is what they take back.
    static let takeBackWords: [[String]] = [["cancel"], ["cancel", "that"], ["cancel", "it"], ["never", "mind"], ["nevermind"],
                                            ["scratch", "that"], ["scrap", "that"], ["scrap", "it"], ["forget", "it"], ["forget", "that"],
                                            ["don't", "set", "it"], ["dont", "set", "it"], ["don't"], ["dont"], ["changed", "my", "mind"],
                                            ["i", "changed", "my", "mind"], ["i've", "changed", "my", "mind"], ["delete", "that"],
                                            ["delete", "it"], ["delete", "that", "one"], ["remove", "that"], ["remove", "it"],
                                            ["get", "rid", "of", "it"], ["get", "rid", "of", "that"]]
    static let yesWords: [[String]] = [["yes"], ["yeah"], ["yep"], ["yup"], ["yea"], ["sure"], ["ok"], ["okay"], ["correct"], ["definitely"],
                                       ["absolutely"], ["uh", "huh"], ["sure", "thing"], ["do", "it"], ["go", "ahead"], ["go", "for", "it"],
                                       ["please", "do"], ["that's", "fine"], ["thats", "fine"], ["cancel", "them"], ["cancel", "them", "all"],
                                       ["cancel", "both"], ["cancel", "all", "of", "them"], ["kill", "them"], ["both"], ["both", "of", "them"],
                                       ["all", "of", "them"], ["yes", "please"], ["sure", "go", "ahead"]]
    static let noWords: [[String]] = [["no"], ["nope"], ["nah"], ["no", "thanks"], ["never", "mind"], ["nevermind"], ["don't"], ["dont"],
                                      ["not", "yet"], ["no", "way"], ["leave", "them"], ["leave", "it"], ["leave", "them", "alone"],
                                      ["leave", "them", "running"], ["keep", "them"], ["keep", "'em"], ["keep", "em"], ["keep", "both"],
                                      ["keep", "them", "both"], ["cancel", "nothing"], ["forget", "it"], ["don't", "cancel", "them"],
                                      ["dont", "cancel", "them"], ["don't", "cancel"], ["don't", "touch", "them"], ["dont", "touch", "them"],
                                      ["i", "still", "need", "them"], ["i", "need", "them"]]
    /// errands step 1: the yes that adds the event she read back, and the no that drops it. The cancel confirm's
    /// own words ("cancel them", "both") are not among them.
    static let addYesWords: [[String]] = [["yes"], ["yeah"], ["yep"], ["yup"], ["yea"], ["sure"], ["ok"], ["okay"], ["correct"],
                                          ["definitely"], ["absolutely"], ["sure", "thing"], ["do", "it"], ["go", "ahead"],
                                          ["go", "for", "it"], ["please", "do"], ["that's", "fine"], ["thats", "fine"],
                                          ["yes", "please"], ["sure", "go", "ahead"], ["add", "it"], ["yes", "add", "it"],
                                          ["that's", "right"], ["thats", "right"]]
    /// Real tasks step 2: more yes to "Clear your grocery list?".
    static let clearYesWords: [[String]] = [["all", "of", "it"], ["everything"], ["the", "whole", "thing"], ["the", "whole", "list"],
                                            ["clear", "it"], ["clear", "it", "all"], ["all", "of", "them"], ["all"], ["the", "lot"]]
    /// "the grocery list", "my grocery list", "grocery list", "groceries": the list she asked about, by its name.
    static func named(_ name: String) -> [[String]] {
        let n = HandsCancelParse.words(name)
        var forms: [[String]] = [n + ["list"], ["the"] + n + ["list"], ["my"] + n + ["list"], ["yes", "the"] + n + ["list"]]
        if name == "grocery" { forms += [["groceries"], ["the", "groceries"], ["my", "groceries"]] }
        return forms
    }

    /// errands step 2: "clear it" right after she read or changed a list (the whole turn).
    static let clearItWords: [[String]] = [["clear", "it"], ["clear", "that"], ["empty", "it"], ["clear", "it", "out"], ["wipe", "it"],
                                           ["clear", "the", "whole", "thing"], ["clear", "it", "all"], ["clear", "everything"]]
    static let addNoWords: [[String]] = [["no"], ["nope"], ["nah"], ["no", "thanks"], ["never", "mind"], ["nevermind"], ["don't"],
                                         ["dont"], ["not", "yet"], ["no", "way"], ["forget", "it"], ["don't", "add", "it"],
                                         ["dont", "add", "it"], ["cancel"], ["cancel", "that"], ["leave", "it"]]
    /// Leads said before the whole answer: fillers for all; a yes or a no may also open the same answer ("ok yes",
    /// "nope, keep both"), and an undo may open with a slip ("oops", "no wait").
    static let fillers: Set<String> = ["oh", "um", "uh", "umm", "hmm", "ah", "amika", "hey", "well", "so", "wait", "actually", "oops",
                                       "whoops"]
    static let politeLeads: [[String]] = [["can", "you"], ["could", "you"], ["would", "you"], ["will", "you"], ["please"],
                                          ["hold", "on"], ["no", "wait"], ["go", "ahead", "and"]]
    /// ask-right step 6: a whole yes to "Want me to set one for …?", besides the add's own.
    static let offerYesWords: [[String]] = [["set", "it"], ["set", "one"], ["yes", "set", "it"], ["please", "do"], ["do", "it"], ["go", "ahead"],
                                            ["yes", "please"], ["set", "it", "up"], ["add", "it"], ["start", "it"], ["start", "one"]]
    static let yesLeads: Set<String> = ["yes", "yeah", "yep", "yup", "ok", "okay", "sure"]
    static let noLeads: Set<String> = ["no", "nope", "nah"]

    /// "cancel the alarm you just set", "get rid of the timer you just made": right after one booking of that kind.
    static func justBooked(_ w: [String], kind: HandsBooking.Kind) -> Bool {
        var w = w
        if let f = w.first, ["cancel", "delete", "remove", "scrap", "forget"].contains(f) { w.removeFirst() }
        else if Array(w.prefix(3)) == ["get", "rid", "of"] { w.removeFirst(3) }
        else { return false }
        guard w.count >= 2, ["the", "that"].contains(w[0]), w[1] == kind.rawValue else { return false }
        let rest = Array(w.dropFirst(2))
        return rest.isEmpty || [["you", "just", "set"], ["you", "just", "made"], ["you", "just", "added"], ["you", "just", "booked"],
                                ["you", "set"], ["you", "made"]].contains(rest)
    }

    /// "bring that timer back", "put my alarms back": right after a cancel of that kind.
    static func backAgain(_ w: [String], kinds: Set<HandsBooking.Kind>) -> Bool {
        guard w.count == 4 || w.count == 5, ["bring", "put"].contains(w[0]), w.last == "back",
              ["that", "the", "my", "those"].contains(w[1]) else { return false }
        let noun = w.count == 5 ? (w[2] == "last" ? w[3] : "") : w[2]
        return kinds.contains { $0.rawValue == noun || $0.rawValue + "s" == noun }
    }

    /// Their words with what waits: a step, or nil (what waited is gone and the turn goes its normal way). Read as the
    /// whole turn, after the closed leads and a polite tail.
    public mutating func turn(_ said: String, now: Date) -> Step? {
        let waitingConfirm = confirm.flatMap { fresh($0.at, within: Self.answerFor, now: now) ? $0 : nil }
        let waitingProposal = proposal.flatMap { fresh($0.at, within: Self.answerFor, now: now) ? $0 : nil }
        let shownList = listShown.flatMap { fresh($0.at, within: Self.answerFor, now: now) ? $0.name : nil }
        let waitingAct = act.flatMap { fresh($0.at, within: Self.answerFor, now: now) ? $0 : nil }
        let undoable = canUndo(now: now)
        let late = lastAct.flatMap { now >= $0.at && now.timeIntervalSince($0.at) <= Self.lateFor ? $0 : nil }
        forget()
        guard waitingConfirm != nil || waitingProposal != nil || shownList != nil || waitingAct != nil || late != nil else { return nil }
        var w = HandsCancelParse.words(said)
        let lists = Self.yesWords + Self.noWords + Self.undoWords + Self.backWords + Self.takeBackWords
            + (waitingProposal != nil ? Self.addYesWords + Self.addNoWords : []) + (waitingProposal?.offer != nil ? Self.offerYesWords : []) + (shownList != nil ? Self.clearItWords : [])
        // A question is no answer, but a whole "do it" (which opens like one) is.
        if HandsCancelParse.isQuestion(said), !lists.contains(w) { return nil }
        var trimmed = true
        while trimmed, !lists.contains(w) {
            trimmed = false
            while let f = w.first, w.count > 1, Self.fillers.contains(f), !lists.contains(w) { w.removeFirst(); trimmed = true }
            for lead in Self.politeLeads where w.count > lead.count && Array(w.prefix(lead.count)) == lead {
                w.removeFirst(lead.count)
                trimmed = true
            }
            for tail in [["please"], ["thanks"], ["thank", "you"], ["now"], ["then"]]
            where w.count > tail.count && Array(w.suffix(tail.count)) == tail {
                w.removeLast(tail.count)
                trimmed = true
            }
        }
        let said = w
        // The whole of it is on the list, or is after the list's own leads ("ok yes", "nope, keep both", "no, undo it").
        func whole(_ list: [[String]], leads: Set<String>) -> Bool {
            var v = said
            if list.contains(v) { return true }
            while let f = v.first, v.count > 1, leads.contains(f) {
                v.removeFirst()
                if list.contains(v) { return true }
            }
            return false
        }
        // Round 30: an undo word after the 10 s (or a turn later): nothing is undone, and she says so.
        if !undoable, let late, waitingConfirm == nil, waitingProposal == nil, whole(Self.undoWords, leads: Self.noLeads)
            || (!late.cancelled.isEmpty && (whole(Self.backWords, leads: Self.noLeads)
                                            || Self.backAgain(said, kinds: Set(late.cancelled.map(\.kind))))) {
            return .tooLate(late)
        }
        // errands step 1: only a whole yes adds the event she read back; a whole no drops it, and so does anything else.
        if let p = waitingProposal {
            if let offer = p.offer {
                if whole(Self.addYesWords + Self.offerYesWords, leads: Self.yesLeads) { return .offered(offer) }
                return whole(Self.addNoWords, leads: Self.noLeads) ? .offerDeclined : nil
            }
            if whole(Self.addYesWords, leads: Self.yesLeads) { return p.draft.map { .add($0) } ?? p.clear.map { .clear($0) } }
            // Real tasks step 2: a clear she asked about is also yes to "all of it", or to the list's own name ("the
            // grocery list"), the one she named.
            if let name = p.clear, whole(Self.clearYesWords + Self.named(name), leads: Self.yesLeads) { return .clear(name) }
            if whole(Self.addNoWords, leads: Self.noLeads) { return p.draft != nil ? .addDeclined : .clearDeclined }
            return nil
        }
        if let shownList, whole(Self.clearItWords, leads: []) { return .clearAsked(shownList) }
        if let c = waitingConfirm {
            if whole(Self.yesWords, leads: Self.yesLeads) { return .confirmed(c.bookings) }
            if whole(Self.noWords, leads: Self.noLeads) { return .declined }
            return nil
        }
        guard let a = waitingAct else { return nil }
        var taken = false
        if undoable, whole(Self.undoWords, leads: Self.noLeads) { taken = true }
        if undoable, !a.cancelled.isEmpty,
           whole(Self.backWords, leads: Self.noLeads) || Self.backAgain(said, kinds: Set(a.cancelled.map(\.kind))) {
            taken = true
        }
        if !a.booked.isEmpty, a.cancelled.isEmpty {
            if whole(Self.takeBackWords, leads: Self.noLeads) { taken = true }
            if a.booked.count == 1, Self.justBooked(said, kind: a.booked[0].kind) { taken = true }
        }
        guard taken else { return nil }
        lastAct = nil
        return .undo(a)
    }

    /// The turn's reply from what waits (a confirm, or an act to undo), read before the which-one slot: nil when
    /// nothing waits or their words are not for it (and what waited is gone). Every turn passes here.
    public mutating func reply(to said: String, clock: HandsClock) -> HandsReply? {
        switch turn(said, now: clock.now) {
        case nil: return nil
        case .undo(let act)?: return Self.reply(undoing: act, clock: clock)
        case .confirmed(let bookings)?: return Self.reply(confirmed: bookings, clock: clock)
        case .declined?: return HandsReply(text: Self.declinedLine, undoable: false)
        case .tooLate(let act)?: return HandsReply(text: Self.tooLateLine(act), undoable: false)
        case .add(let draft)?: return HandsCalendarAdd.reply(confirmed: draft, clock: clock)
        case .addDeclined?: return HandsReply(text: HandsCalendarAdd.declined, undoable: false)
        case .clear(let name)?: return HandsLists.reply(cleared: name)
        case .clearDeclined?: return HandsReply(text: HandsLists.clearDeclined, undoable: false)
        case .clearAsked(let name)?: return HandsLists.clearAsk(name, count: nil)
        case .offered(let b)?:
            // booked as the order she offered, from the clock of their yes (a timer runs its whole length from now)
            if b.kind == .timer, let lasts = b.lasts {
                return HandsTimer.timer("set a timer for \(HandsTimer.spokenDuration(lasts))", clock: clock, id: b.id)
            }
            return HandsTimer.alarm("set an alarm for \(HandsDid.offerWhen(b, clock: clock))", clock: clock, id: b.id)
        case .offerDeclined?: return HandsReply(text: Self.offerDeclinedLine, undoable: false)
        }
    }

    /// What the reply did, once its actions are done (PhoneHands.line, RouteMirror): a confirm waits, an act can be
    /// undone, an undo leaves nothing.
    public mutating func after(_ reply: HandsReply, booked: [HandsBooking], cancelled: [HandsBooking], now: Date) {
        if reply.proposes != nil || reply.proposesClear != nil || reply.offers != nil {
            forget()
            proposal = Proposal(draft: reply.proposes, clear: reply.proposesClear, at: now, offer: reply.offers)
        } else if let name = reply.listShown {
            forget()
            listShown = Shown(name: name, at: now)
        } else if !reply.confirms.isEmpty, let kind = reply.confirms.first?.kind {
            asksConfirm(reply.confirms, kind: kind, now: now)
        } else if reply.undoable {
            did(booked: booked, cancelled: cancelled, now: now)
        } else {
            forget()
        }
    }

    /// Her reply for an undo: the actions that take the act back, and her line. A cancelled booking whose time has
    /// passed is not booked again, and she says so.
    public static func reply(undoing act: Act, clock: HandsClock) -> HandsReply {
        var actions: [HandsReply.Action] = []
        var said: [String] = []
        if !act.booked.isEmpty {
            actions.append(.cancel(act.booked))
            said.append(act.booked.count == 1 ? "I cancelled the \(HandsTimer.noun(act.booked[0].kind, 1)) I just set"
                                              : "I cancelled the \(act.booked.count) I just set")
        }
        if !act.cancelled.isEmpty {
            let back = act.cancelled.filter { $0.fireAt > clock.now.timeIntervalSince1970 }
            let gone = act.cancelled.count - back.count
            actions += back.map { .book($0) }
            if !back.isEmpty {
                let kind = HandsTimer.noun(back[0].kind, back.count)
                said.append(back.count == 1 ? "your \(back[0].name.map { "\($0) " } ?? "")\(kind) is back"
                                            : "\(back.count) \(kind) are back: \(HandsTimer.joined(back.map { HandsTimer.item($0, clock: clock) }))")
            }
            if gone > 0 { said.append(gone == 1 ? "one had already gone off, so it can't come back" : "\(gone) had already gone off, so they can't come back") }
        }
        let line = "Okay, undone: " + said.joined(separator: "; ") + "."
        return HandsReply(text: line, actions: actions, ifBookingFails: HandsLine.notAllowed, undoable: false)
    }

    /// Her reply when they confirm or decline.
    /// Those whose time has passed since she asked are gone already: not cancelled, and she says so.
    public static func reply(confirmed bookings: [HandsBooking], clock: HandsClock) -> HandsReply {
        let still = bookings.filter { $0.fireAt > clock.now.timeIntervalSince1970 }
        guard let kind = still.first?.kind else { return HandsReply(text: "Those are gone already, so I cancelled nothing.", undoable: false) }
        return HandsTimer.cancelNow(still, kind: kind, clock: clock)  // their yes: the only way more than one goes
    }

    public static let offerDeclinedLine = "Okay, I set nothing."
    public static let declinedLine = "Okay, I cancelled nothing."

    /// Round 30b (33-8): their part of the turn filed for the Undo button (PhoneModel.undoHands): its label.
    public static let buttonSaid = "Undo"

    /// Round 30: "undo that" after the 10 s. Nothing is undone; she says so, and how to do it by hand.
    public static func tooLateLine(_ act: Act) -> String {
        let how = act.cancelled.isEmpty
            ? "It's still set: to remove it, say cancel and which one."
            : "To set it again, ask me for it again."
        return "It's too late to undo that: I can only undo in the 10 seconds after I do something, so I didn't change anything. " + how
    }
}
