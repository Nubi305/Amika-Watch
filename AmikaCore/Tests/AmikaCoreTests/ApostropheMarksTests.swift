import Foundation
import Testing
@testable import AmikaCore

/// Round 15, the lead's call: every rule of her memory reads his words with their apostrophe marks straightened, at one
/// entry (MemoryRules.straight, inside PyRegex); what she keeps stays as he wrote it. The same cases as
/// test_memory_life.py. Made-up text only.
struct ApostropheMarksTests {
    static let diet = ["I can’t eat gluten.", "I can´t eat mushrooms.", "I don`t eat pork.", "I can‘t eat shellfish.", "I won´t touch dairy."]
    static let dislike = ["I can´t stand olives.", "I don`t like coriander.", "I can‘t bear raw onion.", "I don´t like mushrooms.",
                          "Cheese doesn`t agree with me."]
    static let distress = ["I can’t take it anymore.", "I don´t want to be here anymore.", "I can`t go on.", "I can‘t do this anymore.",
                           "I don´t want to live."]

    @Test(arguments: diet + dislike)
    func whatHeCannotEatIsReadWhateverMarkHeTypes(said: String) {
        #expect(MemoryRules.isDiet(said))
        #expect(MemoryRules.dietRank(said) == (Self.dislike.contains(said) ? 1 : 0))
    }

    @Test(arguments: distress)
    func wordsOfCrisisAreReadWhateverMarkHeTypes(said: String) {
        #expect(MemoryRules.distress.test(said))
    }

    @Test(arguments: ["I cant eat gluten.", "I dont eat pork.", "I wont touch dairy.", "Cheese doesnt agree with me.",
                      "I cant go on.", "I dont want to live."])
    func theSameWithoutAnApostrophe(said: String) {
        #expect(MemoryRules.isDiet(said) || MemoryRules.distress.test(said))
    }

    @Test func whatSheKeepsStaysAsHeWroteIt() {
        let work = MemoryRules.factsFrom("I work at Joe’s Café.").map(\.text)
        #expect(work.contains("About their work, they said: \"I work at Joe’s Café\""), "\(work)")
        #expect(MemoryRules.factsFrom("I can’t eat gluten.").map(\.text).contains("They said: \"I can’t eat gluten.\""))
        #expect(MemoryRules.work.search("I work at Joe’s Café")?.group(1) == "Joe’s Café")
        #expect(MemoryRules.straight("I can’t, I won´t, I don`t, I‘m, Iʼm") == "I can't, I won't, I don't, I'm, I'm")
    }
}

/// The learn call (about_him.py): his words read straightened at its entry, the same cases as test_memory_life.py.
struct ApostropheMarksLearnTests {
    @Test(arguments: ["He's", "He’s", "Hes", "He´s"])
    func theLearnCallReadsAPronounWhateverMarkHeTypes(he: String) {
        let said = "Nora has a baby boy called Leo. \(he) eight months old."
        #expect(MemoryLearnCall.aboutHim("He is eight months old.", said: said) == "Leo is eight months old.")
    }

    @Test func theLearnCallGivesBackHisOwnCharacters() {
        let said = "My friend Sean O’Neil plays guitar in a covers band."
        #expect(MemoryLearnCall.aboutHim("He plays guitar in a covers band.", said: said) == "His friend Sean O’Neil plays guitar in a covers band.")
        #expect(MemoryLearnCall.aboutHim("He is married.", said: "I’m married, ten years in May.") == "He is married.")
    }
}

/// PyRegex gives back his own characters at the straightened match's offsets: each mark maps one code point and one
/// UTF-16 unit to one, as in memory.py.
struct ApostropheMarksOffsetsTests {
    @Test func eachMarkIsOneCharacterAsTheApostropheIs() {
        #expect(MemoryRules.marks.count == 10)
        for c in MemoryRules.marks {
            let s = String(Character(c))
            #expect(s.unicodeScalars.count == 1 && s.utf16.count == 1 && (s as NSString).length == 1 && MemoryRules.straight(s) == "'")
        }
        let text = MemoryRules.marks.map { "I\(Character($0))m" }.joined() + "😀 e\u{0301}"
        let straight = MemoryRules.straight(text)
        #expect(straight.utf16.count == text.utf16.count && straight.unicodeScalars.count == text.unicodeScalars.count
                && (straight as NSString).length == (text as NSString).length)
    }
}

/// The judge's rule vectors found BrainWords (her turn's copy of memory.py's stem and words) still read the marks as
/// letters: it straightens at the same entry now, and says what MemoryRules says.
struct ApostropheMarksBrainWordsTests {
    @Test(arguments: ["\u{2019}ca\u{2060}ts", "\u{3002}glass\u{2019}", "I\u{2019}'?m", "Stoppe\u{2018}d", "Leo\u{2019}s", "dogs\u{00B4}"])
    func herTurnsStemIsMemorysStem(word: String) {
        #expect(BrainWords.stem(word) == MemoryRules.stem(word))
        #expect(BrainWords.stem(word) == BrainWords.stem(MemoryRules.straight(word)))
    }

    @Test func herTurnsStemsAreMemorysStemsWhateverMarkHeTypes() {
        for mark in MemoryRules.marks.map(String.init) {
            let said = "\u{1F600}Stoppe\(mark)d water well, Leo\(mark)s dog\(mark)s not still!?"
            #expect(BrainWords.stems(said) == MemoryRules.stems(said), "mark \(mark)")
            #expect(BrainWords.stems(said) == BrainWords.stems(said.replacingOccurrences(of: mark, with: "'")), "mark \(mark)")
        }
    }
}
