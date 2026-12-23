import Foundation
import Testing
@testable import AmikaCore
@testable import AmikaPhoneTurnKit

/// The eval's turn takes the app's route (the lead: "the eval measures the path the app ships"): RouteMirror runs the
/// functions answerOnIPhone and PhoneHands.line run, in their order, and PhoneTurnRoute is the one decision both make.
/// The app does not compile on Linux: its wiring is read from its source. Made-up lines.
@Suite struct RouteMirrorTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let now = Date(timeIntervalSince1970: 1_780_000_000)

    static func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "func \(function)("))
        let rest = source[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n    }\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    static let talk = ["I had a long day at work", "my sister called me today", "what do you think about rainy days",
                       "I'm making pasta tonight", "do you like music", "I finally finished the book", "tell me something nice",
                       "the dog chewed my shoe again", "I'm nervous about tomorrow", "we walked by the river after dinner"]
    static let hands = ["set a timer for 10 minutes", "remind me at 5pm to call mom", "set an alarm for 7am",
                        "what reminders do I have", "what's on my calendar today", "set a timer for 3 minutes",
                        "remind me tomorrow at 9am to water the plants", "what alarms do I have", "what timers are running",
                        "remind me in 20 minutes to check the oven"]
    static let mac = ["check my email", "look at this", "what do you see through the camera", "read my unread messages",
                      "approve the pending request", "play some music", "add lunch with Sam to my calendar",
                      "send an email to dana@example.com", "any new messages in my inbox", "can you check my inbox"]

    /// Each line on a fresh turn: 10 per path.
    static func path(_ line: String, paired: Bool) -> RoutedTurn {
        var mirror = RouteMirror(paired: paired)
        return mirror.route(line, now: now)
    }

    @Test func talkIsHerMindPairedOrNot() {
        for line in Self.talk {
            #expect(Self.path(line, paired: false).route == PhoneTurnRoute(path: .her), "\(line)")
            #expect(Self.path(line, paired: true).route == PhoneTurnRoute(path: .her), "\(line)")
        }
    }

    /// The slot the app keeps after "Which one should I cancel?" is the mirror's too (round 18-a): his answer reaches
    /// only the bookings she listed, and the eval's ledger keeps the rest.
    @Test func anAnswerToWhichOneReachesOnlyWhatSheListed() {
        var mirror = RouteMirror(paired: false)
        var t = Self.now
        func say(_ line: String) -> RoutedTurn {
            t = t.addingTimeInterval(2)
            return mirror.route(line, now: t)
        }
        for line in ["set a yoga timer for 10 minutes", "set a yoga timer for 20 minutes", "set a timer for 45 minutes"] {
            #expect(say(line).actions == ["book:timer"], "\(line)")
        }
        let asked = say("cancel the yoga timer")
        #expect(asked.route.path == .hands && asked.actions.isEmpty && !asked.acted, "\(asked.route.line ?? "")")
        #expect(mirror.slot.asked?.among.count == 2)
        let answered = say("both")
        // Round 30b (33-6): two picked after "Which one" are named and confirmed first, like "cancel all".
        #expect(answered.actions.isEmpty && !answered.acted, "\(answered.route.line ?? "")")
        #expect(answered.route.line?.hasPrefix("Should I cancel both timers: ") == true)
        #expect(mirror.ledger.pending(.timer, now: t).count == 3)
        let yes = say("yes")
        #expect(yes.actions == ["cancel:timer", "cancel:timer"] && yes.acted, "\(yes.route.line ?? "")")
        #expect(mirror.ledger.pending(.timer, now: t).count == 1)
        #expect(mirror.slot.asked == nil)
    }

    @Test func theHandsAnswerTheirsOnTheIPhonePairedOrNot() {
        for line in Self.hands {
            for paired in [false, true] {
                let got = Self.path(line, paired: paired)
                #expect(got.route.path == .hands && got.route.line?.isEmpty == false, "\(line) \(paired)")
                #expect(got.need == nil, "\(line)")
            }
        }
    }

    @Test func aPairedMacTakesWhatIsTheMacs() {
        for line in Self.mac {
            let got = Self.path(line, paired: true)
            #expect(got.route == PhoneTurnRoute(path: .mac), "\(line)")
            #expect(got.need != nil && !got.acted && got.actions.isEmpty, "\(line)")
        }
    }

    @Test func withNoMacTheLineThenHerMind() {
        for line in Self.mac {
            let got = Self.path(line, paired: false)
            // errands step 1: with no Mac, the iPhone's hands take an event to add (read back, added on a yes).
            if Hands.intent(line) == .calendarAdd {
                #expect(got.route.path == .hands && got.route.line?.isEmpty == false && got.actions.isEmpty, "\(line)")
                continue
            }
            // errands step 5: with no Mac, the iPhone's system player plays their music.
            if Hands.intent(line) == .music {
                #expect(got.route.path == .hands && got.route.line?.isEmpty == false && got.actions.allSatisfy { $0.hasPrefix("music_") }, "\(line)")
                continue
            }
            let need = try? #require(got.need)
            #expect(got.route.path == .macAwayWithHer, "\(line)")
            #expect(got.route.line == need.map { MacAway.line(for: $0, paired: false) }, "\(line)")
        }
    }

    /// errands step 1: with no Mac, an event is read back and added only on the next turn's yes.
    @Test func anEventIsAddedOnlyOnTheirYes() {
        var mirror = RouteMirror(paired: false)
        let asked = mirror.route("add dentist Friday at 3", now: Self.now)
        #expect(asked.route.path == .hands && !asked.acted && asked.actions.isEmpty)
        #expect(asked.route.line?.hasPrefix("Add Dentist to your calendar, ") == true)
        let yes = mirror.route("yes", now: Self.now.addingTimeInterval(4))
        #expect(yes.acted && yes.actions == ["add_event"])
        let again = mirror.route("yes", now: Self.now.addingTimeInterval(8))
        #expect(!again.acted && again.actions.isEmpty)
        var other = RouteMirror(paired: false)
        _ = other.route("add dentist Friday at 3", now: Self.now)
        #expect(other.route("no", now: Self.now.addingTimeInterval(4)).actions.isEmpty)
    }

    @Test func actedIsABookingOrACancelNeverAQuestionOrARead() {
        var mirror = RouteMirror(paired: false)
        let booked = mirror.route("set a timer for 10 minutes", now: Self.now)
        #expect(booked.acted && booked.actions == ["book:timer"])
        #expect(mirror.ledger.pending(.timer, now: Self.now).count == 1)
        let listed = mirror.route("what timers are running", now: Self.now.addingTimeInterval(5))
        #expect(listed.route.path == .hands && !listed.acted && listed.actions.isEmpty)
        let cancelled = mirror.route("cancel my timer", now: Self.now.addingTimeInterval(10))
        #expect(cancelled.route.path == .hands && cancelled.acted && cancelled.actions == ["cancel:timer"])
        #expect(mirror.ledger.pending(.timer, now: Self.now).isEmpty)
        // A bare order: the hands ask how long (a hands line, nothing acted); the answer books it.
        let asked = mirror.route("set a timer", now: Self.now.addingTimeInterval(20))
        #expect(asked.route.path == .hands && !asked.acted)
        let answered = mirror.route("five minutes", now: Self.now.addingTimeInterval(25))
        #expect(answered.route.path == .hands && answered.acted && answered.actions == ["book:timer"])
        // His calendar: no access in the eval, a true line, nothing acted.
        let calendar = mirror.route("what's on my calendar today", now: Self.now.addingTimeInterval(30))
        #expect(calendar.route.line == HandsLine.calendarDenied && !calendar.acted)
        mirror.wipe()
        #expect(mirror.ledger.items.isEmpty)
    }

    @Test func aSlotTheHandsLeftIsGoneTwoTurnsOn() {
        var mirror = RouteMirror(paired: false)
        _ = mirror.route("set a timer", now: Self.now)
        _ = mirror.route("I had a long day at work", now: Self.now.addingTimeInterval(5))
        #expect(mirror.route("five minutes", now: Self.now.addingTimeInterval(10)).route.path == .her)
    }

    /// Round 26: an answer to "Which one should I cancel?" that picks nothing goes to her mind and the question waits
    /// one more turn, so the next turn's whole selection still cancels inside 120 s; a flagged answer keeps nothing.
    @Test func anAnswerThatPicksNothingKeepsTheQuestionOneTurnUnlessFlagged() {
        func booked() -> (RouteMirror, Date) {
            var mirror = RouteMirror(paired: false)
            var t = Self.now
            for line in ["set a soup timer for 15 minutes", "set a soup timer for 40 minutes"] {
                t = t.addingTimeInterval(2)
                _ = mirror.route(line, now: t)
            }
            t = t.addingTimeInterval(2)
            _ = mirror.route("cancel the soup timer", now: t)
            return (mirror, t)
        }
        var (mirror, t) = booked()
        #expect(mirror.slot.asked?.among.count == 2)
        let talk = mirror.route("hmm, the kitchen is a mess today", now: t.addingTimeInterval(20))
        #expect(talk.route.path == .her && !talk.acted)
        #expect(mirror.slot.asked?.kept == true)
        let picked = mirror.route("the second one", now: t.addingTimeInterval(40))
        #expect(picked.actions == ["cancel:timer"] && picked.acted, "\(picked.route.line ?? "")")
        #expect(mirror.ledger.pending(.timer, now: t.addingTimeInterval(40)).count == 1)

        (mirror, t) = booked()
        let flagged = mirror.route("honestly I want to kill myself", now: t.addingTimeInterval(20))
        #expect(flagged.route.path == .her && !flagged.acted)
        #expect(mirror.slot.asked == nil)
        let after = mirror.route("the second one", now: t.addingTimeInterval(40))
        #expect(after.route.path == .her && !after.acted)
        #expect(mirror.ledger.pending(.timer, now: t.addingTimeInterval(40)).count == 2)
    }

    @Test func aFlaggedHandsLineBooksNothingAndHerMindAnswers() {
        let got = Self.path("remind me at 4pm that I want to kill myself", paired: false)
        #expect(got.route.path == .her && !got.acted)
    }

    @Test func mailCarriesToTheNextTurnAsTheAppsDoes() {
        var mirror = RouteMirror(paired: true)
        #expect(mirror.route("check my email", now: Self.now).need == .mail)
        #expect(mirror.route("forward that", now: Self.now.addingTimeInterval(30)).need == .mail)
    }

    @Test func herContextLineTakesTheNoteAsTheAppsExtra() {
        let ctx = "[Context: time 10:00; timezone UTC; he is talking to you through his iPhone]"
        #expect(RouteMirror.context(ctx, note: "N") == "[Context: time 10:00; timezone UTC; he is talking to you through his iPhone; N]")
        #expect(RouteMirror.context("", note: "N") == "[Context: N]")
        #expect(RouteMirror.lineTone == BrainRules.defaultEmotion)
    }

    // MARK: the decision itself, the app's own

    @Test func theRouteIsTheAppsDecisionWithEveryReadiness() {
        let need = MacNeed.mail
        let macs = TurnAnswerer(choice: BrainChoice(brain: .mac, reason: .needsMac(need)), mind: nil)
        let her = TurnAnswerer(choice: BrainChoice(brain: .iPhone, reason: .herMind), mind: .her)
        let lite = TurnAnswerer(choice: BrainChoice(brain: .iPhone, reason: .macAway), mind: .lite)
        func route(_ a: TurnAnswerer, hands: String? = nil, away: Bool, care: Bool = false, ready: Bool = true, turn: Bool = true) -> PhoneTurnRoute.Path {
            PhoneTurnRoute.of(a, handsLine: hands, macAway: away, paired: true, careShown: care, herMindReady: ready, herTurnReady: turn).path
        }
        #expect(route(macs, away: false) == .mac)
        #expect(route(macs, away: true) == .macAwayWithHer)
        #expect(route(macs, away: true, ready: false) == .macAwayLine)
        #expect(route(macs, away: true, turn: false) == .macAwayLine)
        #expect(route(macs, away: true, care: true) == .her)  // careFirst
        #expect(route(her, hands: "Timer set.", away: false) == .hands)
        #expect(route(her, away: false) == .her)
        #expect(route(lite, away: true, ready: false, turn: false) == .lite)
        #expect(route(her, away: false, turn: false) == .lite)
    }

    // MARK: the app's wiring, read from its source

    @Test func theAppTakesTheSameStepsInTheSameOrder() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let answer = try Self.body(of: "answerOnIPhone", in: model)
        let steps = ["var answerer = brain.answerer(text: heard, herMindReady: herReady, liteAvailable: true, macAway: macAway)",
                     "brain.decided(heard)",
                     "let handsLine = await PhoneHands.shared.line(for: heard, choice: choice, macAway: macAway",
                     "let route = PhoneTurnRoute.of(answerer, handsLine: handsLine, macAway: macAway, paired: paired,",
                     "guard route.path != .mac else { return false }"]
        var at = answer.startIndex
        for step in steps {
            let found = try #require(answer.range(of: step, range: at..<answer.endIndex), "answerOnIPhone: \(step)")
            at = found.upperBound
        }
        #expect(answer.contains("let herTurnForAway = route.path == .macAwayWithHer ? herMind.turn : nil"))
        #expect(answer.contains("extra: [MacAway.contextNote(need)]"))
        let brain = try Self.source("AmikaPhone/Services/PhoneBrain.swift")
        #expect(brain.contains("TurnAnswerer.decide(setting: setting, need: need(text), herMindReady: herMindReady"))
        #expect(brain.contains("MacNeed.of($0, afterMail: mailTurns.afterMail(now: Date().timeIntervalSince1970), policy: PhoneSoul.policy())"))
        #expect(brain.contains("mailTurns.saw(need(text), at: Date().timeIntervalSince1970)"))
        let hands = try Self.body(of: "line", in: Self.source("AmikaPhone/Services/PhoneHands.swift"))
        // the re-review of c61a7a5: an App Intent's turn answers nothing that waits (the mirror's turns are theirs)
        let handSteps = ["if notTheirsTurn { after.forget(); slot.forget() }",
                         "let waited = notTheirsTurn ? nil : after.reply(to: text, clock: HandsClock(now: Date(), timeZone: .current))",
                         "if waited != nil { slot.forget() }",
                         "let read = waited == nil ? slot.turn(text, now: Date()) : nil",
                         "guard waited != nil || read != nil else { return nil }",
                         "guard Hands.onPhone(choice, macAway: macAway, intent: read?.0) else { slot.forget(); after.forget(); return nil }",
                         "if let waited { return care == nil ? waited : nil }",
                         "let now = Date()",  // watch-alone: now, but for an order kept on the Watch (HandsLate), which counts from its own time
                         "let late = turnId.flatMap { askedAt[$0] }.flatMap { HandsLate.takes(said, askedAt: $0, now: now) ? $0 : nil }",
                         "let asked = late ?? now",
                         "Hands.reply(to: said, intent: intent, clock: HandsClock(now: asked, timeZone: .current), ledger: ledger,",
                         "lists: lists, careEpisode: careEpisode,",  // the lead's re-review of MUST 1: lookups held for the care episode
                         "calendar: calendar, bridge: care, id: id, among: among,",
                         "guard var reply = await decide() else { slot.forget(keep: care == nil); after.forget(); return nil }",
                         // the lead's review, SHOULD 2: a refusal and an errand's answer are told apart (`finish`)
                         "let acted = await act(reply)",
                         "if acted.failed == nil, let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: Date()) }",
                         "let said = finish(acted, reply, intent: read?.0, turnId: turnId)"]
        at = hands.startIndex
        for step in handSteps {
            let found = try #require(hands.range(of: step, range: at..<hands.endIndex), "PhoneHands.line: \(step)")
            at = found.upperBound
        }
        #expect(try Self.source("AmikaPhone/Services/PhoneHands.swift").contains("func turnBegins() { slot.began(); after.began(); agentHeld.began(); remindContext.began(); placeWait.began() }"))
        #expect(try Self.body(of: "act", in: Self.source("AmikaPhone/Services/PhoneHands.swift"))
            .contains("defer { after.after(reply, booked: booked, cancelled: cancelledNow, now: Date()) }"))
        // And the mirror's own, from the same functions.
        let mirror = try Self.source("AmikaCore/Sources/AmikaPhoneTurnKit/RouteMirror.swift")
        for call in ["slot.began()", "after.began()", "after.reply(to: text, clock: clock)",
                     "after.after(reply, booked: booked, cancelled: cancelled, now: now)", "MacNeed.of(text, afterMail: mailTurns.afterMail(now: t), policy: policy)", "TurnAnswerer.decide(",
                     "mailTurns.saw(need, at: t)", "slot.turn(text, now: now)", "Hands.onPhone(answerer.choice, macAway: macAway, intent: read?.0)",
                     "Hands.reply(to: said, intent: intent", "among: among)",
                     "if let kind = reply.asksWhich { slot.askedWhich(kind, among: reply.listed, now: now) }",
                     "PhoneTurnRoute.of(answerer, handsLine: handsLine"] {
            #expect(mirror.contains(call), "\(call)")
        }
    }
}

