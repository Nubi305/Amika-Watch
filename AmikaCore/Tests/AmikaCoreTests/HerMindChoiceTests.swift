import Foundation
import Testing
@testable import AmikaCore

/// Settings > Her mind (mind-up): the person chooses her current mind or the new one; the default stays the current
/// one, and a choice never leaves her without a mind the build can fetch.
@Suite("Her mind: current or new, as the person chooses (mind-up)")
struct HerMindChoiceTests {
    static func entry(_ id: String, sha: Character, size: Int, pending: Bool? = nil, role: String = "mind") -> PhoneModelEntry {
        PhoneModelEntry(id: id, name: id, role: role, version: "v", licence: "Apache-2.0",
                        licenceURL: "https://huggingface.co/x/\(id)", delivery: .downloaded, pending: pending,
                        files: [PhoneModelFile(local: "\(id)/model.gguf", url: "https://huggingface.co/x/\(id).gguf",
                                               sha256: String(repeating: sha, count: 64), size: size)])
    }

    static let current = entry(PhoneModelEntry.mindID, sha: "a", size: 2_489_757_856)
    static let new = entry(PhoneModelEntry.mindNewID, sha: "b", size: 6_975_879_296)

    static func manifest(_ models: [PhoneModelEntry]) -> PhoneModelManifest {
        PhoneModelManifest(allowedHosts: ["huggingface.co"], models: models)
    }

    func defaults() -> UserDefaults {
        let name = "her-mind-choice-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func theDefaultIsHerCurrentMind() {
        #expect(HerMindChoice.defaultChoice == .current)
        #expect(HerMindChoice.stored(defaults()) == .current)
    }

    @Test func aChoiceIsKeptAndAnUnknownOneReadsAsTheDefault() {
        let d = defaults()
        HerMindChoice.new.store(d)
        #expect(HerMindChoice.stored(d) == .new)
        HerMindChoice.current.store(d)
        #expect(HerMindChoice.stored(d) == .current)
        d.set("bigger", forKey: HerMindChoice.key)
        #expect(HerMindChoice.stored(d) == .current)
    }

    @Test func eachChoiceGivesItsOwnFile() {
        let m = Self.manifest([Self.current, Self.new])
        #expect(m.mind(for: .current) == Self.current)
        #expect(m.mind(for: .new) == Self.new)
        #expect(m.mind == Self.current)  // what every caller that does not ask reads: unchanged
        #expect(m.mind(for: .new)?.files.first?.local != m.mind(for: .current)?.files.first?.local)
    }

    @Test func newFallsBackToCurrentWhenTheBuildHasNoNewMind() {
        #expect(Self.manifest([Self.current]).mind(for: .new) == Self.current)
        #expect(Self.manifest([Self.current, Self.entry(PhoneModelEntry.mindNewID, sha: "b", size: 1, pending: true)]).mind(for: .new) == Self.current)
        #expect(Self.manifest([Self.current, Self.entry(PhoneModelEntry.mindNewID, sha: "b", size: 1, role: "voice")]).mind(for: .new) == Self.current)
        #expect(Self.manifest([]).mind(for: .new) == nil)
    }

    @Test func settingsOffersAChoiceOnlyWhenBothMindsAreThere() {
        #expect(HerMindChoice.offered(by: Self.manifest([Self.current, Self.new])) == [.current, .new])
        #expect(HerMindChoice.offered(by: Self.manifest([Self.current])).isEmpty)
        #expect(HerMindChoice.offered(by: Self.manifest([Self.new])).isEmpty)
        #expect(HerMindChoice.offered(by: nil).isEmpty)
    }

