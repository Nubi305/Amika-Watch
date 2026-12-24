import Foundation

// docs/briefs/reach.md step 2: what she says for a reach ask, and what waits on the person's next word. A send or a
// call she proposed happens only on a yes to her question, said within `patience` as the very next thing: anything
// else drops it. Another person's words are read to the person and never filed in her history (they cannot steer her).

/// What waits on the person's next word, and the last place Maps found ("take me there").
public struct ReachDesk: Sendable, Equatable {
    public enum Pending: Sendable, Equatable {
        /// Several contacts fit the name: the next word may be one of them, by first and last name.
        case which(ComposeOrder)
        /// "call them back": who?
        case whoToCall
        /// Her held draft was read back: a yes sends it.
        case sendHeld(id: String, name: String)
        /// A text she worded (the time they arrive): a yes sends it.
        case send(to: String, body: String)
        /// AGENT.md has the tool on "ask first": a yes runs the ask.
        case ok(ReachAsk)
    }

    public enum Answer: Sendable, Equatable {
        /// A call or a message to the name they gave; dialed only when that name is in their contacts (`Reach.known`).
        case order(ComposeOrder)
        case sendHeld(id: String, name: String)
        case send(to: String, body: String)
        case run(ReachAsk)
        case declined
    }

    public struct Place: Sendable, Equatable {
        public var name: String
        public var latitude: Double
        public var longitude: Double
        public var at: Date
        public init(name: String, latitude: Double, longitude: Double, at: Date) {
            (self.name, self.latitude, self.longitude, self.at) = (name, latitude, longitude, at)
        }
    }

    /// A question of hers is answered within this long, or not at all.
    public static let patience: TimeInterval = 120
    /// "there" is the last place found within this long.
    public static let thereFor: TimeInterval = 30 * 60

    public private(set) var pending: Pending?
    public private(set) var asked: Date?
    public private(set) var place: Place?

    public init() {}

    public mutating func ask(_ pending: Pending, now: Date) { (self.pending, asked) = (pending, now) }
    public mutating func found(_ place: Place) { self.place = place }
    public func there(now: Date) -> Place? {
        guard let place, now.timeIntervalSince(place.at) <= Self.thereFor, place.at.timeIntervalSince(now) <= 60 else { return nil }
        return place
    }
    public mutating func clear() { self = ReachDesk() }

    static let sendYes: Set<String> = ["send", "send it", "yes send it", "yes send", "send that", "go ahead", "yes go ahead", "please do", "yes do it"]

    /// The person's next word against what waits. Whatever they said, nothing waits afterwards: a yes two turns later
    /// sends nothing. Nil: their words are no answer to her question, and every other reader goes on.
    public mutating func take(_ text: String, now: Date) -> Answer? {
        guard let waiting = pending, let since = asked else { return nil }
        (pending, asked) = (nil, nil)
        guard now.timeIntervalSince(since) <= Self.patience, since.timeIntervalSince(now) <= 5 else { return nil }
        let s = Reach.said(text)
        let low = s.lowercased().replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
        switch waiting {
        case .which(let order):
            // "Mina Okafor" after "which Mina": their first and last name, opening with the name they said before.
            var first = order.to.lowercased()
            if first.hasPrefix("my ") { first = String(first.dropFirst(3)) }
            let words = low.split(separator: " ")
            guard (2...3).contains(words.count), Reach.personName.matches(low), words.first.map(String.init) == first.split(separator: " ").first.map(String.init)
            else { return nil }
            return .order(ComposeOrder(kind: order.kind, to: s, body: order.body))
        case .whoToCall:
            guard Reach.personName.matches(low), !HandsCompose.notAName.matches(low), !Soul.no.contains(low), !Soul.yes.contains(low) else {
                return Soul.no.contains(low) ? .declined : nil
            }
            return .order(ComposeOrder(kind: .call, to: s))
        case .sendHeld(let id, let name):
            if Soul.yes.contains(low) || Self.sendYes.contains(low) { return .sendHeld(id: id, name: name) }
            return Soul.no.contains(low) || low == "don't send it" || low == "dont send it" ? .declined : nil
        case .send(let to, let body):
            if Soul.yes.contains(low) || Self.sendYes.contains(low) { return .send(to: to, body: body) }
            return Soul.no.contains(low) || low == "don't send it" || low == "dont send it" ? .declined : nil
        case .ok(let ask):
            if Soul.yes.contains(low) || low == "go ahead" || low == "yes go ahead" { return .run(ask) }
            return Soul.no.contains(low) ? .declined : nil
        }
    }
}

