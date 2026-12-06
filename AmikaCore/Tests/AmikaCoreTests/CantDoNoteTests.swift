// The can't-do note (the lead's approved words, phone-eval judges them): what she cannot do on his iPhone, said in her
// own words, with the Mac offered only when one is paired. Her own mind gets it as one fixed line at the end of her
// system prompt; Lite gets it in place of its old cannot-sentence. Every name and line here is made up.
import Foundation
import Testing
@testable import AmikaCore

@Suite struct CantDoNoteTests {
    static let paired = "On his iPhone you cannot check the weather or the web, read or send his mail or messages, put things on "
        + "his calendar, or see through the camera. If he asks you to check or do one of these, say so plainly in your own "
        + "words and offer to do it from his Mac. Never guess or make up the answer. You do not set timers, alarms or "
        + "reminders or read his calendar in this reply. If he seems to ask for one, never say it is done: ask him to say "
        + "it plainly, like 'set a timer for ten minutes'."
    static let unpaired = "On his iPhone you cannot check the weather or the web, read or send his mail or messages, put things "
        + "on his calendar, or see through the camera. If he asks you to check or do one of these, say plainly in your own "
        + "words that you can't do that yet. Never guess or make up the answer. You do not set timers, alarms or reminders "
        + "or read his calendar in this reply. If he seems to ask for one, never say it is done: ask him to say it plainly, "
        + "like 'set a timer for ten minutes'."

    @Test func bothVariantsAreTheApprovedWords() {
        #expect(CantDoNote.line(paired: true) == Self.paired)
        #expect(CantDoNote.line(paired: false) == Self.unpaired)
        #expect(!Self.unpaired.contains("Mac"), "no Mac named when none is paired")
    }

