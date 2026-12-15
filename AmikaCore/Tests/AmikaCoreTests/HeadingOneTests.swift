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
        #expect(strength("He runs 16 km to the depot each way.", "I run sixteen kilometres each way to the depot, every day.") == .says)
        // with no "is" the whole thing is needed, its verb too (blind round 64-1): without "run" it is offered
        #expect(strength("He runs 16 km to the depot each way.", "Sixteen kilometres each way to the depot, every day.") == .near)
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

/// Blind round 64-1: a fact giving a time, date, number or price through a verb other than "is" ("opens at",
/// "starts at", "costs") ticked every other row giving the same value. The thing must match, not the value alone.
extension HeadingOneTests {
    @Test func aValueGivenThroughAnotherVerbNeedsItsThing() {
        let bakery = "The corner bakery opens at 7 am."
        #expect(strength(bakery, "The swimming pool opens at 7 am on weekdays.") < .says)
        #expect(strength(bakery, "My alarm goes off at 7 am.") < .says)
        #expect(strength(bakery, "The corner bakery opens at 7 in the morning.") == .says)
        let choir = "Choir practice starts at 6:30 pm on Thursdays."
        #expect(strength(choir, "The film starts at 6:30 pm on Thursdays.") < .says)
        #expect(strength(choir, "Choir practice starts at 6:30pm on Thursdays.") == .says)
        let pass = "The bus pass costs £42 a month."
        #expect(strength(pass, "The gym costs £42 a month.") < .says)
        #expect(strength(pass, "My bus pass costs £42 a month now.") == .says)
        let fair = "The craft fair opens on 14 May."
        #expect(strength(fair, "The garden centre opens on 14 May.") < .says)
        #expect(strength(fair, "The craft fair opens on the 14th of May.") == .says)
    }
}

/// Blind round 64-1, the fresh set's two left over: the same thing and value, but someone else's ("Her brother pays
/// £780 a month in rent" beside "She pays £780 a month in rent"). A sentence naming a relation the fact does not is
/// about that person's thing: offered, never ticked.
extension HeadingOneTests {
    @Test func someoneElsesThingIsNotTheirs() {
        let rent = "She pays £780 a month in rent."
        #expect(strength(rent, "Her brother pays £780 a month in rent.") < .says)
        #expect(strength(rent, "My flatmate pays £780 a month in rent too.") < .says)
        #expect(strength(rent, "I pay £780 a month in rent.") == .says)
        let walk = "His walk to work takes 35 minutes."
        #expect(strength(walk, "His neighbour's walk to work takes 35 minutes.") < .says)
        #expect(strength(walk, "My walk to work takes 35 minutes, give or take.") == .says)
        let locker = "Her locker number is 2291."
        #expect(strength(locker, "Her husband's locker number is 2291.") < .says)
        #expect(strength(locker, "My locker number is 2291.") == .says)
        // a relation the fact names is the fact's own
        let gift = "Her sister's birthday present costs £45."
        #expect(strength(gift, "The birthday present for my sister costs £45.") == .says)
    }
}

/// Blind round 69 (the rerun of 64-1): a fact with no "is" whose value is words (a firm), and a line of his about
/// someone else doing the fact's verb there, that someone named by an everyday word no list holds. When the fact's
/// verb is the person's ("He works at…"), a sentence where that verb is someone else's ("my <someone> worked at…")
/// is that person's thing: offered, never ticked.
extension HeadingOneTests {
    @Test func theFactsVerbDoneBySomeoneElse() {
        let firm = "He works at Pellow and Strade."
        #expect(strength(firm, "My old man worked at Pellow and Strade for thirty years.") < .says)
        #expect(strength(firm, "My godmother works at Pellow and Strade too.") < .says)
        #expect(strength(firm, "I work at Pellow and Strade, in the post room.") == .says)
        #expect(strength(firm, "I've worked at Pellow and Strade since the spring.") == .says)
        let swim = "She swims at Tollard Lido."
        #expect(strength(swim, "My lodger swims at Tollard Lido every morning.") < .says)
        #expect(strength(swim, "I swim at Tollard Lido on Sundays.") == .says)
    }
}

/// Blind round 69's ruling (D-431, decided by the closed side): when the fact's subject is the person, a sentence is
/// ticked only if what stands before the fact's verb in it is the person too: nothing, or only "I", "we", their
/// contractions, auxiliaries, a few adverbs and openers. Any other noun phrase there (a "my <someone>", a name, "the
/// <someone>") is someone else's or unknown: offered, never ticked. No list of who: any word for an owner.
extension HeadingOneTests {
    @Test func onlyThePersonBeforeTheVerbTicks() {
        let firm = "He works at Pellow and Strade."
        // owners no list holds, said in every way
        #expect(strength(firm, "My stepdad works at Pellow and Strade, funnily enough.") < .says)
        #expect(strength(firm, "Our Kerrin worked at Pellow and Strade before she moved.") < .says)
        #expect(strength(firm, "Davitt works at Pellow and Strade as well.") < .says)
        #expect(strength(firm, "The bloke next door works at Pellow and Strade.") < .says)
        #expect(strength(firm, "Half my street works at Pellow and Strade.") < .says)
        // the person, with openers, auxiliaries and adverbs
        #expect(strength(firm, "Yeah, I still work at Pellow and Strade.") == .says)
        #expect(strength(firm, "Well I've always worked at Pellow and Strade.") == .says)
        #expect(strength(firm, "He works at Pellow and Strade.") == .says)
        // with "is": the person's being the thing
        let job = "She is a porter at Tollard Lido."
        #expect(strength(job, "My aunt is a porter at Tollard Lido.") < .says)
        #expect(strength(job, "I'm a porter at Tollard Lido.") == .says)
        #expect(strength(job, "I am a porter at Tollard Lido.") == .says)
        // a quantity the person does
        let rent = "She pays £780 a month in rent."
        #expect(strength(rent, "Ma Brennock pays £780 a month in rent.") < .says)
        #expect(strength(rent, "We pay £780 a month in rent.") == .says)
        // the person's thing, owned by someone no list holds
        let locker = "Her locker number is 2291."
        #expect(strength(locker, "Her stepson's locker number is 2291.") < .says)
        #expect(strength(locker, "Yeah my locker number is 2291.") == .says)
        // the thing's own article is no other owner
        #expect(strength(locker, "The locker number: 2291.") == .says)
    }

