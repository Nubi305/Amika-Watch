import Foundation

/// What she knows, read note by note (knows.py `knowledge`). Each note is read by what the ones before it told: who is who,
/// whose dog Pip is, what "she" is. So a reading can go on from where it stood (`mark`, `back`) instead of starting over.
extension MemoryKnows {
    struct Reading: Sendable {
        private(set) var out: [MemoryKnown] = []
        private var said = Set<String>(), saidOf: [String] = []  // the lines given, plain; `saidOf[i]` is `out[i]`'s
        private var whoIs = Set<String>()            // the named people whose line "Callum is your mate." is in
        private var people: [String: String] = [:]   // each name, lower case: the name as she writes it
        private var petsNamed: [String: String] = [:]
        private var last: (kind: String, who: String, at: Double) = ("", "", 0)  // what "she" or "it" in the next sentence is

        /// Where a reading stood: small, whatever was read (the lines given are only counted).
        struct Mark: Sendable {
            fileprivate let given: Int, whoIs: Set<String>, people: [String: String], petsNamed: [String: String]
            fileprivate let last: (kind: String, who: String, at: Double)
        }

        var mark: Mark { Mark(given: out.count, whoIs: whoIs, people: people, petsNamed: petsNamed, last: last) }

        mutating func back(to m: Mark) {
            for plain in saidOf[m.given...] { said.remove(plain) }
            saidOf.removeSubrange(m.given...)
            out.removeSubrange(m.given...)
            (whoIs, people, petsNamed, last) = (m.whoIs, m.people, m.petsNamed, m.last)
        }

        private mutating func add(_ kind: String, _ line: String, _ who: String, _ f: MemoryFact, _ day: String? = nil, _ told: String = "") {
            let plain = Py.strip(notWord.sub(R.straight(line).pyLower, " "))
            guard said.insert(plain).inserted else { return }
            saidOf.append(plain)
            var theirs = told
            if theirs.isEmpty {
                theirs = line
                if let at = line.range(of: " is your ") { theirs.replaceSubrange(at, with: " is their ") }
            }
            out.append(MemoryKnown(kind: kind, text: line, person: who.isEmpty ? nil : who, key: f.key, at: f.at, eventOn: day,
                                   source: f.kind, told: theirs, love: R.theirLove.test(theirs)))
        }