// MARK: - AGENT.md and the care episode: the same doors as every other hand

public extension Reach {
    /// The AGENT.md tools an ask uses (AgentHands.tools' names): a call or a text is `compose`, a name is looked up
    /// in their contacts, Maps is `places`. Reading her own threads, pausing her, and the parked spot use none.
    static func tools(_ ask: ReachAsk) -> [String] {
        switch ask {
        case .call(let order, _): ["compose"] + (HandsCompose.number(order.to) == nil ? ["contacts.read"] : [])
        case .tell: ["compose", "contacts.read"]
        case .arrival: ["compose", "contacts.read", "places"]
        case .go(let target, _): target == "my car" ? [] : ["places"]
        case .around, .route, .near, .whereAmI: ["places"]
        case .callBack, .callFact, .read, .readNotChosen, .answerThat, .pause, .resume, .status, .park, .parked, .unpark: []
        }
    }

    enum Door: Sendable, Equatable {
        case run
        /// "Ask first": she asks, and their yes runs it (ReachDesk.Pending.ok).
        case ask(String)
        /// Off in AGENT.md.
        case refuse(String)
        /// A place lookup in a care episode is held, as every place lookup is (HandsVet.heldLine).
        case careHeld(String)
    }

    static func door(_ ask: ReachAsk, policy: AgentPolicy, careEpisode: Bool) -> Door {
        let used = tools(ask)
        if careEpisode, used.contains("places") { return .careHeld(HandsVet.heldLine) }
        let gates = used.map { AgentHands.gate(tool: $0, policy: policy) }
        if gates.contains(.refuse) { return .refuse(AgentPolicy.offReply) }
        if gates.contains(.ask) { return .ask(AgentHands.askLine) }
        return .run
    }

    /// A place's name from Maps as she says it: screened as HandsPlaces screens it, else the words they asked with.
    static func placeName(_ raw: String?, or asked: String) -> String { raw.flatMap(HandsPlaces.name) ?? asked }
    /// A text in their words, to go now (her-messages' own order type, as its reader makes it).
    static func sendNow(to: String, text: String) -> HerMessages.SendOrder { HerMessages.SendOrder(to: to, text: String(text.prefix(HandsCompose.maxBody)), due: nil) }
    static let noArrival = "I couldn't work out when you'd arrive."
    static let parkApprox = "Amika only gets your approximate location, so I can't pin the spot. Tell me where you parked in words and I'll keep that."
    static func sending(_ name: String) -> String { "Sending your reply to \(HandsCompose.shown(name))." }
    static let draftGone = "That reply is too old to send now. It's in Reply for Me if you want to write a new one."
}

/// Where they parked: kept on the iPhone only, and gone with Delete All.
public struct ParkedSpot: Codable, Sendable, Equatable {
    public var latitude: Double?
    public var longitude: Double?
    /// Their own words: "on level three row g".
    public var note: String?
    public var at: Date

    public init(latitude: Double? = nil, longitude: Double? = nil, note: String? = nil, at: Date) {
        (self.latitude, self.longitude, self.note, self.at) = (latitude, longitude, note, at)
    }

    /// A spot older than this is not offered as where the car is.
    public static let keeps: TimeInterval = 14 * 24 * 3600
}

public extension Reach {
    // MARK: her lines: calls