    /// The reviewer's round 69, a same-words row listed nowhere: the fact's own words in the first person, all in
    /// lower case and with no full stop.
    @Test func theFactInTheFirstPersonInLowerCase() {
        let walk = "He walks 7 kilometres every Sunday."
        #expect(strength(walk, "i walk 7 kilometres every sunday") == .says)
        #expect(strength(walk, "I walk 7 kilometres every Sunday.") == .says)
    }
}

extension HeadingOneTests {
    @Test func thePersonsThingOwnedBySomeoneNoListHolds() {
        let locker = "Her locker number is 2291."
        #expect(strength(locker, "Kerrin's locker number is 2291.") < .says)
        #expect(strength(locker, "The locker number of my stepson is 2291.") < .says)
        #expect(strength(locker, "2291, that's my locker number.") == .says)
    }
}

extension HeadingOneTests {
    @Test func haveIsTheVerbWhenItFollowsThePerson() {
        let exam = "She has a pottery exam at the old granary on Friday."
        #expect(strength(exam, "I have a pottery exam at the old granary on Friday.") == .says)
        #expect(strength(exam, "My cousin has a pottery exam at the old granary on Friday.") < .says)
    }
}

/// Fresh set 7 (written blind after the freeze, then read to fix: spoiled for judging): a third-person possessive
/// before the person's thing is another owner ("Lorcan said his birthday is on…"); and a same-words line in the
/// first person of a small number fact is listed.
extension HeadingOneTests {
    @Test func anotherPossessiveBeforeTheThing() {
        let birthday = "Her birthday is on 14 March."
        #expect(strength(birthday, "Lorcan said his birthday is on 14 March, which is why he's always broke.") < .says)
        #expect(strength(birthday, "Pip, our terrier, has his birthday on 14 March.") < .says)
        #expect(strength(birthday, "My birthday is on 14 March.") == .says)
        #expect(strength(birthday, "Her birthday is on 14 March.") == .says)
    }

    @Test func aSmallNumberFactSaidInTheFirstPerson() {
        let hens = "They keep three hens."
        #expect(strength(hens, "I keep three hens.") == .says)
        #expect(strength(hens, "Our neighbour keeps three hens.") < .says)
    }
}

/// Fresh set 8 (written blind after the freeze, then read to fix: spoiled for judging).
extension HeadingOneTests {
    /// The fact's own "their" before the thing, but someone named before it in the sentence owns it.
    @Test func theFactsOwnPossessiveAfterSomeoneElse() {
        let day = "Their wedding anniversary is on 14 March."
        #expect(strength(day, "Their friends Odo and Pell celebrate their wedding anniversary on 14 March.") < .says)
        #expect(strength(day, "Our wedding anniversary is on 14 March.") == .says)
        #expect(strength(day, "Their wedding anniversary is on 14 March.") == .says)
    }

    /// A row without the fact's verb is judged by what stands before the thing.
    @Test func withoutTheVerbTheThingsOwnerDecides() {
        let piano = "She has piano lessons at half past five on Thursdays."
        #expect(strength(piano, "Ysolde's piano lessons are at half past five on Thursdays, her teacher said.") < .says)
        #expect(strength(piano, "I have piano lessons at half past five on Thursdays.") == .says)
        #expect(strength(piano, "My piano lessons are at half past five on Thursdays.") == .says)
    }

    @Test func aDistanceFactSaidInTheFirstPerson() {
        let run = "He runs 8 kilometres before work."
        #expect(strength(run, "I run 8 kilometres before work.") == .says)
        #expect(strength(run, "My flatmate runs 8 kilometres before work.") < .says)
    }
}

/// Fresh set 9 (written blind after the freeze, then read to fix: spoiled for judging).
extension HeadingOneTests {
    /// The person's pet is their thing too: its owner slot decides, as for any thing of theirs.
    @Test func thePersonsPetOwnedBySomeoneElse() {
        let pet = "His dog is called Pobble."
        #expect(strength(pet, "My cousin's dog is called Pobble too, which gets confusing.") < .says)
        #expect(strength(pet, "Is Wenna's dog called Pobble or Crumb? I always forget.") < .says)
        #expect(strength(pet, "Everyone at the Harrowby kennel club seems to have a dog called Pobble.") < .says)
        #expect(strength(pet, "My dog is called Pobble.") == .says)
        #expect(strength(pet, "His dog is called Pobble.") == .says)
    }

    /// A question with the verb first: its subject is what follows the verb.
    @Test func aQuestionsSubjectFollowsTheVerb() {
        let job = "She is a pharmacist at Delling Street Clinic."
        #expect(strength(job, "Is Tamsin a pharmacist at Delling Street Clinic, or was that her twin?") < .says)
        #expect(strength(job, "I'm a pharmacist at Delling Street Clinic.") == .says)
        #expect(strength(job, "Am I a pharmacist at Delling Street Clinic? Yes, since May.") == .says)
    }
}
