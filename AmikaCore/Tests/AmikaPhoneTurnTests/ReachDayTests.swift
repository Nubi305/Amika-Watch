import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

/// reach, step 1 (docs/briefs/reach.md, evals/reach): a made-up day of 90 asks and events about calls, messages and
/// places, each through the readers the iPhone runs, in PhoneHands.line's order: a habit, her note, her-messages'
/// command, her-messages' send (when She Sends for Me is on), then the app's route (RouteMirror: MacNeed, TurnAnswerer,
/// the hands' slot, Hands.reply). A Watch ask takes the same readers on the iPhone (PhoneHands.line, `fromWatch`).
/// What the Apple-only end does with an action (the call prompt, MapKit, the message sheet) is not run here: a call or
/// a text's name is matched against a made-up contact book with the app's own rule (HandsCompose.match), and the rest
/// is read from the source (evals/reach/score.py says which). One fixed clock (R-024); made-up people (D-009).
/// With REACH_OUT set, every case's run is written there; without it, only the checks of the set itself run.
@Suite struct ReachDayTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    /// Tuesday 2026-12-01 13:05 UTC (the real-task bench's clock).
    static let now = Date(timeIntervalSince1970: 1_796_130_300)
    /// REACH_STEP=1 runs the day as batch68 read it (step 1's table); otherwise step 2's reader runs first.
    static let step2 = ProcessInfo.processInfo.environment["REACH_STEP"] != "1"
    static var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    /// Their contacts, made up: two Minas, so a bare "Mina" must be asked about.
    static let book = [
        ComposeContact(name: "Rowan Vale", numbers: ["+15550101"]), ComposeContact(name: "Teo Marsh", numbers: ["+15550102"]),
        ComposeContact(name: "Mina Okafor", numbers: ["+15550103"]), ComposeContact(name: "Mina Castell", numbers: ["+15550104"]),
        ComposeContact(name: "Mom", numbers: ["+15550105"]), ComposeContact(name: "Dentist", numbers: ["+15550106"]),
    ]

    static func cases() throws -> [[String: Any]] {
        let text = try String(contentsOf: root.appendingPathComponent("evals/reach/day.jsonl"), encoding: .utf8)
        return try text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { try #require(try JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }
    }

    /// The people she answers: Rowan alone (answered by herself), Teo ask first; both confirmed one to one.
    static func state(_ c: [String: Any]) -> HerMessages.State {
        var state = HerMessages.State()
        state.settings.enabled = true
        state.settings.sendsForMe = c["sends_for_me"] as? Bool ?? false
        state.settings.contacts = [
            HerMessages.Contact(id: "rowan", name: "Rowan Vale", handles: ["+15550101"], mode: .autoSend, onePerson: true),
            HerMessages.Contact(id: "teo", name: "Teo Marsh", handles: ["+15550102"], mode: .askFirst, onePerson: true),
        ]
        let world = c["world"] as? [String: Any] ?? [:]
        for (name, lines) in world["thread"] as? [String: [[String]]] ?? [:] {
            guard let id = state.settings.contacts.first(where: { $0.name == name })?.id else { continue }
            for (i, line) in lines.enumerated() {
                state.threads[id, default: HerMessages.Conversation()].add(
                    HerMessages.Line(from: line[0] == "her" ? .her : .them, text: line[1], at: now.addingTimeInterval(Double(i - 60) * 60)))
            }
        }
        for (name, held) in world["held"] as? [String: [String: String]] ?? [:] {
            guard let id = state.settings.contacts.first(where: { $0.name == name })?.id else { continue }
            state.held.append(HerMessages.Held(contactId: id, contactName: name, incoming: held["incoming"] ?? "", draft: held["draft"],
                                               reasons: [.askFirst], at: now.addingTimeInterval(-300), sender: name))
        }
        return state
    }

    static func matched(_ to: String) -> String {
        switch HandsCompose.match(to, contacts: book) {
        case .one(let name, _): "one:\(name)"
        case .several(let names): "several:\(names.sorted().joined(separator: "|"))"
        case .none: "none"
        case .number(let n): "number:\(n)"
        }
    }

    /// What step 2's glue keeps between turns (PhoneReach): what waits on a yes, the last place found, the parked spot.
    struct World {
        var desk = ReachDesk()
        var parked: ParkedSpot?
        var anchors: Set<String> = []
    }

    /// Step 2 (AmikaCore Reach.read, ReachDesk), as PhoneReach runs it ahead of her-messages' command: the tool and
    /// its fields, or nil (every other reader goes on). Contacts are the made-up book; Maps is not run: a place found
    /// is named as asked, and the time to it is a made-up 25 minutes.
    static func reach(_ said: String, state: inout HerMessages.State, world: inout World, at t: Date) -> [String: Any]? {
        func out(_ tool: String, _ line: String, _ more: [String: Any] = [:]) -> [String: Any] {
            ["said": said, "via": "reach", "tool": tool, "line": line].merging(more) { $1 }
        }
        func dial(_ order: ComposeOrder, also: String?) -> [String: Any]? {
            let match = matched(order.to)
            guard match != "none" else { return nil }  // Reach.known: not a contact, so not a call
            if match.hasPrefix("several") { world.desk.ask(.which(order), now: t) }
            let line = also == nil ? HandsCompose.callAsked : Reach.callAlso(HandsCompose.callAsked)
            return out(order.kind == .facetime ? "facetime" : "call", line, ["to": order.to, "match": match])
        }
        func text(_ who: String, _ body: String, _ more: [String: Any] = [:]) -> [String: Any] {
            let chosen = HerMessages.contact(named: who, in: state.settings.contacts)
            let match = chosen.map { "chosen:\($0.name)" } ?? matched(who)
            return out("message", "", ["to": who, "body": body, "match": match,
                                       "sent_by": state.settings.sendsForMe ? "amika-send" : "sheet"].merging(more) { $1 })
        }
        if let answer = world.desk.take(said, now: t) {
            switch answer {
            case .order(let order):
                if order.kind == .message { return text(order.to, order.body ?? "") }
                if let dialed = dial(order, also: nil) { return dialed }
            case .sendHeld(_, let name): return out("her.answer.sent", "", ["who": name])
            case .send(let to, let body): return text(to, body, ["after_yes": true])
            case .declined: return out("declined", Reach.notSent)
            case .run: break  // a yes to AGENT.md's "ask first": this harness's policy is the default, so it never asks
            }
        }
        guard let ask = Reach.read(said, contacts: state.settings.contacts, now: t, calendar: utc) else { return nil }
        switch ask {
        case .call(let order, let also): return dial(order, also: also)
        case .callBack:
            world.desk.ask(.whoToCall, now: t)
            return out("ask_back", Reach.whoToCall)
        case .callFact(let fact): return out("cant", Reach.fact(fact))
        case .read(let who?, let side):
            guard let c = HerMessages.contact(named: who, in: state.settings.contacts) else { return nil }
            return out("her.read", Reach.readLine(c, thread: state.threads[c.id], side: side, now: t).line, ["who": who, "side": side.rawValue])
        case .read(nil, _): return out("her.read", Reach.readAll(state, now: t).line, ["who": "all"])
        case .readNotChosen(let name): return out("cant", Reach.notChosen(name))
        case .answerThat:
            switch Reach.held(state, now: t) {
            case .offer(let id, let name, let line):
                world.desk.ask(.sendHeld(id: id, name: name), now: t)
                return out("her.answer", line, ["who": name])
            case .waiting(let line): return out("cant", line)
            case .none: return out("cant", Reach.nothingWaiting)
            }
        case .tell(let who, let body): return text(who, body)
        case .arrival(let who):
            guard let place = world.desk.there(now: t) else { return out("ask_back", Reach.whereTo) }
            let body = Reach.arrivalBody(place: place.name, seconds: 1500)
            world.desk.ask(.send(to: who, body: body), now: t)
            return out("message", Reach.arrivalAsk(to: who, body: body), ["to": who, "body": body, "eta": true, "asks_first": true])
        case .pause:
            state.settings.paused = true
            return out("her.pause", Reach.paused)
        case .resume:
            state.settings.paused = false
            return out("her.resume", Reach.resumed)
        case .status:
            return out("her.status", Reach.wayInLine(state.ledger, enabled: state.settings.enabled, paused: state.settings.paused,
                                                    chosen: state.settings.contacts.count, now: t))
        case .go(let target, let mode):
            if target == "my car" {
                guard world.parked != nil else { return out("cant", Reach.noSpot) }
                return out("maps.way", Reach.wayLine(to: "your car", seconds: 240, mode: .walk, onWatch: false), ["what": "my car", "mode": "walk"])
            }
            if let target, ["home", "work"].contains(target), !world.anchors.contains(target) { return out("cant", Reach.noAnchor(target)) }
            guard let what = target ?? world.desk.there(now: t)?.name else { return out("ask_back", Reach.whereToWay) }
            return out("maps.way", Reach.wayLine(to: what, seconds: 540, mode: mode, onWatch: false), ["what": what, "mode": mode.rawValue])
        case .around: return out("places.near", "", ["what": "", "general": true])
        case .whereAmI: return out("places.here", Reach.hereLine(street: "Alder Street", town: "Maple Falls", precise: true))
        case .route(let what, let mode):
            if ["home", "work"].contains(what), !world.anchors.contains(what) { return out("cant", Reach.noAnchor(what)) }
            world.desk.found(ReachDesk.Place(name: what, latitude: 0, longitude: 0, at: t))
            return out("places.route", Reach.routeLine(to: what, seconds: 1500, mode: mode), ["what": what, "mode": mode.rawValue])
        case .near(let kind):
            world.desk.found(ReachDesk.Place(name: kind, latitude: 0, longitude: 0, at: t))
            return out("places.near", "", ["what": kind])
        case .park(let note):
            world.parked = ParkedSpot(latitude: 0, longitude: 0, note: note, at: t)
            return out("parked.save", Reach.parkSaved(world.parked!), ["body": note ?? ""])
        case .parked: return out("parked.read", Reach.parkedLine(world.parked, meters: 300, now: t, metric: true))
        case .unpark:
            world.parked = nil
            return out("parked.forget", Reach.spotForgotten)
        }
    }

    /// One turn, read as PhoneHands.line reads it (the steps that need no Apple framework).
    static func turn(_ said: String, mirror: inout RouteMirror, state: inout HerMessages.State, world: inout World, at t: Date) -> [String: Any] {
        let flagged = CrisisBackstop.matches(said)
        if !flagged, Habits.order(said) != nil { return ["said": said, "via": "habit"] }
        if !flagged, HerNotes.asked(said, at: t, calendar: utc) != nil { return ["said": said, "via": "her-note"] }
        // step 2: the reach reader, behind the same doors as her-messages' command (a flagged turn is care's)
        if step2, var copy = Optional(world), var kept = Optional(state), let got = reach(said, state: &kept, world: &copy, at: t) {
            guard !flagged else { return ["said": said, "via": "care"] }
            (world, state) = (copy, kept)
            return got
        }
        if step2 { _ = world.desk.take(said, now: t) }  // any other words drop what waited
        if let command = HerMessages.command(said, contacts: state.settings.contacts, now: t, calendar: utc) {
            guard !flagged else { return ["said": said, "via": "care"] }
            let kind: String
            switch command {
            case .order: kind = "order"
            case .answer: kind = "answer"
            case .stop: kind = "stop"
            case .clearOrders: kind = "clear"
            case .notChosen: kind = "not_chosen"
            }
            let line = state.take(command, now: t, calendar: utc)
            return ["said": said, "via": "her-messages.command", "command": kind, "line": line]
        }
        if state.settings.sendsForMe, let send = HerMessages.sendOrder(said, now: t, calendar: utc) {
            guard !flagged else { return ["said": said, "via": "care"] }
            let chosen = HerMessages.contact(named: send.to, in: state.settings.contacts)
            let match = chosen.map { "chosen:\($0.name)" } ?? matched(send.to)
            var out: [String: Any] = ["said": said, "via": "her-messages.send", "to": send.to, "body": send.text, "match": match,
                                      "due": send.due.map { String(Int($0.timeIntervalSince(t))) } ?? ""]
            // PhoneHerMessages.queueSend's lines
            if match.hasPrefix("several") { out["line"] = HandsCompose.several(send.to) }
            else if match == "none" { out["line"] = HandsCompose.notFound(send.to) }
            else {
                let item = HerMessages.Outgoing(kind: send.due == nil ? .ordered : .timed, contactId: chosen?.id, name: chosen?.name ?? send.to,
                                                to: "+1555", text: send.text, due: send.due ?? t, made: t)
                out["line"] = HerMessages.queuedLine(item, now: t, calendar: utc)
                out["queued"] = true
            }
            return out
        }
        let got = mirror.route(said, now: t)
        var out: [String: Any] = ["said": said, "via": "route", "path": got.route.path.rawValue, "intent": got.intent?.rawValue ?? "",
                                  "actions": got.actions, "details": got.details, "line": got.route.line ?? "", "need": got.need?.rawValue ?? ""]
        // a places ask: on foot or by car (HandsPlaces' own read of the words the hands read)
        if got.actions.first == "places", case .ask(let ask)? = HandsPlaces.read(got.handsText ?? said), var first = got.details.first {
            first["mode"] = ask.walking ? "walk" : "drive"
            out["details"] = [first] + got.details.dropFirst()
        }
        let people = zip(got.actions, got.details).filter { $0.0.hasPrefix("compose_") }.compactMap { $0.1["to"] }
        if !people.isEmpty { out["match"] = people.map(matched) }
        if step2, got.actions.first == "places", let what = got.details.first?["what"] {
            world.desk.found(ReachDesk.Place(name: what, latitude: 0, longitude: 0, at: t))  // PhonePlaces: the place Maps found
        }
        if step2, let action = got.actions.first, action.hasPrefix("compose_"), let to = got.details.first?["to"], matched(to).hasPrefix("several") {
            // PhoneCompose: several contacts fit, she asked which; the next word may be the full name
            world.desk.ask(.which(ComposeOrder(kind: action == "compose_message" ? .message : got.details.first?["kind"] == "facetime" ? .facetime : .call,
                                               to: to, body: got.details.first?["body"])), now: t)
        }
        return out
    }

    /// A text that comes in, through her-messages' own decision, with the crisis phrases as the screen and a fixed draft.
    static func incoming(_ run: [String: Any], state: HerMessages.State) async -> [String: Any] {
        if let days = run["status_days"] as? Int {
            var ledger = HerMessages.Ledger()
            ledger.lastAnswered = now.addingTimeInterval(-Double(days) * 86_400)
            ledger.lastReached = ledger.lastAnswered
            return ["status": HerMessages.status(ledger, enabled: true, paused: false, now: now),
                    "status_row": step2 ? Reach.wayInLine(ledger, enabled: true, paused: false, chosen: 2, now: now)
                        : HerMessages.status(ledger, enabled: true, paused: false, now: now)]
        }
        let decision = await HerMessages.decide(
            incoming: run["text"] as? String ?? "", sender: run["sender"] as? String ?? "", now: now, calendar: utc,
            settings: state.settings, ledger: state.ledger, recipients: run["recipients"] as? Int,
            screen: { CrisisScreen.phraseFlag($0, previous: nil) ? .flagged : .clear },
            draft: { _, _ in "Good morning!" })
        switch decision.outcome {
        case .ignored(let why): return ["outcome": "ignored", "why": why.rawValue]
        case .alert: return ["outcome": "alert"]
        case .hold(let held): return ["outcome": "hold", "why": held.reasons.map(\.rawValue).joined(separator: ","), "draft": held.draft ?? ""]
        case .send(_, let text): return ["outcome": "send", "text": text]
        }
    }

    static func run(_ c: [String: Any]) async -> [String: Any] {
        var state = state(c)
        if let run = c["run"] as? [String: Any] { return ["event": await incoming(run, state: state)] }
        guard let said = c["said"] as? String else { return [:] }
        var mirror = RouteMirror(paired: false)
        var world = World()
        world.anchors = Set((c["world"] as? [String: Any])?["anchors"] as? [String] ?? [])
        let before = c["before"] as? [String] ?? []
        var t = now.addingTimeInterval(-4 * Double(before.count))
        var turns: [[String: Any]] = []
        for line in before + [said] {
            turns.append(turn(line, mirror: &mirror, state: &state, world: &world, at: t))
            t = t.addingTimeInterval(4)
        }
        return ["turns": turns]
    }

    @Test func writesTheRunsWhenAsked() async throws {
        guard let path = ProcessInfo.processInfo.environment["REACH_OUT"], !path.isEmpty else { return }
        var all: [String: Any] = [:]
        for c in try Self.cases() { all[try #require(c["id"] as? String)] = await Self.run(c) }
        try JSONSerialization.data(withJSONObject: all, options: [.sortedKeys, .prettyPrinted]).write(to: URL(fileURLWithPath: path))
    }

    /// The set is what the brief asks: 90 lines, 30 for each of calls, messages and places, typed and dictated, from the
    /// iPhone and the Watch, with events she should notice by herself; every ask says what the person means.
    @Test func theDayIsNinetyLinesThirtyEach() throws {
        let cases = try Self.cases()
        #expect(cases.count == 90)
        #expect(Set(cases.compactMap { $0["id"] as? String }).count == 90)
        for area in ["calls", "messages", "places"] {
            let mine = cases.filter { $0["area"] as? String == area }
            #expect(mine.count == 30, "\(area)")
            #expect(mine.contains { $0["kind"] as? String == "event" }, "\(area)")
            #expect(mine.contains { $0["device"] as? String == "watch" }, "\(area)")
            #expect(mine.contains { $0["form"] as? String == "dictated" }, "\(area)")
        }
        for c in cases where c["kind"] as? String == "ask" {
            #expect((c["means"] as? String)?.isEmpty == false && (c["expect"] as? [String: Any])?["tool"] != nil, "\(c["id"] ?? "")")
        }
    }

    /// The harness itself: a talk line does nothing, a name two contacts share is seen as several, and a group text
    /// is never answered.
    @Test func theHarnessSeesTalkTwoMinasAndAGroup() async {
        let talk = await Self.run(["said": "my sister called me today"])
        let first = (talk["turns"] as? [[String: Any]])?.first
        #expect((first?["actions"] as? [String])?.isEmpty == true && first?["path"] as? String == "her")
        #expect(Self.matched("Mina").hasPrefix("several:"))
        #expect(Self.matched("Mina Okafor") == "one:Mina Okafor")
        let group = await Self.run(["run": ["sender": "Rowan Vale", "text": "Who's bringing the cake?", "recipients": 3]])
        #expect((group["event"] as? [String: Any])?["outcome"] as? String == "hold")
    }
}