    static let notSent = "Okay, not sent."
    static let noCall = "Okay, no call."
    /// "call Rowan and tell them I'm late": the call prompt comes up, and the words are theirs to say.
    static func callAlso(_ line: String) -> String { cannotSpeakOnCalls + " " + line }
    /// A call or a route asked from the Watch: the Watch asks them there (WKApplication.openSystemURL, Maps).
    static let onWrist = "It's on your Watch: confirm there."
    static let wristOld = "Your Watch didn't take that. Try it from your iPhone."

    // MARK: her lines: messages

    static let onlyChosen = "I only see texts from the people you chose for Reply for Me."
    static func notChosen(_ said: String) -> String {
        "I can't see \(HandsCompose.shown(said))'s texts: I only get texts from the people you chose for Reply for Me. Messages has them."
    }
    static let nothingWaiting = "Nothing is waiting for an answer."
    static let paused = "Paused. I won't answer anyone until you say resume replies."
    static let resumed = "Back on. I'm answering the people you chose again."
    static let replyOff = "Reply for Me is off. Turn it on in Settings, Reply for Me."
    static let whereTo = "Where are you headed? Ask me how long to a place, then I can tell them when you'll be there."
    /// A text queued while the app is not in front (a Watch ask): the truth about when it goes.
    static func queuedForLater(_ name: String) -> String {
        "It's ready for \(HandsCompose.shown(name)), and goes when you open Amika on your iPhone: iOS runs the Send shortcut only then."
    }
    static func sheetOnPhone(_ name: String) -> String {
        "Open Amika on your iPhone and ask me again: your message to \(HandsCompose.shown(name)) needs your Send there."
    }

    /// What she reads of a thread never goes into her history: the words are another person's.
    static func readHistory(_ name: String?) -> String {
        name.map { "I read them the last text between them and \(HandsCompose.shown($0))." } ?? "I read them their newest texts from the people they chose."
    }