        mutating func take(_ f: MemoryFact, dayOf: (Double) -> MemoryDay) {
            if f.kind == "list" || f.kind == "learned" { return }  // what her mind drew is a guess, not something they told her
            if f.kind == "person", let name = f.person, !name.isEmpty {
                let plain = R.straight(f.text), relation = relationOf.match(plain)?.group(1) ?? plain
                people[R.straight(name).pyLower] = name
                if let lastName = Py.split(R.straight(name)).last?.pyLower, people[lastName] == nil { people[lastName] = name }
                add("person", relation.pyHas("'") ? "\(name) is \(relation)." : "\(name) is your \(relation).", name, f)
                whoIs.insert(name.pyLower)
                last = ("person", name, f.at)
                return
            }
            var text = R.unwrapped(f.text)
            let own = !byRule.test(f.key) || !Py.eq(text, f.text)
            if !own, text.hasPrefix("They said they ") { text = "They " + Py.dropping(text, 15) }
            for sentence in R.sentences(text).filter({ !MemoryTold.untold($0) }).flatMap({ parts($0, own: own) }) {
                let known = petsNamed
                var line = asYou(sentence, own: own), told = asThey(sentence)
                if hollow.test(line) { continue }
                var (who, opens) = whose(line, people)
                let on = R.eventDay(sentence, said: dayOf(f.at))?.iso
                var kind = shape(line)
                let ofYou = youIn.test(R.straight(line))
                var itsPet = capital.finditer(R.straight(line)).lazy.compactMap { known[($0.group(0) ?? "").pyLower] }.first ?? ""
                let near = !last.who.isEmpty && f.at - last.at <= R.pronounMinutes * 60
                if near, theyOpen.test(line) {
                    if last.kind == "pet" {
                        if itsPet.isEmpty { itsPet = last.who }
                        let named = petNames(line)
                        for n in named { petsNamed[n.pyLower] = n }
                        if let first = named.first { itsPet = first }
                    } else {
                        if who.isEmpty { who = last.who }
                        opens = true
                        if who == last.who, let m = heOpens.search(line) {  // shown with who it is: "He's home now" is "Anselm's home now"
                            line = (startsWithCapital(who) ? who : "Your " + who) + line[m.end...]
                            if let m = heOpens.search(told) { told = (startsWithCapital(who) ? who : "Their " + who) + told[m.end...] }
                        }
                    }
                }
                var isPet = pet.test(line) || thePet.test(line) || aBreed.test(line)
                if !isPet, near, last.kind == "pet" {
                    isPet = otherOne.test(line) || (!opens && opensNamed.search(line).map { people[($0.group(1) ?? "").pyLower] == nil } == true)
                }
                var names = isPet ? petNames(line) : []
                if isPet, names.isEmpty {
                    let words = opensNamed.search(line).map { [$0.group(1) ?? ""] } ?? anyName.finditer(line).map { $0.group(1) ?? "" }
                    names = Array(words.filter { !R.notAName.contains($0) && people[$0.pyLower] == nil }.prefix(1))
                }
                if !isPet, itsPet.isEmpty, let name = called.search(line)?.group(1), !R.notAName.contains(name) {
                    if startsLower(who), !whoIs.contains(name.pyLower), R.straight(line).pyLower.pyHas(who) {  // "my wife says ..., she's called Noreen"
                        add("person", "\(name) is your \(who).", name, f)
                        whoIs.insert(name.pyLower)
                    }
                    if people[name.pyLower] == nil { people[name.pyLower] = name }
                    who = name
                    opens = true
                    func named(_ text: String) -> String? {  // "Her name's Juniper you met at the climbing wall": no she at its head
                        guard let m = nameOpens.search(text) else { return nil }
                        let rest = String(text[m.end...])
                        let bare = rest.unicodeScalars.allSatisfy { " .!,".unicodeScalars.contains($0) }
                        let said = rest.unicodeScalars.drop { " ,".unicodeScalars.contains($0) }
                        return bare ? name + "." : name + ", " + String(String.UnicodeScalarView(said))
                    }
                    if let now = named(line) {
                        line = now
                        told = named(told) ?? told
                    }
                } else if !isPet, itsPet.isEmpty, who.isEmpty {
                    let waits = near && last.kind == "person" && startsLower(last.who)
                    let one = oneName.search(line)
                    if let m = someoneNamed.search(line) ?? namedInPassing.search(line) ?? (waits ? one : nil), let name = m.group(1),
                       !R.notAName.contains(name), R.stems(name).isDisjoint(with: R.smallTalk) {
                        if waits, one != nil {  // "My son isn't speaking to me. Hamish."
                            add("person", "\(name) is your \(last.who).", name, f)
                            whoIs.insert(name.pyLower)
                            if people[name.pyLower] == nil { people[name.pyLower] = name }
                            last = ("person", name, f.at)
                            continue
                        }
                        if people[name.pyLower] == nil { people[name.pyLower] = name }
                        who = name
                        opens = m.start == line.startIndex
                    }
                }
                for n in names { petsNamed[n.pyLower] = n }
                if !isPet, folk.test(line) {  // "You've got twins, Saoirse and Finn": the names of theirs
                    for name in anyName.finditer(line).compactMap({ $0.group(1) }) where !R.notAName.contains(name) { people[name.pyLower] = name }
                }
                if isPet || !itsPet.isEmpty, !["goal", "like", "dislike"].contains(kind) {
                    let its = names.first ?? (itsPet.isEmpty ? "pet" : itsPet)
                    last = ("pet", its, f.at)
                    if on == nil || gone.test(line) {
                        add("pet", line, its, f, nil, told)
                        continue
                    }
                    if let first = names.first, let what = petOfYours.search(R.straight(line))?.group(1) {
                        add("pet", "\(first) is your \(what).", first, f)  // "My dog Rufus is at the vet tomorrow": both
                    }
                    add("plan", line, its, f, on, told)
                    continue
                }
                if !who.isEmpty, !opens, kind.isEmpty, ofYou, youOpen.test(line) {  // "You play five a side with your cousin Ravi": yours
                    kind = works.test(line) ? "work" : lives.test(line) ? "home" : habit.test(line) ? "about" : ""
                }
                if !who.isEmpty, opens, ["like", "dislike", "goal", ""].contains(kind) { kind = "person" }  // "Your mum loves gardening": hers
                if !who.isEmpty, opens, kind == "about", !ofYouToo.test(line) { kind = "" }  // "Your housemate's vegan": hers
                let comes = soon.test(line) || theNth.test(line)
                if kind.isEmpty, on != nil || (comes && ahead.test(line)) || days.test(line) || instead.test(line), !gone.test(line), moreThanADay(line) {
                    kind = "plan"
                } else if kind == "person", on != nil || comes, ahead.test(line), !gone.test(line) {
                    kind = "plan"
                } else if kind.isEmpty {
                    let ofIt = ofYou || ofItself.test(line)
                    kind = !who.isEmpty && (opens || !mood.test(line)) ? "person" : ofIt && works.test(line) ? "work"
                        : ofIt && lives.test(line) ? "home" : folk.test(line) ? "person"
                        : ofYou && (habit.test(line) || every.test(line) || youAreOne.test(line) || longSince.test(line)) ? "about" : ""
                }
                if kind.isEmpty {
                    kind = byWords(line)
                    if who.isEmpty, kind == "person" || kind == "pet" {
                        let s = R.straight(line)
                        who = capitalWord.finditer(s).first { $0.start > s.startIndex && !R.notAName.contains($0.group(0) ?? "") }?.group(0) ?? ""
                    }
                }
                if !who.isEmpty {
                    last = ("person", who, f.at)
                    if !whoIs.contains(who.pyLower), case let role = roleOf(who, line), !role.isEmpty {
                        whoIs.insert(who.pyLower)
                        if people[who.pyLower] == nil { people[who.pyLower] = who }
                        add("person", "\(who) is your \(role).", who, f)
                    }
                }
                if !kind.isEmpty { add(kind, line, who, f, on, told) }
            }
        }
    }