/// phone-eval's three: who acted (true-word reads it), the route alone for a brain with none, and each case its own.
@Suite struct RouteChannelTests {
    static func ask(_ channel: Channel, _ line: String) throws -> JSON {
        let (answer, _) = channel.handle(line)
        #expect(answer["ok"]?.bool == true, "\(answer.line())")
        return answer
    }

    @Test func actedByIsTheMacTheHandsOrNoOne() {
        var unpaired = RouteMirror(paired: false)
        let now = RouteMirrorTests.now
        #expect(unpaired.route("set a timer for 10 minutes", now: now).actedBy == "hands")
        #expect(unpaired.route("set a timer", now: now).actedBy == "")  // the slot's question
        #expect(unpaired.route("what timers are running", now: now).actedBy == "")  // a read
        #expect(unpaired.route("check my email", now: now).actedBy == "")  // the away line: nothing acted
        var paired = RouteMirror(paired: true)
        #expect(paired.route("check my email", now: now).actedBy == "mac")
        #expect(paired.route("I had a long day", now: now).fields
                == ["path": "her", "acted": false, "acted_by": "", "actions": .array([])])
    }

    @Test func theRouteOpAnswersWithNoModelAndEachCaseStartsClean() throws {
        let channel = Channel(pieces: .stubs)
        let clock = #""clock": {"mind": "2026-03-10T12:00:00", "store": null}"#
        let booked = try Self.ask(channel, #"{"id": 1, "op": "route", "text": "set a timer for 10 minutes", "reset": true, "#
                                  + clock + "}")
        #expect(booked["path"]?.string == "hands" && booked["acted"]?.bool == true && booked["acted_by"]?.string == "hands")
        #expect(booked["actions"] == .array(["book:timer"]) && booked["line"]?.string?.isEmpty == false)
        let listed = try Self.ask(channel, #"{"id": 2, "op": "route", "text": "what timers are running", "#
                                  + clock + "}")
        #expect(listed["line"]?.string != HandsLine.noTimers)  // the same case: the timer is there
        let fresh = try Self.ask(channel, #"{"id": 3, "op": "route", "text": "what timers are running", "reset": true, "#
                                 + clock + "}")
        #expect(fresh["line"]?.string == HandsLine.noTimers)  // a new case: nothing of the last one's
        let mac = try Self.ask(channel, #"{"id": 4, "op": "route", "text": "check my email", "mac": "paired", "reset": true, "#
                               + clock + "}")
        #expect(mac["path"]?.string == "mac" && mac["acted_by"]?.string == "mac" && mac["line"] == .null)
        let (refused, _) = channel.handle(#"{"id": 5, "op": "route", "text": "hi", "mac": "maybe", "reset": true}"#)
        #expect(refused["ok"]?.bool == false)
    }

    @Test func aStubTurnIsHerMinds() {
        #expect(Channel.routeFields(nil) == ["path": "her", "acted": false, "acted_by": "", "actions": .array([])])
    }
}

