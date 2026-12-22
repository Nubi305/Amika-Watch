import Foundation

// amika-brain/amika_brain/care_plain.py: the plain answers of a care episode, written by the app from its own values (the
// clock, the day, the weather, a sum, when something is on their calendar). Nothing of a mind's is in them, no title, name
// or place from outside, and none of their words. The patterns are BrainRules', written from the Python; the parity
// vectors hold the two sides equal.
enum CarePlain {
    /// The app's own answer to a plain question, or nil. `context`: what she was shown this turn; its first line is the
    /// app's, and only that is read.
    static func answer(_ his: String, context: String) -> String? {
        let asked = MemoryRules.straight(his), heavy = BrainRules.plainHeavy.found(asked)
        if let m = BrainRules.plainSum.search(asked) { return heavy ? nil : sum(m) }
        guard let block = BrainRules.plainLine.search(context)?.group(1) else { return nil }
        if BrainRules.plainTime.found(asked) { return clock(block).map { "It's \($0)." } }
        if BrainRules.plainDate.found(asked) { return day(block).map { "It's \($0)." } }
        if BrainRules.plainWeather.found(asked) { return weather(BrainRules.plainQuoted.sub(block, "")) }
        if heavy { return nil }
        var events = BrainRules.plainQuoted.finditer(block).compactMap { m in m.group(1).map { (when: $0, title: m.group(2) ?? "") } }
        if BrainRules.plainCalendar.found(asked) {
            let low = asked.pyLower
            let day = low.pyHas("tomorrow") ? "tomorrow" : PyRe(#"\b(?:today|tonight|this)\b"#).found(low) ? "today" : nil
            if let day { events = events.filter { $0.when.pySplit().contains(day) || (day == "today" && $0.when.pyStartsWith("now,")) } }
            if events.isEmpty { return BrainRules.plainNothing }
        } else if BrainRules.plainNamed.found(asked) {
            let about = words(asked)
            events = events.filter { !about.isDisjoint(with: words($0.title)) }  // the title finds the event, and is never said
        } else {
            return nil
        }
        let said = events.map { something($0.when) }
        guard let last = said.last else { return nil }
        return "You have " + (said.count == 1 ? last : said.dropLast().joined(separator: ", ") + ", and " + last) + "."
    }

    /// Is this a question about some thing, which can wait till later (`BrainRules.careLater`)? Never one about them, her,
    /// or anything that may be about how they are.
    static func mayWait(_ his: String) -> Bool {
        let asked = MemoryRules.straight(his)
        return BrainRules.plainAsks.found(asked) && !BrainRules.plainHeavy.found(asked)
            && !BrainRules.plainAboutUs.found(BrainRules.plainPolite.sub(asked, ""))
    }

    /// "3:30pm" as she says it: "3:30 pm".
    private static func spaced(_ clock: String) -> String { String(clock.dropLast(2)) + " " + clock.suffix(2).lowercased() }

    private static func number(_ m: PyMatch, _ i: Int) -> Int { Int(m.group(i) ?? "") ?? -1 }

    private static func clock(_ block: String) -> String? {
        let iso = BrainRules.plainIso.search(block), short = BrainRules.plainClock24.search(block)
        if let m = iso ?? short {
            let (hour, minute) = iso == nil ? (number(m, 1), number(m, 2)) : (number(m, 4), number(m, 5))
            guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            return "\(hour % 12 == 0 ? 12 : hour % 12)\(minute == 0 ? "" : minute < 10 ? ":0\(minute)" : ":\(minute)") \(hour < 12 ? "am" : "pm")"
        }
        guard let m = BrainRules.plainSaid.search(block), let hour = m.group(1), let half = m.group(3) else { return nil }
        return hour + (m.group(2).map { ":" + $0 } ?? "") + " " + half.lowercased()
    }

    private static func day(_ block: String) -> String? {
        guard let m = BrainRules.plainIso.search(block) else { return nil }
        let (year, month, day) = (number(m, 1), number(m, 2), number(m, 3))
        guard year >= 1, (1...12).contains(month), day >= 1, day <= BrainClock.daysIn(year, month) else { return nil }
        return "\(BrainClock(year: year, month: month, day: day).dayName), \(BrainRules.plainMonths[month - 1]) \(day)"
    }

    private static func weather(_ plain: String) -> String? {
        guard let m = BrainRules.plainOutside.search(plain) else { return nil }
        if let degrees = m.group(2) {
            return "It's \(degrees) degrees now\(m.group(1).map { ", \($0)," } ?? "") and dry for the next \(m.group(3) ?? "") hours."
        }
        guard let sky = m.group(4), let at = m.group(5) else { return nil }
        let when = at == "now" ? "now" : "at " + spaced(String(at.dropFirst(3)))
        return "\(sky.prefix(1).uppercased())\(sky.dropFirst()) \(when)\(m.group(6).map { ", \($0) degrees" } ?? "")."
    }

    /// "today 3pm" as she says it: "something at 3 pm".
    private static func something(_ when: String) -> String {
        if when.hasPrefix("now, until ") { return "something on until " + spaced(String(when.dropFirst(11))) }
        if when.hasPrefix("all day ") {
            let day = String(when.dropFirst(8))
            return "something " + (["today", "tomorrow"].contains(day) ? "" : "on ") + day + ", all day"
        }
        let parts = when.split(separator: " ").map(String.init)
        let day = parts[0] == "today" ? "" : parts[0] == "tomorrow" ? "tomorrow " : "on \(parts[0]) "
        return "something \(day)at \(spaced(parts[1]))"
    }

    private static func words(_ text: String) -> Set<String> {
        Set(BrainRules.plainWord.findall(MemoryRules.straight(text).pyLower)).subtracting(BrainRules.plainSmall)
    }

    private static func sum(_ m: PyMatch) -> String? {
        let (a, op, b) = (number(m, 1), (m.group(2) ?? "").pyLower, number(m, 3))
        guard a >= 0, b >= 0 else { return nil }  // digits of another script
        switch op {
        case "plus", "+": return "That's \(a + b)."
        case "minus", "-": return "That's \(a - b)."
        case "times", "x", "*", "\u{D7}", "multiplied by": return "That's \(a * b)."
        default: break
        }
        let percent = op.hasSuffix("of"), over = percent ? a * b : a, under = percent ? 100 : b
        guard under != 0 else { return nil }
        let hundredths = (over * 200 + under) / (2 * under), rest = hundredths % 100  // two places, a half rounded up
        let places = rest == 0 ? "" : rest % 10 == 0 ? ".\(rest / 10)" : rest < 10 ? ".0\(rest)" : ".\(rest)"
        return "That's \(hundredths / 100)\(places)."
    }
}