    private static func quoted(_ line: HerMessages.Line, now: Date) -> String {
        "\(HerMessages.ago(line.at, now: now)): \"\(HerMessages.shown(line.text).replacingOccurrences(of: "\"", with: "'"))\""
    }

    /// "What did Rowan say": their last text or two (after her last one), read to the person as it came.
    static func readLine(_ contact: HerMessages.Contact, thread: HerMessages.Conversation?, side: ReachAsk.Side, now: Date) -> HandsErrandResult {
        let name = HandsCompose.shown(contact.name)
        let lines = (thread?.lines ?? []).filter { $0.at <= now.addingTimeInterval(60) }
        switch side {
        case .her:
            guard let last = lines.last(where: { $0.from == .her }) else {
                return .answered("I haven't sent \(name) anything.", filed: "I told them I have sent \(name) nothing.")
            }
            return .answered("I told \(name), \(quoted(last, now: now)).", filed: readHistory(contact.name))
        case .them:
            var run: [HerMessages.Line] = []
            for line in lines.reversed() {
                if line.from == .them { run.insert(line, at: 0) } else if !run.isEmpty { break }
                if run.count == 2 { break }
            }
            guard !run.isEmpty else {
                return .answered("I have nothing from \(name). I only see what reaches me through Reply for Me.", filed: "I told them I have no text from \(name).")
            }
            let answered = lines.last.map { $0.from == .her } ?? false
            return .answered("\(name), " + run.map { quoted($0, now: now) }.joined(separator: "; then ") + "."
                             + (answered ? " I answered it." : ""), filed: readHistory(contact.name))
        }
    }

    /// "Any new messages": each chosen person's newest text from the last day, three at most.
    static func readAll(_ state: HerMessages.State, now: Date) -> HandsErrandResult {
        guard state.settings.enabled else { return .answered(replyOff) }
        let newest = state.settings.contacts.compactMap { c -> (String, HerMessages.Line)? in
            guard let last = state.threads[c.id]?.lines.last(where: { $0.from == .them && $0.at <= now.addingTimeInterval(60) }),
                  now.timeIntervalSince(last.at) <= 24 * 3600 else { return nil }
            return (HandsCompose.shown(c.name), last)
        }.sorted { $0.1.at > $1.1.at }.prefix(3)
        guard !newest.isEmpty else {
            return .answered("Nothing in the last day from the people you chose. I can't see anyone else's texts.",
                             filed: "I told them nothing came in the last day from the people they chose.")
        }
        return .answered(newest.map { "\($0.0), \(quoted($0.1, now: now))." }.joined(separator: " ") + " " + onlyChosen, filed: readHistory(nil))
    }

    /// "Answer that": the newest reply she holds. Hers to offer only when her-messages lets it be approved as it is
    /// (`HerMessages.offerable`: its guards, not loosened here); otherwise it waits for the person.
    enum HeldPick: Sendable, Equatable {
        case offer(id: String, name: String, line: String)
        case waiting(String)
        case none
    }

    static func held(_ state: HerMessages.State, now: Date) -> HeldPick {
        let live = state.held.filter { !$0.tooOld(at: now) || $0.draft == nil }.sorted { $0.at > $1.at }
        guard let newest = live.first else { return .none }
        let name = HandsCompose.shown(newest.contactName)
        let theirs = HerMessages.shown(newest.incoming).replacingOccurrences(of: "\"", with: "'")
        guard HerMessages.offerable(newest, now: now), newest.sender != nil, let draft = newest.draft else {
            // What worried her, or was never screened, is not read out by voice: the screen shows it (R-022).
            let quiet: Set<HerMessages.HoldReason> = [.worried, .afterCrisis, .draftFlagged, .unscreened, .notLooked, .tricky, .disguised]
            let read = quiet.isDisjoint(with: newest.reasons) && !theirs.isEmpty && !BrainSanitize.looksLikeOrders(newest.incoming, theirs)
                ? "\(name) wrote: \"\(theirs)\" " : "\(name)'s text is waiting. "
            return .waiting(read + "That one is yours to answer: it's in Reply for Me on your iPhone, and I send no reply for it on one word.")
        }
        return .offer(id: newest.id, name: newest.contactName,
                      line: "\(name) wrote: \"\(theirs)\" I'd answer: \"\(HerMessages.shown(draft).replacingOccurrences(of: "\"", with: "'"))\" Send it?")
    }
    static func heldHistory(_ name: String) -> String { "I read them \(HandsCompose.shown(name))'s waiting text and my reply, and asked whether to send it." }
    /// A yes to her draft with She Sends for Me off: the message sheet has it, and their Send sends it.
    static let heldInSheet = "It's in the message sheet; send it when you're happy with it."

    /// "Tell Rowan when I'll be there": the text she would send, with Maps' time, asked first.
    static func arrivalBody(place: String, seconds: Double) -> String {
        "I'll be at \(place) in about \(HandsPlaces.duration(seconds))."
    }
    static func arrivalAsk(to name: String, body: String) -> String { "I'd text \(HandsCompose.shown(name)): \"\(body)\" Send it?" }
    static func arrivalHistory(_ name: String) -> String { "I offered to text \(HandsCompose.shown(name)) when they will arrive, and asked first." }

    // MARK: her way in (the Shortcuts automation): the truth about whether it runs

    enum WayIn: String, Sendable { case off, paused, noOne, neverSeen, working, quiet }
    /// A text reached her within this long: it works. Longer: it may only be quiet, and she says she cannot tell.
    static let seenWithin: TimeInterval = 3 * 24 * 3600

    static func wayIn(_ ledger: HerMessages.Ledger, enabled: Bool, paused: Bool, chosen: Int, now: Date) -> WayIn {
        guard enabled else { return .off }
        if paused { return .paused }
        if chosen == 0 { return .noOne }
        guard let reached = [ledger.lastReached, ledger.lastAnswered].compactMap({ $0 }).max() else { return .neverSeen }
        return now.timeIntervalSince(reached) <= seenWithin ? .working : .quiet
    }

    /// The status row: what is known, and what to do when it is not known to work. An app cannot ask iOS whether a
    /// Shortcuts automation exists or ran; all she has is when a text last reached her.
    static func wayInLine(_ ledger: HerMessages.Ledger, enabled: Bool, paused: Bool, chosen: Int, now: Date) -> String {
        let reached = [ledger.lastReached, ledger.lastAnswered].compactMap { $0 }.max()
        switch wayIn(ledger, enabled: enabled, paused: paused, chosen: chosen, now: now) {
        case .off: return "Off. Turn on Reply for Me to begin."
        case .paused: return "Paused. She is not answering anyone."
        case .noOne: return "On, but no one is chosen yet. Add a person she may answer."
        case .neverSeen: return "Not seen working yet: no text has reached her. Finish the Shortcuts steps, then have someone you chose text you."
        case .working:
            let answered = ledger.lastAnswered.map { " She last answered \(HerMessages.ago($0, now: now))." } ?? " No reply sent yet."
            return "Working: a text reached her \(HerMessages.ago(reached ?? now, now: now))." + answered
        case .quiet:
            return "Can't tell: no text has reached her since \(HerMessages.ago(reached ?? now, now: now)). That is normal if none of the people you chose wrote. "
                + "If one did, open Shortcuts, Automation, and check the Message automation is there and set to Run Immediately."
        }
    }

    /// "Test With a Real Text": an app cannot fire the Messages automation, so the test is the real thing, watched.
    /// They ask one of the people they chose to text them; the row turns to "It works" when that text reaches her.
    enum WayInTest: Sendable, Equatable {
        case waiting(minutesLeft: Int)
        case worked
        case nothing
    }
    static let testFor: TimeInterval = 10 * 60
    static func wayInTest(started: Date, reached: Date?, now: Date) -> WayInTest {
        if let reached, reached >= started { return .worked }
        let left = testFor - now.timeIntervalSince(started)
        return left > 0 ? .waiting(minutesLeft: max(1, Int((left / 60).rounded(.up)))) : .nothing
    }
    static func wayInTestLine(_ test: WayInTest, name: String?) -> String {
        let who = name.map { HandsCompose.shown($0) } ?? "someone you chose"
        switch test {
        case .waiting(let minutes): return "Waiting for a text from \(who): ask them to text you now. \(minutes) min left."
        case .worked: return "It works: a text reached her just now."
        case .nothing:
            return "No text reached her. If \(who) did text you: open Shortcuts, Automation, and check there is a Message automation with them as "
                + "Sender, set to Run Immediately, whose first action is Reply for Me (Amika)."
        }
    }
    /// The text the test offers to send them (their own Send, in the message sheet).
    static let testAsk = "Can you text me back when you see this? I'm testing something."

    // MARK: her lines: places

    static let noThere = "Where to? Tell me the place and I'll open Maps with the way there."
    static func opened(_ place: String, _ mode: ReachAsk.Mode) -> String {
        "Maps has the way to \(place)\(mode == .walk ? " on foot" : mode == .transit ? " by transit" : "")."
    }
    static let mapsDidNotOpen = "Maps didn't open."
    static func noAnchor(_ which: String) -> String {
        "I don't know where \(which) is yet. Set it in Settings, Places, and I can time the way there."
    }
    static func routeLine(to place: String, seconds: Double?, mode: ReachAsk.Mode) -> String {
        guard let seconds, seconds.isFinite, seconds > 0 else {
            return mode == .transit ? "Maps gave me no transit time to \(place)." : "I couldn't work out a route to \(place)."
        }
        let how = mode == .walk ? "on foot" : mode == .transit ? "by transit" : "by car"
        return "About \(HandsPlaces.duration(seconds)) \(how) to \(place)."
    }
    /// "What's around here": the nearest few, of any kind, by name and distance (names screened as HandsPlaces' are).
    static func aroundLine(_ found: [PlaceFound], metric: Bool) -> String {
        let shown = found.filter { $0.meters.isFinite && $0.meters >= 0 && $0.meters <= 2000 }.sorted { $0.meters < $1.meters }
            .compactMap { p in HandsPlaces.name(p.name).map { "\($0), \(HandsPlaces.distance(p.meters, metric: metric))" } }.prefix(5)
        guard !shown.isEmpty else { return "Maps shows nothing close by." }
        return "Around you: " + shown.joined(separator: "; ") + "."
    }

    static let parkNeedsWords = "I can't get your location just now. Tell me where you parked in words and I'll keep that."
    static let noSpot = "I haven't saved where you parked. Next time, say: remember where I parked."
    static let spotForgotten = "Okay, I've forgotten where you parked."
    static func parkSaved(_ spot: ParkedSpot) -> String {
        let note = spot.note.map { ": \($0)" } ?? ""
        return spot.latitude == nil ? "Saved your words\(note). I couldn't get the spot on the map." : "Saved where you parked\(note)."
    }
    static func parkedLine(_ spot: ParkedSpot?, meters: Double?, now: Date, metric: Bool) -> String {
        guard let spot, now.timeIntervalSince(spot.at) <= ParkedSpot.keeps else { return noSpot }
        var line = "You parked \(HerMessages.ago(spot.at, now: now))"
        if let note = spot.note, !note.isEmpty { line += ", \(note)" }
        if spot.latitude != nil, let meters, meters.isFinite, meters >= 0 { line += ", about \(HandsPlaces.distance(meters, metric: metric)) from here" }
        return line + (spot.latitude != nil ? ". Say take me to my car and I'll open Maps." : ".")
    }
}