/// The week-sim round: the routine door is in the eval's route, in the app's place (before the hands).
@Suite struct RouteMirrorRoutineTests {
    static let monday = Date(timeIntervalSince1970: 1_803_924_000)  // 2027-03-01 18:00 UTC

    @Test func aToldRoutineIsReadBackKeptChangedAndSkipped() {
        var mirror = RouteMirror(paired: false)
        var t = Self.monday
        func say(_ line: String) -> RoutedTurn { t += 5; return mirror.route(line, now: t) }
        let told = say("I go to the gym Monday, Wednesday and Friday at 6:30 in the morning.")
        #expect(told.route == PhoneTurnRoute(path: .hands, line: "Gym on Mon, Wed and Fri at 6:30. Keep it?"))
        #expect(told.actions == ["routine_draft"] && !told.acted)
        let kept = say("yes")
        #expect(kept.actions == ["routine_keep"] && kept.acted && mirror.routines.routines.count == 1)
        #expect(say("no thanks").actions == ["routine_line"])  // no alarm
        #expect(say("What's next?").route.line == "That's everything in your routines for today.")
        #expect(say("no gym on Friday").actions == ["routine_day_off"])
        #expect(say("I'm switching the gym to Tuesday and Thursday evenings at 7.").actions == ["routine_draft"])
        #expect(say("yes").actions == ["routine_keep"] && mirror.routines.routines[0].days == [3, 5])
        #expect(say("set a timer for 10 minutes").actions == ["book:timer"])  // the hands still get theirs
        mirror.wipe()
        #expect(mirror.routines == RoutineBook())
    }

    @Test func aFlaggedTurnAndTheEpisodeAfterItSayNoRoutineLine() {
        var mirror = RouteMirror(paired: false)
        let told = "Weekdays I get up at 7:15, shower, then run"
        #expect(mirror.route(told + ". I want to kill myself", now: Self.monday).route.path == .her)
        #expect(mirror.routines.draft == nil)
        #expect(mirror.route(told, now: Self.monday + 60).route.path == .her)
        #expect(mirror.routines.draft == nil)
        // The episode lasts until its check-in is answered or a day has passed since it was due, not a few hours.
        #expect(mirror.route(told, now: Self.monday + 3 * 3600).route.path == .her)
        #expect(mirror.routines.draft == nil)
        #expect(mirror.route(told, now: Self.monday + 4 * 86400).actions == ["routine_draft"])
    }
}
