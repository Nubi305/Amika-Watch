import Foundation
import Testing
@testable import AmikaCore

/// Settings > Her Mind and the turns kept for a Mac, on an iPhone with no Mac paired (the lead, from release-gate's
/// pictures: "Turns waiting for your Mac: 4", and "Bigger brain (M…" in the picker).
@Suite("Her Mind's settings with no Mac paired")
struct NoMacBrainSettingsTests {
    private let now = Date(timeIntervalSince1970: 1_796_252_700)  // 2026-12-02T23:05:00Z
    private func turn(_ id: String) -> PhoneTurn {
        PhoneTurn(turnId: id, sessionId: "phone-\(id)", user: "hi", amika: "hello", at: "2026-12-02T23:00:00Z")
    }
    private func source(_ path: String) throws -> String {
        try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func nothingQueuesForAMacThatIsNotThere() {
        var box = PhoneTurnOutbox()
        for i in 0..<4 {
            let queued = box.file(turn("t\(i)"), macPaired: false, now: now)
            #expect(!queued)
        }
        #expect(box.isEmpty && box.dropped == 0)
        #expect(box.waitingCount(macPaired: false) == nil)
        let queued = box.file(turn("paired"), macPaired: true, now: now)
        #expect(queued && box.waitingCount(macPaired: true) == 1)
        #expect(box.waitingCount(macPaired: false) == nil, "unpaired since: no line")
    }

    /// No Mac paired: no sentence says "your Mac", and none promises it does something.
    @Test func noLineSpeaksOfAMacTheyDoNotHave() {
        for herMind in [true, false] {
            #expect(!BrainSetting.keptLine(herMind: herMind, macPaired: false).contains("Mac"))
            #expect(BrainSetting.keptLine(herMind: herMind, macPaired: true).contains("Mac"))
            for setting in [BrainSetting.auto, .iPhone] {
                #expect(!setting.explanation(herMind: herMind, macPaired: false).contains("Mac"))
            }
            #expect(BrainSetting.mac.explanation(herMind: herMind, macPaired: false).hasPrefix("No Mac is paired"))
        }
    }

    @Test func thePickersWordsAreShortAndStackAtTheAccessibilitySizes() throws {
        #expect(BrainSetting.allCases.allSatisfy { $0.title.count <= 6 })
        let view = try source("AmikaPhone/Views/PhoneBrainViews.swift")
        #expect(view.contains("Text($0.title).tag($0)"))
        #expect(view.contains("if typeSize.isAccessibilitySize {\n            picker.pickerStyle(.inline)"))
    }

    @Test func theAppAsksWhetherAMacIsPaired() throws {
        let view = try source("AmikaPhone/Views/PhoneBrainViews.swift")
        #expect(view.contains("if let waiting = brain.outbox.waitingCount(macPaired: model.macPaired) {"))
        let model = try source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.components(separatedBy: ".file(PhoneTurn(").count - 1 == 2)
        #expect(model.components(separatedBy: "timeZone: .current)), macPaired: macPaired)").count - 1 == 2)
        let brain = try source("AmikaPhone/Services/PhoneBrain.swift")
        #expect(brain.contains("guard outbox.file(turn, macPaired: macPaired) else { return }"))
        #expect(!brain.contains("outbox.append("))
    }
}