    /// One store's reading, kept: asked again, only what changed since is read. With 10,000 notes a whole reading takes
    /// seconds, and a card asks for it after each turn.
    final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var reading = Reading(), read: [MemoryFact] = [], marks: [Reading.Mark] = [Reading().mark]
        private static let every = 32  // `marks[i]` is where it stood before note i * every
        private(set) var lastRead = 0  // how many notes the last call read (tests)

        func knowledge(_ facts: [MemoryFact], dayOf: (Double) -> MemoryDay) -> [MemoryKnown] {
            lock.lock(); defer { lock.unlock() }
            var same = 0
            while same < facts.count, same < read.count, Self.same(facts[same], read[same]) { same += 1 }
            if same < read.count {  // a note changed or went: back to the mark before it
                let m = same / Self.every
                reading.back(to: marks[m])
                marks.removeSubrange((m + 1)...)
                same = m * Self.every
            }
            lastRead = facts.count - same
            for i in same..<facts.count {
                if i % Self.every == 0, i / Self.every == marks.count { marks.append(reading.mark) }
                reading.take(facts[i], dayOf: dayOf)
            }
            read = facts
            return reading.out
        }

        /// Everything a reading uses of a note.
        private static func same(_ a: MemoryFact, _ b: MemoryFact) -> Bool {
            a.key == b.key && a.at == b.at && a.kind == b.kind && a.person == b.person && Py.eq(a.text, b.text)
        }
    }
}
