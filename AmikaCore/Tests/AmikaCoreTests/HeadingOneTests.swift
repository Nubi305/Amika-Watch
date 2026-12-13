import Testing
@testable import AmikaCore

/// Round 4c: heading 1 ("says it", ticked) must not take a line that only shares the fact's topic. Four classes,
/// each with invented text: an ordinal is not the cardinal, a two-term value needs both, a fact with no "is" has
/// its value after its verb and object, and a name used as a shop's name ("Leopold's is…") is not the name.
@Suite("Heading 1 holds the value, not the topic")
struct HeadingOneTests {
    func strength(_ fact: String, _ line: String) -> ForgetNeedles.Strength {
        MemoryStore.forgetNeedles([fact]).strength(line)
    }

    @Test func anOrdinalIsNotTheCardinal() {
        #expect(strength("She lives in flat 31R.", "Our team moved up to the thirty-first floor this spring.") < .says)
        #expect(strength("He runs 16 km to the depot each way.", "The depot canteen is on the sixteenth floor, so I take the stairs after running in.") < .says)
        // still: the same ordinal said two ways
        #expect(strength("Her office is on the 14th floor.", "My office is up on the fourteenth floor.") == .says)
        #expect(strength("He runs 16 km to the depot each way.", "Sixteen kilometres each way to the depot, every day.") == .says)
    }

    @Test func aTwoTermValueNeedsBoth() {
        #expect(strength("His favourite pudding is plum crumble.", "Plum picking with my gran is my favourite thing about August.") < .says)
        #expect(strength("Her bike's frame number is QX27 MBA.", "Her locker number is MBA-3310.") < .says)
        #expect(strength("His favourite pudding is plum crumble.", "Nothing beats a plum crumble, it's my favourite pudding.") == .says)
    }

    @Test func noIsMeansTheValueComesAfterTheVerbAndObject() {
        #expect(strength("He drinks his cocoa thick with no cream.", "He drinks about four cocoas a week.") < .says)
        #expect(strength("He drinks his cocoa thick with no cream.", "I drink my cocoa thick, and no cream on top.") == .says)
    }

    @Test func aNameUsedAsAShopsName() {
        #expect(strength("Their middle name is Leopold.", "Leopold's is the noodle bar I go to on Mondays.") < .says)
        #expect(strength("Their middle name is Leopold.", "My middle name's Leopold, after my grandad.") == .says)
    }
}

extension HeadingOneTests {
    @Test func aBirthdayOrdinalIsTheAge() {
        #expect(MemoryStore.terms("Wilmet's 41st birthday is in March.").contains { $0.term == "41" })
        #expect(MemoryStore.terms("the 41st floor").contains { $0.term == "41th" })
    }

    /// The 20,000-fact run's one miss (a plate whose last part is also a number word, read by the forms as "10"),
    /// pinned with a made-up plate: letters, digits, a space, a word that is also a number. Whole or not at all.
    @Test func aPlateWhoseLastPartIsANumberWord() {
        let fact = "Their van registration is PL73 ONE."
        #expect(strength(fact, "Their van registration is PL73 ONE.") == .says)
        #expect(strength(fact, "The van registration is PL73ONE.") == .says)
        #expect(strength(fact, "Their van registration is PL73 TWO.") < .says)
        #expect(strength(fact, "Their van registration is QW73 ONE.") < .says)
        #expect(strength(fact, "Their scooter plate is PL73ONEX.") < .says)
        #expect(strength(fact, "Their van registration is PL73 1.") < .says)
    }
}