    @Test func theShippedManifestPinsTheNewMindAndKeepsTheCurrentOne() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: repo.appendingPathComponent("PhoneModels/phone_models.json"))
        let m = try JSONDecoder().decode(PhoneModelManifest.self, from: data)
        let current = try #require(m.mind(for: .current))
        let new = try #require(m.mind(for: .new))
        #expect(current.id == PhoneModelEntry.mindID)
        #expect(current.files.first?.sha256 == "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863")
        #expect(new.id == PhoneModelEntry.mindNewID)
        #expect(new.licence == "Apache-2.0")
        let file = try #require(new.files.first)
        #expect(file.sha256 == "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b")
        #expect(file.size == 6_975_879_296)
        #expect(m.isFetchable(file))
        #expect(file.local != current.files.first?.local)
        #expect(HerMindChoice.offered(by: m) == [.current, .new])
    }

    @Test func settingsNamesEachMindWithItsRealSize() {
        #expect(HerMindChoiceText.line(.current, entry: Self.current) == "Current, 2.5 GB")
        let pinned = Self.entry(PhoneModelEntry.mindNewID, sha: "b", size: 6_975_879_296)
        #expect(HerMindChoiceText.line(.new, entry: pinned) == "New, 7.0 GB")
        var named = pinned
        named.files[0].sha256 = "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b"
        #expect(HerMindChoiceText.line(.new, entry: named) == "New: Gemma 4 12B, 7.0 GB")
        #expect(HerMindChoiceText.line(.new, entry: nil) == nil)
        #expect(HerMindChoiceText.footer.contains("not been measured"))
    }

    @Test func eachMindIsCheckedAgainstItsOwnMeasuredMemory() {
        let g12 = "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b"
        #expect(MindMemory.needed(forMindSHA256: "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863")
            == MindMemory.needed)
        #expect(MindMemory.needed(forMindSHA256: g12) == 7_816_986_624)
        #expect(MindMemory.needed(forMindSHA256: g12.uppercased()) == 7_816_986_624)
        #expect(MindMemory.needed(forMindSHA256: "not-measured") == MindMemory.needed, "a file not measured: the old bar")
        #expect(MindMemory.needed(forMindSHA256: nil) == MindMemory.needed)

        var new = Self.entry(PhoneModelEntry.mindNewID, sha: "b", size: 6_975_879_296)
        new.files[0].sha256 = g12
        // 5 GB is enough for Gemma 3 4B and too little for the 12B: only the 12B warns.
        #expect(HerMindChoiceText.memoryLine(entry: Self.current, availableBytes: 5_000_000_000) == nil)
        let line = HerMindChoiceText.memoryLine(entry: new, availableBytes: 5_000_000_000)
        #expect(line?.contains(SetupBytes.text(7_816_986_624)) == true)
        #expect(line?.contains(SetupBytes.text(5_000_000_000)) == true)
        #expect(HerMindChoiceText.memoryLine(entry: new, availableBytes: 8_000_000_000) == nil)
        #expect(HerMindChoiceText.memoryLine(entry: new, availableBytes: nil) == nil, "no reading: no warning here")
        #expect(HerMindChoiceText.memoryLine(entry: new, availableBytes: 0) == nil)
        new.files = []
        #expect(HerMindChoiceText.memoryLine(entry: new, availableBytes: 2_000_000_000)?
            .contains(SetupBytes.text(Int64(MindMemory.needed))) == true)
    }

    @Test func theNewMindLoadsOnlyWithItsMeasuredMemoryFree() {
        let g12 = "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b"
        let gemma3 = "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863"
        #expect(MindLoadGuard.verdict(sha256: g12, availableBytes: 5_000_000_000)
            == .stayOnCurrent(needed: 7_816_986_624, available: 5_000_000_000))
        #expect(MindLoadGuard.verdict(sha256: g12.uppercased(), availableBytes: 5_000_000_000) != .load)
        #expect(MindLoadGuard.verdict(sha256: g12, availableBytes: 7_816_986_624) == .load)
        // No reading, or a reading of 0, never loads the 12B (the review's SHOULD).
        #expect(MindLoadGuard.verdict(sha256: g12, availableBytes: nil) == .stayOnCurrent(needed: 7_816_986_624, available: 0))
        #expect(MindLoadGuard.verdict(sha256: g12, availableBytes: 0) == .stayOnCurrent(needed: 7_816_986_624, available: 0))
        #expect(MindLoadGuard.line(needed: 7_816_986_624, available: 0).contains("didn't say how much memory"))
        // Her current mind, or a file with no measured peak, is never held back by the guard, even short (D-1514).
        #expect(MindLoadGuard.verdict(sha256: gemma3, availableBytes: 1_000_000_000) == .load)
        #expect(MindLoadGuard.verdict(sha256: gemma3, availableBytes: nil) == .load)
        #expect(MindLoadGuard.verdict(sha256: "00", availableBytes: 0) == .load)
        let line = MindLoadGuard.line(needed: 7_816_986_624, available: 5_000_000_000)
        #expect(line.contains(SetupBytes.text(7_816_986_624)) && line.contains(SetupBytes.text(5_000_000_000)))
        #expect(line.contains("went back to her current mind"))
    }

    @Test func whySheSteppedBackOutlivesARelaunchAndDeleteAllForgetsTheChoice() throws {
        let defaults = try #require(UserDefaults(suiteName: "mind-up-\(UUID().uuidString)"))
        MindLoadGuard.storeNote("short", defaults)
        HerMindChoice.new.store(defaults)
        #expect(MindLoadGuard.storedNote(defaults) == "short", "read back as a relaunch would")
        HerMindChoice.forget(defaults)
        #expect(HerMindChoice.stored(defaults) == .current)
        #expect(MindLoadGuard.storedNote(defaults) == nil)
    }

    /// review-63 MUST 3: her checkup reads only the chosen mind's file, so someone with one mind's file reads it as good.
    @Test func herCheckupReadsOnlyTheChosenMindsFile() {
        let voice = Self.entry("kokoro", sha: "c", size: 10, role: "voice")
        let m = Self.manifest([Self.current, Self.new, voice])
        #expect(m.checkupFiles(role: "mind", chosenMindID: PhoneModelEntry.mindID).map(\.sha256) == [String(repeating: "a", count: 64)])
        #expect(m.checkupFiles(role: "mind", chosenMindID: PhoneModelEntry.mindNewID).map(\.sha256) == [String(repeating: "b", count: 64)])
        #expect(m.checkupFiles(role: "mind", chosenMindID: "release-probe").map(\.sha256) == [String(repeating: "a", count: 64)])
        #expect(m.checkupFiles(role: "mind", chosenMindID: nil).count == 1)
        #expect(m.checkupFiles(role: "voice", chosenMindID: PhoneModelEntry.mindNewID).count == 1)
    }
}
