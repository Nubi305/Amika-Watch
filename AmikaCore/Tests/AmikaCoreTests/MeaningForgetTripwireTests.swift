import Foundation
import Testing
@testable import AmikaCore

/// The second tripwire (docs/MEANING.md, the wiring): the vectors meaning keeps in memory are his words in another form,
/// so the day the app starts making or seeding them, Delete All and a memory import must drop them. It fails while any
/// app source calls PhoneMeaning's proposer, afterTurn or atLaunch (or makes or seeds vectors itself, outside
/// PhoneMeaning.swift) and PhoneModel's Delete All does not call `PhoneMeaning.forgetAll()` after
/// `PhoneHerMind.shared.wipe()` (in wipeThisPhone, Delete All's wipe of this iPhone), or its memoryReplaced() does not call it; and while PhoneMeaning.forgetAll does not end
/// the fill and drop the ranker's vectors.
@Suite("Meaning vectors go with Delete All once anything makes them")
struct MeaningForgetTripwireTests {
    /// Lines (comments left out) that start meaning work: a call of PhoneMeaning's entries, a ranker's fill or seed.
    static func startsMeaning(_ text: String) -> [Int] {
        var hits: [Int] = []
        for (n, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let code = String(MeaningOneGateTests.code(line))
            let entry = code.range(of: #"PhoneMeaning\.(proposer|afterTurn|atLaunch)\("#, options: .regularExpression) != nil
            // a ranker's seed is an instance's (`near.seed(…)`); a type's static seed (memory-see's
            // `MemoryScreenSeed.seed(store, …)`, made-up facts for the UI tests) makes no vector
            let seed = code.range(of: #"(^|[^A-Za-z0-9_])[a-z_][A-Za-z0-9_]*\??\.seed\(\s*[a-z\[]"#, options: .regularExpression) != nil
            if entry || seed { hits.append(n + 1) }
        }
        return hits + MeaningFillTripwireTests.makesVectors(text).filter { !hits.contains($0) }
    }

    /// The body of `func name` in `text` (to the next declaration at the same indent), or nil.
    static func body(of name: String, in text: String) -> Substring? {
        guard let start = text.range(of: "func \(name)") else { return nil }
        let rest = text[start.upperBound...]
        let ends = ["\n    func ", "\n    private func ", "\n    static func ", "\n    @MainActor func ", "\n    /// "]
        let end = ends.compactMap { rest.range(of: $0)?.lowerBound }.min() ?? rest.endIndex
        return rest[..<end]
    }

    /// What PhoneModel.swift lacks for meaning's vectors to go with Delete All and a memory import, in plain words
    /// (phone-turn meets this): [] when nothing is missing.
    static func missingForgets(_ model: String) -> [String] {
        var missing: [String] = []
        if let wipe = body(of: "wipeThisPhone", in: model), let at = wipe.range(of: "PhoneHerMind.shared.wipe()") {
            if !wipe[at.upperBound...].contains("PhoneMeaning.forgetAll()") {
                missing.append("AmikaPhone/Models/PhoneModel.swift, func wipeThisPhone (Delete All): add `PhoneMeaning.forgetAll()` "
                               + "on the line after `await PhoneHerMind.shared.wipe()`")
            }
        } else {
            missing.append("AmikaPhone/Models/PhoneModel.swift: no `func wipeThisPhone` calling `PhoneHerMind.shared.wipe()` found; "
                           + "Delete All must call `PhoneMeaning.forgetAll()` after her memory's files go (update this tripwire if it moved)")
        }
        if let replaced = body(of: "memoryReplaced", in: model) {
            if !replaced.contains("PhoneMeaning.forgetAll()") {
                missing.append("AmikaPhone/Models/PhoneModel.swift, func memoryReplaced (a memory import): add `PhoneMeaning.forgetAll()` "
                               + "beside `PhoneCrisisScreen.shared.forget()`")
            }
        } else {
            missing.append("AmikaPhone/Models/PhoneModel.swift: no `func memoryReplaced` found (update this tripwire if it moved)")
        }
        return missing
    }

    static func deleteAllForgets(_ model: String) -> Bool { missingForgets(model).isEmpty }

    /// Whether PhoneMeaning.forgetAll ends the fill and drops the ranker's vectors.
    static func forgetAllForgets(_ meaning: String) -> Bool {
        guard let forget = body(of: "forgetAll", in: meaning) else { return false }
        return forget.contains(".cancel()") && forget.contains(".forgetAll()")
    }

    @Test func meaningIsStartedOnlyWithDeleteAllForgettingIt() throws {
        var starts: [String] = []
        for (path, text) in MeaningOneGateTests.swiftFiles() where path.hasPrefix("AmikaPhone/") && !path.hasSuffix("/PhoneMeaning.swift") {
            starts += Self.startsMeaning(text).map { "\(path):\($0)" }
        }
        if starts.isEmpty { return }  // nothing starts meaning work: nothing is kept to forget
        let root = MeaningOneGateTests.root
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let meaning = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneMeaning.swift"), encoding: .utf8)
        for line in Self.missingForgets(model) {
            let message = "Meaning's vectors would outlive Delete All: meaning work starts at \(starts.joined(separator: ", ")), but \(line) "
                + "(docs/meaning-hooks/3-phone-turn-app-lines.md)."
            Issue.record(Comment(rawValue: message))
        }
        #expect(Self.forgetAllForgets(meaning), "AmikaPhone/Services/PhoneMeaning.swift, func forgetAll: it must cancel the fill (`.cancel()`) and call the ranker's `forgetAll()`")
    }

    /// The tripwire trips on made-up callers and a Delete All without the line, and passes one with it.
    @Test func theTripwireSeesCallersAndTheMissingLine() {
        #expect(Self.startsMeaning("turn = BrainOnIPhone.turn(store: s, proposer: PhoneMeaning.proposer(store: s)) {") == [1])
        #expect(Self.startsMeaning("if let store { PhoneMeaning.afterTurn(store: store) }") == [1])
        #expect(Self.startsMeaning("near.seed(kept)") == [1])
        #expect(Self.startsMeaning("self.near?.seed([text: v])") == [1])
        #expect(Self.startsMeaning("try? MemoryScreenSeed.seed(store, now: Date().timeIntervalSince1970)").isEmpty)
        #expect(Self.startsMeaning("// PhoneMeaning.atLaunch(store: store) later").isEmpty)  // a comment
        #expect(Self.startsMeaning("PhoneMeaning.forgetAll()\nlet seedling = Seed()").isEmpty)
        let with = """
                private func wipeThisPhone() async -> String? {
                    await PhoneHerMind.shared.wipe()
                    PhoneMeaning.forgetAll()
                }
                func memoryReplaced() {
                    PhoneMeaning.forgetAll()
                }
            """
        #expect(Self.deleteAllForgets(with))
        #expect(!Self.deleteAllForgets(with.replacingOccurrences(of: "    }\n    func memoryReplaced() {\n        PhoneMeaning.forgetAll()",
                                                                  with: "    }\n    func memoryReplaced() {")))
        let before = "    private func wipeThisPhone() async {\n        PhoneMeaning.forgetAll()\n        await PhoneHerMind.shared.wipe()\n    }\n"
            + "    func memoryReplaced() {\n        PhoneMeaning.forgetAll()\n    }"
        #expect(!Self.deleteAllForgets(before))  // before the store's files go, a fill could still save into them
        let none = "    private func wipeThisPhone() async {\n        await PhoneHerMind.shared.wipe()\n    }\n"
            + "    func memoryReplaced() {\n        PhoneMeaning.forgetAll()\n    }"
        #expect(Self.missingForgets(none).count == 1 && Self.missingForgets(none)[0].contains("func wipeThisPhone (Delete All)"))
        #expect(Self.forgetAllForgets("    static func forgetAll() {\n        fill?.cancel()\n        near?.forgetAll()\n    }"))
        #expect(!Self.forgetAllForgets("    static func forgetAll() {\n        near?.forgetAll()\n    }"))
    }
}
