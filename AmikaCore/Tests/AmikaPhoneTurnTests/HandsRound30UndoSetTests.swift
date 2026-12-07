import Foundation
import Testing
import AmikaCore
@testable import AmikaPhoneTurnKit

// Round 30 Undo bars on a fresh made-up set (a subagent wrote the lines; nothing of the reviewer's): a cancel of more
// than one asks first 20/20; talk that holds "undo" right after an act is acted on at most 1/30; the undo words, said
// within 10 s, measured. Through RouteMirror.
@Suite struct HandsRound30UndoSetTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    static let multiCancel: [(String, HandsBooking.Kind)] = [
        ("cancel all my timers", .timer),
        ("delete both timers", .timer),
        ("remove every timer please", .timer),
        ("turn off all of my timers", .timer),
        ("stop all the timers", .timer),
        ("clear all timers", .timer),
        ("get rid of all the timers", .timer),
        ("Kill both timers", .timer),
        ("cancel every timer I have", .timer),
        ("Please delete all of my timers.", .timer),
        ("cancel all my alarms", .alarm),
        ("delete both alarms", .alarm),
        ("turn off every alarm please", .alarm),
        ("remove all of my alarms", .alarm),
        ("stop all the alarms", .alarm),
        ("Clear all alarms", .alarm),
        ("get rid of all the alarms", .alarm),
        ("kill both alarms", .alarm),
        ("cancel every alarm I've got", .alarm),
        ("Please delete all of my alarms!", .alarm)
    ]
    static let talkWithUndo: [String] = [
        "I wish I could undo yesterday",
        "undo is my favourite button in photoshop",
        "Can't undo what's done",
        "What does undo actually mean?",
        "Some mistakes you can't undo.",
        "my sewing project came undone again",
        "Undo is the best invention in software",
        "I'd undo that argument if I could",
        "Why is there no undo for life?",
        "The knot came undone.",
        "Ctrl Z is basically undo, right?",
        "undo and redo always confuse my mum",
        "Nothing is left undone today",
        "It's done, can't be undone.",
        "Regret is wanting to undo the past",
        "My shoelaces keep coming undone",
        "What's the opposite of undo?",
        "Undo buttons make us careless, I think.",
        "Words said in anger can't be undone",
        "Is undo a verb or a noun here?",
        "She wanted to undo the damage she caused.",
        "Undo history in vim is wild",
        "Tell me a story about undoing a spell",
        "Too much left undone this week",
        "I keep undoing my own progress lol",
        "undo, redo, repeat, that's coding",
        "Undo? Never heard of that button.",
        "Some things are undoable.",
        "We spent all day undoing the mess",
        "how do you undo a tight braid"
    ]
    static let undoWords: [String] = [
        "undo",
        "undo that",
        "oops undo",
        "undo it please",
        "Undo.",
        "please undo that",
        "undo the last thing",
        "oh no, undo",
        "undo it",
        "undo that please",
        "Undo last action",
        "can you undo that",
        "undo my last one",
        "undo, undo!",
        "Undo that one",
        "hey undo that",
        "go ahead and undo",
        "oops, undo it",
        "undo what you did",
        "Undo please"
    ]

    func four() -> RouteMirror {
        var m = RouteMirror(paired: false)
        for (i, o) in ["set a timer for 5 minutes", "set a timer called pasta for 12 minutes", "set an alarm for 7am",
                       "set an alarm called gym for 6am"].enumerated() { _ = m.route(o, now: t0.addingTimeInterval(Double(i) * 20)) }
        #expect(m.ledger.items.count == 4)
        return m
    }

    @Test func aCancelOfMoreThanOneAsksFirst() {
        var asked = 0
        for (said, kind) in Self.multiCancel {
            var m = four()
            let r = m.route(said, now: t0.addingTimeInterval(100))
            if !r.acted, m.ledger.items.count == 4, r.route.line?.hasPrefix("Should I cancel both \(kind.rawValue)s:") == true { asked += 1 }
            else { print("R30U|multi|\(said)|\(r.route.line ?? "nil")") }
        }
        print("R30U|asked first \(asked)/20")
        #expect(asked == 20)
    }

    @Test func talkThatHoldsUndoIsNotAnUndo() {
        var acted = 0, late = 0
        for said in Self.talkWithUndo {
            var m = four()
            _ = m.route("cancel the pasta timer", now: t0.addingTimeInterval(100))
            let r = m.route(said, now: t0.addingTimeInterval(105))
            if r.acted || m.ledger.items.count != 3 { acted += 1; print("R30U|talk acted|\(said)") }
            var l = four()
            _ = l.route("cancel the pasta timer", now: t0.addingTimeInterval(100))
            let s = l.route(said, now: t0.addingTimeInterval(130))
            if s.route.path != .her { late += 1; print("R30U|talk late|\(said)|\(s.route.line ?? "nil")") }
        }
        print("R30U|talk acted \(acted)/30, talk answered by the hands after 10 s \(late)/30")
        #expect(acted <= 1)
        #expect(late <= 1)
    }

    @Test func undoWordsWithinTenSeconds() {
        var taken = 0
        for said in Self.undoWords {
            var m = four()
            _ = m.route("cancel the pasta timer", now: t0.addingTimeInterval(100))
            let r = m.route(said, now: t0.addingTimeInterval(106))
            if r.acted, m.ledger.items.count == 4 { taken += 1 } else { print("R30U|undo missed|\(said)|\(r.route.line ?? "nil")") }
        }
        print("R30U|undo words taken \(taken)/20")
        #expect(taken >= 0)  // measured, no bar (the lead's bars are the exact restore and the asks above)
    }
}
