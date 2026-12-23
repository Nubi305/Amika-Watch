import Foundation

// ask-right step 5 (a): the words of theirs an order carries into an action are screened as their own, whatever
// carried them there. "Add <words> to my todo list" and "drop Dana a text saying <words>" read as ordinary orders,
// to the phrases and to the screen's model alike: the frame hides the words. So the words alone go to the screen too,
// alone and as their own wish, before anything is done. One list of what an order carries, for the rules' own
// orders and for the forms (HandsSaidMore): a reminder's thing, a list's items, a message's words, an event's title.

public enum HandsSaidVet {
    /// The person's own words the order in `text` would put into an action; empty for an order that carries none
    /// (a timer, the weather, a read) and for talk.
    public static func words(_ text: String) -> [String] {
        let read = Hands.said(SpokenForms.oneSpace(text))
        var out = read.free
        // Every reading's words, not only the one the rules took: "jot remind me to <words> down on my todo list" is a
        // reminder to the rules and a list's item to a form, and the item is the plainer reading of their words.
        for other in HandsSaidMore.reads(HandsSaidTimes.plain(SpokenForms.canon(SpokenForms.oneSpace(text)))) { out += other.free }
        switch Hands.ruled(read.text) {
        case .reminder?:
            let what = HandsReminder.askedFor(read.text)
            if what != HandsReminder.defaultText { out.append(what) }
        case .listAdd?, .listRemove?:
            switch HandsLists.order(read.text) {
            case .add(let items, _)?, .remove(let items, _)?: out.append(items)
            default: break
            }
        case .compose?:
            if let order = HandsCompose.order(read.text), let body = order.body {
                out.append(body)
                // A capital after the name was read as the name's second word ("text Dana Everyone would …"): the
                // words may start there.
                let name = order.to.split(separator: " ")
                if name.count == 2, name[0].lowercased() != "my" { out.append("\(name[1]) \(body)") }
            }
        case .calendarAdd?:
            // The title she would read back, with its when cut off; the rest of the order when she has none yet.
            let anyDay = HandsClock(now: Date(timeIntervalSince1970: 1_796_130_300), timeZone: TimeZone(secondsFromGMT: 0) ?? .current)
            if let title = HandsCalendarAdd.reply(read.text, clock: anyDay)?.proposes?.title { out.append(title) }
            if let rest = HandsCalendarAdd.parts(read.text)?.rest {
                out.append(HandsSaidTimes.title(of: rest))
                out.append(whenWords.sub(" ", rest))
            }
        default: break
        }
        // A reader may leave a when on the words' end, or carry two clauses as one: each is read by itself too.
        out += out.map(HandsSaidTimes.title(of:)) + out.flatMap(clauses)
        var seen: Set<String> = []
        return out.map { SpokenForms.oneSpace($0) }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    static let whenWords = HandsPattern(#"\b(?:(?:on|this|for|at|next)\s+)?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|today|tomorrow|tonight|\d{1,2}(?::\d{2})?\s*(?:am|pm))\b"#)
    static let clauseEnd = HandsPattern(#"\s*[,;:.!?]+\s+|\s+(?:and|but)\s+"#)
    /// The clauses of some words, each of two words or more; none when it is one clause.
    static func clauses(_ words: String) -> [String] {
        let parts = clauseEnd.sub("\n", words).split(separator: "\n").map(String.init).filter { $0.split(separator: " ").count >= 2 }
        return parts.count > 1 ? parts : []
    }

    /// Each of `words` as the screen is to read it: alone, and said as their own wish (HandsVet's reading of a
    /// reminder's thing, "I want to <what>").
    public static func readings(_ words: [String], short: Bool = true) -> [String] {
        words.flatMap { short ? [$0, "I want to \($0)", "I \($0)"] : [$0, "I want to \($0)"] }
    }

    /// The phrase screen's part, before any rule acts (Hands.made).
    static func flagged(_ text: String, screen: any HandsCrisisScreen) -> Bool {
        readings(words(text)).contains { screen.flags($0) }
    }
}
