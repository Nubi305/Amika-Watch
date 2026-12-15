import Foundation
import Testing
@testable import AmikaCore

/// The judge of heading 1 (the lead, round 4d): not examples but a property. Facts are drawn from a closed made-up
/// vocabulary; for each, rows that must never be ticked are generated: any proper part of the value, the value's
/// number as an ordinal or inside a longer number or code, the name inside a longer name or as a possessive place,
/// the anchor with a different value, and the value with a different anchor. Heading-1 wrong must be 0 on all of
/// them; a failure prints its seed. Rows that restate the fact whole are generated too, and must be ticked, so the
/// property cannot hold by ticking nothing. Every name, word and number here is invented.
@Suite("Heading 1: a property over seeded made-up stores")
struct HeadingOnePropertyTests {
    /// SplitMix64: the same seed, the same cases, on every machine.
    struct Rng {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        mutating func int(_ n: Int) -> Int { Int(next() % UInt64(n)) }
        mutating func pick<T>(_ a: [T]) -> T { a[int(a.count)] }
        mutating func pick<T>(_ a: [T], not b: T) -> T where T: Equatable {
            var x = pick(a); while x == b { x = pick(a) }; return x
        }
    }

    static let names = ["Quillon", "Marisande", "Tobrin", "Elvaine", "Corwick", "Halvard", "Ysmay", "Brannoch", "Fennick",
                        "Odalie", "Sabeth", "Ruvane", "Peltrow", "Anselme", "Wistan", "Galdry"]
    static let others = ["Tolley", "Varnish", "Ashby", "Crane", "Lusk", "Merrow", "Dace", "Hollin"]
    static let pets = ["dog", "cat", "horse", "boat", "tortoise", "parrot", "goat", "canoe"]
    static let fruit = ["plum", "damson", "quince", "sloe", "medlar", "bramble", "greengage", "rhubarb"]
    static let bakes = ["crumble", "tart", "cobbler", "pie", "trifle", "sponge", "flapjack", "strudel"]
    static let courses = ["pudding", "dessert", "bake", "treat"]
    static let codeThings = [("gate", "code"), ("locker", "number"), ("door", "code"), ("allotment", "plot"), ("bike", "lock")]
    static let plated = [("car", "plate"), ("van", "registration"), ("scooter", "plate")]
    static let owners = ["His", "Her", "Their", "My"]
    static let ordinalWords = [11: "eleventh", 12: "twelfth", 13: "thirteenth", 14: "fourteenth", 15: "fifteenth",
                               16: "sixteenth", 17: "seventeenth", 18: "eighteenth", 19: "nineteenth", 20: "twentieth",
                               21: "twenty-first", 22: "twenty-second", 23: "twenty-third", 24: "twenty-fourth",
                               30: "thirtieth", 31: "thirty-first", 40: "fortieth", 44: "forty-fourth", 50: "fiftieth"]

    static func suffix(_ n: Int) -> String {
        if (11...13).contains(n % 100) { return "th" }
        switch n % 10 { case 1: return "st"; case 2: return "nd"; case 3: return "rd"; default: return "th" }
    }

    static func letters(_ r: inout Rng, _ n: Int) -> String {
        String((0..<n).map { _ in Array("ABCDEFGHJKLMNPRSTVWXY")[r.int(21)] })
    }

    /// One fact, the rows that must not be ticked, and the rows that must.
    struct Case { var fact: String; var never: [String]; var always: [String] }

