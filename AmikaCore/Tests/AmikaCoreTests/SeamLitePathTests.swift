import Foundation
import Testing
@testable import AmikaCore

// Seams on the Amika Lite path (docs/SEAMS.md). Lite was built on one branch; the medical note (spec 18.2), the
// who-speaks rule (D-57), the iPhone's own Talk and typed turns (v1.5) and Delete All on others. Each test puts the
// two real pieces together: the rule, and what the iPhone does with a reply it made itself.

@Suite("Seam: every rule on a reply the iPhone made itself (Amika Lite)")
struct SeamLitePathTests {
    static let repo = DeleteAllTests.repo

    // MARK: the medical rule (bridge/medical.py) and Lite

    struct Labelled: Decodable {
        struct Item: Decodable { var text: String; var kind: String }
        var items: [Item]
    }

    @Test func theiPhonesMedicalRuleGivesTheBridgesAnswerOnTheBridgesLabelledSet() throws {
        let url = Self.repo.appendingPathComponent("amika-watch-bridge/tests/data/medical_labelled.json")
        let labelled = try JSONDecoder().decode(Labelled.self, from: Data(contentsOf: url))
        #expect(MedicalRule.allPatternsCompile && labelled.items.count >= 60)
        for item in labelled.items { #expect(MedicalRule.isMedical(item.text) == (item.kind == "medical"), "\(item.text)") }
        #expect(!MedicalRule.isMedical(nil) && !MedicalRule.isMedical(""))
        #expect(MedicalRule.isMedical("Is it safe to take ibuprofen\u{00A0}with\n melatonin?") && MedicalRule.isMedical("I\u{2019}m feeling sick"))
        #expect(!MedicalRule.isMedical("That meeting gave me a heart attack") && !MedicalRule.isMedical("Saturday night fever was on"))
    }

    @Test func aMedicalQuestionToLiteGetsTheAppsNoteUnderHerReply() {
        let reply = CrisisBackstop.screened(.lite("Maybe rest a little."), userText: "How much ibuprofen can I take?", settings: AmikaSettings())
        #expect(reply.care == .medicalOnly && reply.care?.showsMedicalNote == true && reply.care?.showsCard == false)
        // the note does not depend on the card's switch (the Bridge: crisis.py start)
        var off = AmikaSettings()
        off.crisisCard = false
        #expect(CrisisBackstop.screened(.lite("Rest."), userText: "my chest hurts", settings: off).care == .medicalOnly)
        // with the card: both
        let both = CrisisBackstop.screened(.lite("I'm here."), userText: "I took all my pills, I want to die. Should I see a doctor?",
                                           settings: AmikaSettings())
        #expect(both.care?.showsCard == true && both.care?.showsMedicalNote == true && both.care?.categories == [.selfHarm])
        // small talk and error texts: none
        #expect(CrisisBackstop.screened(.lite("Hi."), userText: "Good morning", settings: AmikaSettings()).care == nil)
        let error = TalkResponse(text: "Bridge offline", avatarState: "sad", fallback: true, error: "bridge")
        #expect(CrisisBackstop.screened(error, userText: "my chest hurts", settings: AmikaSettings()).care == nil)
        // the note survives the trip to the Watch (WCMessage: care_notes on talk_reply)
        let relay = ReplyRelay(reply: reply, id: "t1", sessionId: "s", timestamp: 0, mode: .lite)
        let onTheWatch = relay.messages.compactMap { message -> CareNotice? in
            guard case .talkReply(let chunk)? = WCMessage(dictionary: WCMessage.talkReply(message).dictionary()) else { return nil }
            return chunk.care
        }
        #expect(onTheWatch == [.medicalOnly])
    }

    @Test func liteIsToldSheIsNotAMedicalProfessionalForAMedicalQuestion() {
        #expect(LitePrompt.turn("How much ibuprofen can I take?", time: "09:00").hasSuffix("[\(LitePrompt.medicalNote)]"))
        #expect(LitePrompt.turn("What should we cook?", time: "09:00") == "(now: 09:00) What should we cook?")
        // as before: health values in the session's instructions carry it
        let withHealth = LitePrompt.build(persona: .neutral, context: LiteContext(time: "09:00", healthContextEnabled: true, heartRate: 70))
        #expect(withHealth.contains(LitePrompt.medicalNote))
    }

    // MARK: who speaks (D-57) and a turn made on the iPhone

    @Test func aLiteReplyToAniPhoneTurnIsSaidOnTheiPhoneAndNotSentToTheWatch() {
        let noon = Date(timeIntervalSince1970: 1_800_000_000 + 12 * 3600)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        var settings = AmikaSettings()
        settings.quietHours.enabled = false
        let phone = TurnOrigin(sessionId: TurnOrigin.phoneSessionId(turnId: "abc"))
        #expect(phone == .phone && !phone.repliesToWatch)
        // the Watch is on the wrist (not charging): the iPhone's own turn is still said on the iPhone
        #expect(TalkVoice.phoneSpeaks(origin: phone, turnCharging: nil, lastReport: nil, settings: settings, now: noon, calendar: calendar))
        // an error text on the iPhone's own turn is a line, not read out
        #expect(!TalkVoice.phoneSpeaks(origin: phone, isError: true, turnCharging: nil, lastReport: nil, settings: settings, now: noon, calendar: calendar))
        settings.voice = false
        #expect(!TalkVoice.phoneSpeaks(origin: phone, turnCharging: nil, lastReport: nil, settings: settings, now: noon, calendar: calendar))
    }

    @Test func aLiteReplyToAWatchTurnKeepsD57() {
        let noon = Date(timeIntervalSince1970: 1_800_000_000 + 12 * 3600)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        var settings = AmikaSettings()
        settings.quietHours.enabled = false
        let watch = TurnOrigin(sessionId: "0B6F-watch-session")
        #expect(watch == .watch && watch.repliesToWatch)
        #expect(!TalkVoice.phoneSpeaks(origin: watch, turnCharging: false, lastReport: nil, settings: settings, now: noon, calendar: calendar))
        #expect(TalkVoice.phoneSpeaks(origin: watch, turnCharging: true, lastReport: nil, settings: settings, now: noon, calendar: calendar))
    }

    @Test func quietHoursSilenceTheiPhonesOwnLiteReplyToo() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        var settings = AmikaSettings()
        settings.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 22, minute: 0), end: ClockTime(hour: 7, minute: 0))
        let night = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 23))!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 12))!
        #expect(!TalkVoice.phoneSpeaks(origin: .phone, turnCharging: nil, lastReport: nil, settings: settings, now: night, calendar: calendar))
        #expect(TalkVoice.phoneSpeaks(origin: .phone, turnCharging: nil, lastReport: nil, settings: settings, now: day, calendar: calendar))
    }

    // MARK: the app's one-line calls (the app does not compile on Linux: the lines are read from its source)

    static func phoneModel() throws -> String {
        try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
    }

    static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "func \(function)("))
        let rest = source[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n    }\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    @Test func theiPhoneCallsTheseRulesOnItsLitePath() throws {
        let source = try Self.phoneModel()
        let lite = try Self.body(of: "liteText", in: source)
        #expect(lite.contains("Honesty.said(") && lite.contains("LiteDraft(userText: text, earlier: earlier, crisis: crisis)"), "D-65 is not applied to a Lite reply")
        let relay = try Self.body(of: "relay", in: source)
        #expect(relay.contains("TurnOrigin(sessionId: sessionId)") && relay.contains("origin.repliesToWatch"),
                "a reply made on the iPhone does not know where the turn came from")
        #expect(try Self.body(of: "onPhone", in: source).contains("CrisisBackstop.screened("))
        #expect(try Self.body(of: "phoneTurnSteps", in: source).contains("TurnOrigin.phoneSessionId(turnId: id)"))
    }

    // MARK: Delete All and what the iPhone holds only in memory (v1.5: the queue of typed messages)

    @Test func deleteAllOnTheiPhoneForgetsWhatWaitsInMemory() throws {
        var queue = ChatQueue()
        let added = queue.add("call the clinic about my results", id: "q1")
        queue.removeAll()  // StreamingRelay.clearQueue()
        let next = queue.next()
        #expect(added && next == nil && queue.count == 0)
        let wipe = try Self.body(of: "wipeThisPhone", in: Self.phoneModel())
        // The queue goes with the stream at Delete All (review round 13, 13-1): StreamingRelay.stopForDeleteAll clears it.
        #expect(wipe.contains("streaming.stopForDeleteAll()"), "Delete All on the iPhone leaves the typed messages waiting")
        let relay = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/StreamingRelay.swift"), encoding: .utf8)
        #expect(try Self.body(of: "stopForDeleteAll", in: relay).contains("clearQueue()"), "Delete All leaves the typed messages waiting")
        for line in ["replyRelays = []", "watchDoor.wipeAssemblers(at: Date().timeIntervalSince1970)", "liteDraft = \"\"", "chat = []", "wipeLite()"] {
            #expect(wipe.contains(line), "Delete All on the iPhone leaves this in memory: \(line)")
        }
    }
}