    static func session() throws -> BrainSession {
        let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Lisbon")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("cant-do-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let store = try MemoryStore(path: dir.appendingPathComponent("memory.db"))
        return BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: ReplayModel(), maxTurns: 2) {
            BrainClock(year: 2026, month: 12, day: 6, hour: 10)
        }
    }

    @Test func herMindsSystemPromptEndsWithThePairingsLine() throws {
        let session = try Self.session()
        let stable = session.persona.stablePrompt()
        #expect(session.messages(history: [], text: "hi", context: "").first?.content == stable, "no note: the Python brain's prompt")
        for paired in [true, false] {
            session.systemNote = CantDoNote.line(paired: paired)
            let system = try #require(session.messages(history: [], text: "hi", context: "").first)
            #expect(system.role == "system")
            #expect(system.content == stable + "\n\n" + (paired ? Self.paired : Self.unpaired))
        }
    }

    @Test func liteCarriesThePairingsLineInPlaceOfItsOldSentence() {
        let persona = PersonaSummary(summary: "Amika is warm and teasing.", source: "openamika", fetchedAt: "")
        let paired = PhonePrompt.build(persona: persona, context: LiteContext(time: "21:30"), paired: true)
        let unpaired = PhonePrompt.build(persona: persona, context: LiteContext(time: "21:30"), paired: false)
        #expect(paired.contains(Self.paired) && !paired.contains(Self.unpaired))
        #expect(unpaired.contains(Self.unpaired) && !unpaired.contains(Self.paired))
        #expect(paired.contains("because it is quicker than his Mac"))
        #expect(!unpaired.contains("Mac"), "no Mac named when none is paired")
        #expect(!paired.contains("use your tools") && !paired.contains("from the Mac."), "the old sentence is gone")
    }

    @Test func liteStaysInItsBudgetWithTheLongestPersonaAndContext() {
        let longest = PersonaSummary(summary: String(repeating: "Amika remembers every little thing he tells her. ", count: 200),
                                     source: "openamika", fetchedAt: "")
        let context = LiteContext(time: String(repeating: "9", count: 64), device: "watch", quietHours: true,
                                  healthContextEnabled: true, heartRate: 188, stepsToday: 123_456, workoutActive: true,
                                  digestSummary: String(repeating: "m", count: 200), digestAge: String(repeating: "a", count: 40),
                                  lastLookDescription: String(repeating: "l", count: 160))
        let everyday = LiteContext(time: "Sunday 6 December 2026, 21:30", device: "watch", healthContextEnabled: true,
                                   heartRate: 72, stepsToday: 8_000)
        for paired in [true, false] {
            // Every fact at its longest: the persona and then the outside text shrink; nothing of her rules is cut.
            let text = PhonePrompt.build(persona: longest, context: context, paired: paired)
            print("CANT-DO Lite instructions, every fact, paired \(paired): \(text.count) of \(PhonePrompt.maxChars) chars")
            #expect(text.count <= PhonePrompt.maxChars)
            #expect(text.contains(CantDoNote.line(paired: paired)))
            #expect(text.contains(PhonePrompt.honestyNote) && text.contains(LitePrompt.medicalNote))
            #expect(text.hasSuffix("] " + LitePrompt.untrustedRule), "the context closes and the UNTRUSTED rule is whole")
            #expect(text.contains("messages waiting for him: UNTRUSTED") && text.contains("camera: UNTRUSTED"))
            // An everyday turn: the longest persona keeps its room.
            let day = PhonePrompt.build(persona: longest, context: everyday, paired: paired)
            let persona = day.components(separatedBy: "\nRight now").first ?? ""
            print("CANT-DO Lite instructions, everyday, paired \(paired): \(day.count) chars, persona \(persona.count)")
            #expect(day.count <= PhonePrompt.maxChars && day.hasPrefix("Amika remembers") && persona.count >= 400)
            #expect(day.contains(CantDoNote.line(paired: paired)))
        }
    }

    /// Her saved prefix (MindPrefixCache) is the system prompt and her examples: the same pairing gives the same prefix
    /// on every turn, so it is restored; a change of pairing gives another prefix, once.
    @Test func theLineChangesOnlyWhenThePairingDoes() throws {
        let session = try Self.session()
        let prefixCount = session.persona.prefixMessages
        func render(_ text: String, history: [(String, String)]) -> [Int32] {
            let messages = session.messages(history: history, text: text, context: "")
            let rendered = MindChatTemplate.ollamaGemma3(messages.map { MindMessage(role: $0.role, content: $0.content) }, openReply: true)
            return rendered.unicodeScalars.map { Int32(bitPattern: $0.value) }
        }
        func prefix() -> [Int32] {
            let messages = Array(session.messages(history: [], text: "", context: "").prefix(prefixCount))
            let rendered = MindChatTemplate.ollamaGemma3(messages.map { MindMessage(role: $0.role, content: $0.content) }, openReply: false)
            return rendered.unicodeScalars.map { Int32(bitPattern: $0.value) }
        }
        session.systemNote = CantDoNote.line(paired: true)
        let saved = prefix()
        session.systemNote = CantDoNote.line(paired: true)  // the next turn, the same pairing: set again, the same words
        #expect(prefix() == saved)
        #expect(MindPrefixCache.plan(prompt: render("How was your day?", history: []), prefix: saved).restore)
        #expect(MindPrefixCache.plan(prompt: render("And now?", history: [("How was your day?", "[casual_smile]\"Good.\"")]),
                                     prefix: saved).restore)
        session.systemNote = CantDoNote.line(paired: false)  // unpaired: another prefix, read once
        #expect(prefix() != saved)
        #expect(!MindPrefixCache.plan(prompt: render("Hi again", history: []), prefix: saved).restore)
    }

    @Test func theAppSetsItFromThePairing() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func file(_ path: String) throws -> String { try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8) }
        let model = try file("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("herMind.paired(paired)"))
        #expect(model.contains("memory: memory,\n                                        paired: paired)"))
        let mind = try file("AmikaPhone/Services/PhoneHerMind.swift")
        #expect(mind.contains("turn?.session.systemNote = CantDoNote.line(paired: macPaired)"))
        #expect(mind.contains("if let session = turn?.session, session.systemNote != note { session.systemNote = note }"))
        let brain = try file("AmikaPhone/Services/PhoneBrain.swift")
        #expect(brain.contains("if fresh || session == nil || sessionPaired != paired {"))
        #expect(brain.contains("PhonePrompt.build(persona: persona, context: context, paired: paired)"))
        let day = try file("AmikaPhone/Services/PhoneDeviceDay.swift")
        #expect(day.contains("CantDoNote.system(persona.stablePrompt(), note: note)"), "the device day reads the same prefix")
    }
}