// MARK: - After a call

/// What an app may know of a call (docs/KNOWN_ISSUES.md, "Calls"): CallKit's CXCallObserver says that a call exists,
/// whether it is outgoing, has connected, is on hold, has ended. Never who. From that: one offer after a call they
/// were on for a while (a note or a reminder), one after an incoming call that ended unanswered (a text back, to
/// someone they name). Each goes through the proactive gate (the day's budget, a care episode, quiet hours).
public enum CallAfter {
    public enum Offer: String, Sendable { case note, textBack }

    /// One call, as the observer's changes add up.
    public struct Seen: Sendable, Equatable {
        public var outgoing: Bool
        public var connectedAt: Date?
        public var firstSeen: Date
    }

    /// The calls now alive, by CallKit's id. A value type: the iPhone's glue holds one.
    public struct Log: Sendable, Equatable {
        public private(set) var calls: [String: Seen] = [:]
        public private(set) var lastOffer: Date?
        public init() {}

        /// One change from CXCallObserverDelegate. The offer for a call that just ended, or nil.
        public mutating func changed(id: String, outgoing: Bool, connected: Bool, ended: Bool, at now: Date) -> Offer? {
            var seen = calls[id] ?? Seen(outgoing: outgoing, connectedAt: nil, firstSeen: now)
            if connected, seen.connectedAt == nil { seen.connectedAt = now }
            guard ended else {
                calls[id] = seen
                // calls that never end here (a missed change) are not kept for ever
                calls = calls.filter { now.timeIntervalSince($0.value.firstSeen) < 6 * 3600 }
                return nil
            }
            guard calls.removeValue(forKey: id) != nil else { return nil }  // an end with no start seen, or said twice
            let offer: Offer?
            if let since = seen.connectedAt { offer = now.timeIntervalSince(since) >= minTalk ? .note : nil }
            else { offer = seen.outgoing ? nil : .textBack }
            guard let offer, lastOffer.map({ now.timeIntervalSince($0) >= spacing }) ?? true else { return nil }
            lastOffer = now
            return offer
        }
    }

    /// A call shorter than this leaves nothing to note.
    public static let minTalk: TimeInterval = 60
    /// At most one offer in this long, whatever the day's budget has left.
    public static let spacing: TimeInterval = 30 * 60

    /// Her words: no caller is named, for none is known.
    public static func line(_ offer: Offer) -> String {
        switch offer {
        case .note: "Your call ended. Want me to keep a note or set a reminder from it? Tell me what."
        case .textBack: "A call ended unanswered. I can't see who it was. If you want to text them back, tell me who and what to say."
        }
    }
    public static let title = "Amika"
    public static let idPrefix = "amika.reach.afterCall."
    public static func id(_ call: String) -> String { idPrefix + call }
    public static let topic = "reach-after-call"
}