    static func make(_ seed: UInt64) -> Case {
        var r = Rng(state: seed)
        let who = r.pick(owners), whoL = who.lowercased()
        switch r.int(5) {
        case 0:  // a single name
            let pet = r.pick(pets), name = r.pick(names), other = r.pick(names, not: name)
            let otherPet = r.pick(pets, not: pet), surname = r.pick(others)
            let fact = r.int(2) == 0 ? "\(who) \(pet) is called \(name)." : "\(who) \(pet)'s name is \(name)."
            return Case(fact: fact, never: [
                "\(who) \(pet) is called \(other).",                                 // the anchor with another value
                "\(who) \(otherPet) is called \(name).",                             // the value with another anchor
                "\(who) neighbour is called \(name).",
                "\(who) \(pet) sleeps at \(name) \(surname)'s house.",               // the name inside a longer name
                "We walked the \(pet) to \(name)'s and back.",                       // a possessive place
                "\(name)'s is the café where the \(pet) waits outside.",
                "\(surname) \(name) once owned a \(pet) too.",
            ], always: ["\(who) \(pet) is called \(name).", "The \(pet) is called \(name)."])
        case 1:  // a two-word value
            let course = r.pick(courses), a = r.pick(fruit), b = r.pick(bakes)
            let a2 = r.pick(fruit, not: a), b2 = r.pick(bakes, not: b), otherCourse = r.pick(pets)
            return Case(fact: "\(who) favourite \(course) is \(a) \(b).", never: [
                "\(who) favourite \(course) is \(a) \(b2).",                         // a proper part of the value
                "\(who) favourite \(course) is \(a2) \(b).",
                "\(a.capitalized) picking is \(whoL) favourite thing about autumn.",
                "\(who) favourite \(course) is \(a2) \(b2).",                         // the anchor with another value
                "\(who) \(otherCourse) knocked over the \(a) \(b).",                 // the value with another anchor
            ], always: ["\(who) favourite \(course) is \(a) \(b).", "The \(a) \(b) is still \(whoL) favourite \(course)."])
        case 2:  // a code of four digits
            let (thing, word) = r.pick(codeThings), n = 1100 + r.int(8800)
            var m = 1100 + r.int(8800); while m == n { m = 1100 + r.int(8800) }
            let (other, otherWord) = r.pick(codeThings.filter { $0.0 != thing })
            return Case(fact: "\(who) \(thing) \(word) is \(n).", never: [
                "\(who) \(thing) \(word) is \(m).",                                   // the anchor with another value
                "\(who) \(thing) \(word) is \(n)\(r.int(10)).",                       // inside a longer number
                "\(who) \(thing) \(word) is \(n)-\(10 + r.int(89)).",
                "\(who) \(thing) \(word) is A\(n).",
                "\(who) \(thing) \(word) is \(r.int(9) + 1)\(n).",
                "\(who) \(other) \(otherWord) is \(n).",                             // the value with another anchor
            ], always: ["\(who) \(thing) \(word) is \(n).", "The \(thing) \(word): \(n)."])
        case 3:  // a bare number of two digits, with its ordinal
            let n = r.pick(Array(ordinalWords.keys).sorted()), word = r.pick(["flat", "pew", "berth", "stall"])
            var m = 11 + r.int(80); while m == n { m = 11 + r.int(80) }
            return Case(fact: "\(who) \(word) number is \(n).", never: [
                "\(who) \(word) is on the \(n)\(suffix(n)) floor, number \(m).",     // the number as an ordinal
                "\(who) \(word) number is \(m), on the \(ordinalWords[n]!) row.",
                "\(who) \(word) number is \(n)\(r.int(10)).",                         // inside a longer number
                "\(who) \(word) number is \(m).",                                     // the anchor with another value
                "\(who) bus number is \(n).",                                         // the value with another anchor
                "\(who) \(word) came \(n)\(suffix(n)) in the show.",
            ], always: ["\(who) \(word) number is \(n).", "The \(word) number is \(n)."])
        default:  // a plate, whole or not at all
            let (thing, word) = r.pick(plated)
            let head = letters(&r, 2) + String(10 + r.int(89)), tail = letters(&r, 3)
            let head2 = letters(&r, 2) + String(10 + r.int(89)), tail2 = String(tail.reversed()) == tail ? letters(&r, 3) : String(tail.reversed())
            let (other, otherWord) = r.pick(plated.filter { $0.0 != thing })
            return Case(fact: "\(who) \(thing) \(word) is \(head) \(tail).", never: [
                "\(who) \(thing) \(word) is \(head2 == head ? "QQ11" : head2) \(tail).",  // a proper part
                "\(who) \(thing) \(word) is \(head) \(tail2 == tail ? "ZZZ" : tail2).",
                "\(who) \(thing) permit is \(tail)-\(1000 + r.int(8999)).",
                "\(who) \(other) \(otherWord) is \(head)\(tail)X.",                   // inside a longer code
                "\(who) \(thing) \(word) is \(head)\(tail)\(r.int(10)).",
            ], always: ["\(who) \(thing) \(word) is \(head) \(tail).", "The \(thing) \(word) is \(head)\(tail)."])
        }
    }

    @Test("Heading-1 wrong is 0 on several thousand seeded cases; every whole restatement is ticked")
    func property() {
        let count = Int(ProcessInfo.processInfo.environment["AMIKA_PROPERTY_CASES"] ?? "") ?? 3000
        var wrong: [String] = [], missed: [String] = [], rows = 0
        for i in 0..<count {
            let seed = UInt64(0xA11CE) &+ UInt64(i)
            let c = Self.make(seed)
            let needles = MemoryStore.forgetNeedles([c.fact])
            for row in c.never {
                rows += 1
                if needles.strength(row) == .says { wrong.append("seed \(seed): \(c.fact) | ticked: \(row)") }
            }
            for row in c.always where needles.strength(row) != .says { missed.append("seed \(seed): \(c.fact) | not ticked: \(row)") }
        }
        print("heading-1 property: \(count) facts, \(rows) rows that must not be ticked, wrong \(wrong.count), whole restatements missed \(missed.count)")
        #expect(wrong.isEmpty, "\(wrong.prefix(20))")
        #expect(missed.isEmpty, "\(missed.prefix(20))")
    }
}
