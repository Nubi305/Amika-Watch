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
            let queued = box.file(turn("t\(i)"), macSetUp: false, now: now)
            #expect(!queued)
        }
        #expect(box.isEmpty && box.dropped == 0)
        #expect(box.waitingCount(macPaired: false) == nil)
        let queued = box.file(turn("paired"), macSetUp: true, now: now)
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
        let brain = try source("AmikaPhone/Services/PhoneBrain.swift")
        #expect(brain.contains("guard outbox.file(turn, macSetUp: Self.macSetUp) else { return }"))
        #expect(!brain.contains("outbox.append("))
        #expect(brain.contains("if opened.cleared { PhonePrivateFiles.write(PrivateFiles.outbox, nil) }"))
    }

    private struct Folders: ProtectedFolders {
        func make(_ folder: URL, protection: DataProtection) throws {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        func reprotect(_ folder: URL, protection: DataProtection) throws {}
        func opening(_ file: URL) throws {}
    }

    /// An update from a build that queued with no Mac: the queue goes, and Chat's and her memory's files keep every byte.
    @Test func whatOlderBuildsQueuedIsClearedAndChatAndHerMemoryStay() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("no-mac-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var old = PhoneTurnOutbox()
        for i in 0..<4 { old.append(turn("t\(i)"), now: now) }
        let queue = PrivateFile(folder: folder, name: PrivateFiles.outbox)
        queue.write(try JSONEncoder().encode(old), files: Folders())
        let others = PrivateFiles.all.filter { $0 != PrivateFiles.outbox }
        for name in others { PrivateFile(folder: folder, name: name).write(Data("made-up \(name)".utf8), files: Folders()) }

        let opened = PhoneTurnOutbox.opened(queue.read(), macSetUp: false, now: now)
        #expect(opened.cleared && opened.outbox.isEmpty)
        if opened.cleared { queue.write(nil, files: Folders()) }
        #expect(queue.read() == nil)
        for name in others { #expect(PrivateFile(folder: folder, name: name).read() == Data("made-up \(name)".utf8), "\(name)") }
        #expect(!PhoneTurnOutbox.opened(queue.read(), macSetUp: false, now: now).cleared, "once")
    }

    /// A Mac was set up: its waiting turns stay, also when its key can't be read (before the first unlock).
    @Test func aMacsWaitingTurnsAreNeverCleared() throws {
        var old = PhoneTurnOutbox()
        old.append(turn("a"), now: now)
        let kept = PhoneTurnOutbox.opened(try JSONEncoder().encode(old), macSetUp: true, now: now)
        #expect(!kept.cleared && kept.outbox.pending.map(\.turnId) == ["a"])
        #expect(!PhoneTurnOutbox.opened(nil, macSetUp: false, now: now).cleared, "a file that can't be read clears nothing")
        #expect(BridgePairing.isSetUp(saved: "http://192.168.1.10:8000"))
        #expect(!BridgePairing.isPaired(saved: "http://192.168.1.10:8000", apiKey: ""))
        #expect(!BridgePairing.isSetUp(saved: nil) && !BridgePairing.isSetUp(saved: "  "))
    }

    /// Setup's step 3: once her mind is here only that line shows, never "on its way" or a second "ready" beside it.
    @Test func setupSaysOneSentenceOnceHerMindIsHere() throws {
        let view = try source("AmikaPhone/Onboarding/OnboardingViews.swift")
        #expect(view.contains("StepText(download.ready ? MindDownloadText.ready : OnboardingText.mindChosen)"))
        #expect(view.contains("if !download.ready { MindProgressLine() }"))
        #expect(view.components(separatedBy: "OnboardingText.mindChosen").count == 2)
    }
}
