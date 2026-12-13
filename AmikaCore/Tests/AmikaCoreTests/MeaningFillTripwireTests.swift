import Foundation
import Testing
@testable import AmikaCore

/// The lead's tripwire (docs/MEANING.md, "Keep her memory and the vectors"): "Keep her memory" exports a copy of the
/// store, and until MemoryStore.exportMemory blanks `facts.vec` in that copy (`UPDATE facts SET vec = NULL`, beside
/// `DROP TABLE IF EXISTS owed`), nothing may make vectors: no app or core source calls MeaningNear.fill and none writes
/// a vector into `facts.vec`. Today nothing does, so an export holds none. This fails the day one appears first.
@Suite("Meaning vectors are not made until the export blanks them")
struct MeaningFillTripwireTests {
    static let landFirst = "land the export line first: phone-memory's `try copy.query(\"UPDATE facts SET vec = NULL\")` "
        + "in MemoryStore.exportMemory, beside `DROP TABLE IF EXISTS owed`, with its tests (an export holds no vec bytes; "
        + "after a restore every vec is NULL; the export's size does not grow with a filled store); then this passes"

    /// Lines of code (comments left out) that make or store a meaning vector: a call of MeaningNear's fill (awaited,
    /// or in a file that names the ranker), or an SQL write of a value other than NULL into `vec`.
    static func makesVectors(_ text: String) -> [Int] {
        let namesRanker = ["MeaningNear", "PhoneMeaning.near", "follows.near"].contains { text.contains($0) }
        var hits: [Int] = []
        for (n, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let code = String(MeaningOneGateTests.code(line))
            let awaitedFill = code.range(of: #"await\b.*\.fill\("#, options: .regularExpression) != nil
            let rankerFill = namesRanker && code.range(of: #"\.fill\(\s*[a-z\[]"#, options: .regularExpression) != nil
            let vecWrite = code.range(of: #"(?i)\bset\s+vec\s*=\s*(?!null\b)"#, options: .regularExpression) != nil
                || code.range(of: #"(?i)\bvec\s*=\s*\?"#, options: .regularExpression) != nil
            if awaitedFill || rankerFill || vecWrite { hits.append(n + 1) }
        }
        return hits
    }

    /// Whether exportMemory's body blanks the vectors in the copy it writes.
    static func exportBlanksVectors(_ store: String) -> Bool {
        guard let start = store.range(of: "func exportMemory") else { return false }
        let rest = store[start.upperBound...]
        let end = rest.range(of: "\n    public func ")?.lowerBound ?? rest.range(of: "\n    func ")?.lowerBound ?? rest.endIndex
        return rest[..<end].contains("UPDATE facts SET vec = NULL")
    }

    @Test func nothingMakesVectorsWhileTheExportCarriesThem() throws {
        let store = try String(contentsOf: MeaningOneGateTests.root
            .appendingPathComponent("AmikaCore/Sources/AmikaCore/MemoryStore.swift"), encoding: .utf8)
        if Self.exportBlanksVectors(store) { return }  // the export blanks them: vectors may be made
        var makers: [String] = []
        for (path, text) in MeaningOneGateTests.swiftFiles() where !path.hasSuffix("/MeaningRank.swift") {
            makers += Self.makesVectors(text).map { "\(path):\($0)" }
        }
        #expect(makers.isEmpty, "meaning vectors are made at \(makers), but Keep her memory would export them: \(Self.landFirst)")
    }

    /// The tripwire trips on made-up callers and passes the code that is in the app today.
    @Test func theTripwireSeesAFillAndAVectorWriteAndNothingElse() {
        #expect(Self.makesVectors("let n = try await PhoneMeaning.near?.fill(texts)") == [1])
        #expect(Self.makesVectors("let near: MeaningNear\n_ = try await near.fill(rows.map(\\.text), save: keep)") == [2])
        #expect(Self.makesVectors("try write(\"UPDATE facts SET vec = ? WHERE key = ? AND text = ?\", args)") == [1])
        #expect(Self.makesVectors("Capsule().fill(Color.pink)\nRectangle().fill(.background)").isEmpty)  // SwiftUI's fill
        #expect(Self.makesVectors("try write(\"UPDATE facts SET text = ?, vec = NULL WHERE key = ?\", a)").isEmpty)
        #expect(Self.makesVectors("// its write is `UPDATE facts SET vec = ? WHERE key = ?`").isEmpty)  // a comment
        let blanks = "    func exportMemory(to url: URL) throws {\n        try copy.query(\"DROP TABLE IF EXISTS owed\")\n"
            + "        try copy.query(\"UPDATE facts SET vec = NULL\")\n    }\n    func other() {}"
        #expect(Self.exportBlanksVectors(blanks))
        #expect(!Self.exportBlanksVectors("    func exportMemory() {}\n    func other() { \"UPDATE facts SET vec = NULL\" }"))
    }
}
