import Foundation
import Testing
@testable import AmikaCore

/// her-morning step 5: per Focus, how much she speaks first.
@Suite("A Focus says how much she speaks first")
struct FocusVoiceTests {
    /// What iOS does with a notification: NOT (criteria IN held). One with no criteria always passes.
    func reaches(_ kind: ProactiveKind, _ voice: FocusVoice) -> Bool {
        FocusVoice.criteria(kind).map { !voice.held.contains($0) } ?? true
    }

    @Test("Everything, only what they asked for, or nothing")
    func levels() {
        let asked: Set<ProactiveKind> = [.asked, .herNoteAsked, .habit, .leave, .routine]
        for kind in ProactiveKind.allCases where kind != .checkIn {
            #expect(reaches(kind, .all) && reaches(kind, .remindersOnly) == asked.contains(kind) && !reaches(kind, .nothing), "\(kind)")
            #expect(FocusVoice.allCases.allSatisfy { $0.allows(kind) == reaches(kind, $0) })
        }
        #expect(FocusVoice.all.held.isEmpty)
    }

    @Test("The fixed check-in is never held (R-2200), and has nothing a Focus could name")
    func checkIn() {
        #expect(FocusVoice.criteria(.checkIn) == nil)
        for voice in FocusVoice.allCases { #expect(voice.allows(.checkIn) && reaches(.checkIn, voice)) }
    }

    @Test("Only her own lines are marked: the reminders, timers and alarms they set never are")
    func theirs() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AmikaPhone")
        var marking: [String] = []
        for case let url as URL in try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)) where url.pathExtension == "swift" {
            if try String(contentsOf: url, encoding: .utf8).contains("filterCriteria =") { marking.append(url.lastPathComponent) }
        }
        #expect(marking == ["PhoneProactive.swift"])
        let filter = try String(contentsOf: app.appendingPathComponent("Intents/HerFocusFilter.swift"), encoding: .utf8)
        #expect(filter.contains("\"NOT (SELF IN %@)\", speaks.voice.held"))
    }
}
