import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/first-run.md step 6 (the lead, after build 26): she answers from the first minute. With no Mac paired
// and her mind not downloaded, Lite answers typed and spoken turns on the iPhone alone; with Apple Intelligence off
// or its model not ready she says why in one line with the exact path. Every combination of paired x her mind x
// Apple's model, run through the same decisions the app makes (PhoneOnlyTurn, TurnAnswerer, PhoneTurnRoute) with
// fakes; no real date or hour (R-024): `now` is a made-up number.

/// Who answers one turn, as the app's paths decide it (answerOnIPhone, then liteRoute and liteText).
enum FirstMinuteOutcome: Equatable {
    case her
    case lite
    /// The one line with the fix (PhoneOnlyTurn.unavailableLine).
    case line(String)
    /// The Mac's path: only once a Mac is paired.
    case mac
}

enum FirstMinute {
    static let now: TimeInterval = 5_000

    static let allLite: [LiteAvailability] = [.available, .deviceNotEligible, .appleIntelligenceNotEnabled, .modelNotReady,
                                              .unsupportedLanguage, .unknown]

    static func outcome(paired: Bool, herReady: Bool, lite: LiteAvailability, setting: BrainSetting = .auto) -> FirstMinuteOutcome {
        let switchState = LiteSwitch()  // .full, as at every launch
        let presence = MacPresence.of(paired: paired, lite: switchState, now: now)
        let macAway = PhoneOnlyTurn.macAway(paired: paired, liteMode: switchState.mode == .lite, herMindReady: herReady,
                                            presence: presence)
        // answerOnIPhone's first ask (before the words are heard), with Apple's model as it is now.
        let first = TurnAnswerer.decide(setting: setting, need: nil, herMindReady: herReady, liteAvailable: lite.isAvailable,
                                        macAway: macAway, speed: BrainSpeed(), now: now)
        if first.choice.brain == .iPhone {
            let answerer = TurnAnswerer.decide(setting: setting, need: nil, herMindReady: herReady, liteAvailable: true,
                                               macAway: macAway, speed: BrainSpeed(), now: now)
            let route = PhoneTurnRoute.of(answerer, handsLine: nil, macAway: macAway, paired: paired, careShown: false,
                                          herMindReady: herReady, herTurnReady: herReady)
            switch route.path {
            case .her: return .her
            case .lite: return .lite
            case .mac: break
            default: Issue.record("unexpected path \(route.path)")
            }
        }
        // answerOnIPhone said no: liteRoute, then liteText (or the Bridge).
        switch PhoneOnlyTurn.route(switchState, paired: paired, now: now, liteCanRun: lite.isAvailable) {
        case .lite:
            if lite.isAvailable { return .lite }
            return .line(PhoneOnlyTurn.unavailableLine(paired: paired, lite: lite) ?? "")
        case .bridge, .probeHealthFirst:
            return .mac
        }
    }
}

@Suite("First run: she answers from the first minute")
struct FirstMinuteTests {
    /// The build 26 case: no mind file, no Mac, Apple Intelligence on. Lite answers, at once, every setting.
    @Test(arguments: BrainSetting.allCases)
    func noMacNoMindAppleIntelligenceOnLiteAnswers(setting: BrainSetting) {
        #expect(FirstMinute.outcome(paired: false, herReady: false, lite: .available, setting: setting) == .lite)
    }

    /// Auto with no Mac turns measured used to pick the Mac (macUnknown): never paired is away now, so the iPhone is
    /// chosen before any Mac path is tried.
    @Test func neverPairedIsAwayBeforeTheTurn() {
        let presence = MacPresence.of(paired: false, lite: LiteSwitch(), now: FirstMinute.now)
        #expect(PhoneOnlyTurn.macAway(paired: false, liteMode: false, herMindReady: false, presence: presence))
        let answerer = TurnAnswerer.decide(setting: .auto, need: nil, herMindReady: false, liteAvailable: true, macAway: true,
                                           speed: BrainSpeed(), now: FirstMinute.now)
        #expect(answerer.choice == BrainChoice(brain: .iPhone, reason: .macAway) && answerer.mind == .lite)
    }

    /// Every combination with no Mac: her mind if ready, else Lite if it can run, else the line. Never the Mac's path.
    @Test(arguments: FirstMinute.allLite)
    func everyCombinationWithNoMac(lite: LiteAvailability) {
        #expect(FirstMinute.outcome(paired: false, herReady: true, lite: lite) == .her)
        let withoutHer = FirstMinute.outcome(paired: false, herReady: false, lite: lite)
        if lite.isAvailable {
            #expect(withoutHer == .lite)
        } else {
            #expect(withoutHer == .line(lite.firstMinuteLine))
        }
    }

    /// A paired Mac: as before (the Mac's path while it is not known to be away), so nothing changes for them.
    @Test(arguments: FirstMinute.allLite)
    func aPairedMacIsUnchanged(lite: LiteAvailability) {
        #expect(FirstMinute.outcome(paired: true, herReady: false, lite: lite) == .mac)
        #expect(PhoneOnlyTurn.unavailableLine(paired: true, lite: lite) == nil)
        var sw = LiteSwitch()
        #expect(PhoneOnlyTurn.route(sw, paired: true, now: 10, liteCanRun: lite.isAvailable) == sw.route(now: 10, liteCanRun: lite.isAvailable))
        sw.record(.unreachable, now: 10)
        #expect(PhoneOnlyTurn.route(sw, paired: true, now: 20, liteCanRun: lite.isAvailable) == sw.route(now: 20, liteCanRun: lite.isAvailable))
    }

    @Test func theMacAwayMatrix() {
        for paired in [false, true] {
            for liteMode in [false, true] {
                for her in [false, true] {
                    for presence in [MacPresence.there, .away, .unknown] {
                        let expected = !paired || liteMode || (her && presence == .away)
                        #expect(PhoneOnlyTurn.macAway(paired: paired, liteMode: liteMode, herMindReady: her, presence: presence) == expected,
                                "paired \(paired) lite \(liteMode) her \(her) \(presence)")
                    }
                }
            }
        }
    }

    /// Never paired: no Bridge timeout, no health probe, whatever the switch says.
    @Test func neverPairedNeverRoutesToTheBridge() {
        var sw = LiteSwitch()
        for canRun in [false, true] {
            #expect(PhoneOnlyTurn.route(sw, paired: false, now: 0, liteCanRun: canRun) == .lite(.pcAsleep))
        }
        sw.record(.unreachable, now: 0)
        #expect(PhoneOnlyTurn.route(sw, paired: false, now: 1_000, liteCanRun: true) == .lite(.pcAsleep))
    }
}

@Suite("First run: the line when Apple Intelligence can't answer")
struct FirstMinuteLineTests {
    @Test func theExactSettingsPath() {
        #expect(PhoneOnlyTurn.settingsPath == "Settings \u{2192} Apple Intelligence & Siri")
    }

    @Test(arguments: FirstMinute.allLite.filter { !$0.isAvailable })
    func oneLineNoMacNoBridge(lite: LiteAvailability) throws {
        let line = try #require(PhoneOnlyTurn.unavailableLine(paired: false, lite: lite))
        #expect(!line.isEmpty && !line.contains("\n"), "one line")
        #expect(!NoMacText.mentionsMac(line), "a person with only an iPhone reads it: \(line)")
        #expect(NoMacText.shown(line, paired: false) == line, "never swapped for the generic line")
        #expect(line != NoMacText.line && line != LiteReason.pcAsleep.fallbackText)
        #expect(line.hasPrefix("I can't answer yet"))
        #expect(line.contains("my mind has downloaded"), "says what else ends the wait")
        if lite != .deviceNotEligible {
            #expect(line.contains(PhoneOnlyTurn.settingsPath), "the exact path: \(line)")
        } else {
            #expect(!line.contains(PhoneOnlyTurn.settingsPath), "no setting can fix an iPhone without it")
        }
    }

    @Test func offSaysOffAndNotReadySaysNotReady() {
        #expect(LiteAvailability.appleIntelligenceNotEnabled.firstMinuteLine.contains("Apple Intelligence is off"))
        #expect(LiteAvailability.modelNotReady.firstMinuteLine.contains("still getting its model ready"))
    }

    @Test func availableHasNoLine() {
        #expect(PhoneOnlyTurn.unavailableLine(paired: false, lite: .available) == nil)
        #expect(LiteAvailability.available.firstMinuteLine.isEmpty)
    }
}

/// The app's wiring, read from its source (it builds only on macOS): the decisions above are the ones it calls, and
/// the crisis screen still runs first on every path of a turn with no Mac.
@Suite("First run: the app answers from the first minute (source)")
struct FirstMinuteSourceTests {
    static func source(_ path: String) -> String { EasySetupSourceTests.source(path) }
    static let model = "AmikaPhone/Models/PhoneModel.swift"

    private static func body(of function: String, in text: String) -> String {
        guard let start = text.range(of: function) else { return "" }
        let rest = text[start.lowerBound...]
        let end = rest.dropFirst(function.count).range(of: "\n    fileprivate func ")?.lowerBound
            ?? rest.dropFirst(function.count).range(of: "\n    private func ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    @Test func theAppUsesTheseDecisions() {
        let text = Self.source(Self.model)
        #expect(text.contains("PhoneOnlyTurn.route(liteSwitch, paired: macPaired, now: nowStamp, liteCanRun: canRun)"))
        #expect(text.contains("PhoneOnlyTurn.macAway(paired: paired, liteMode: liteSwitch.mode == .lite, herMindReady: herReady,"))
        #expect(text.contains("PhoneOnlyTurn.unavailableLine(paired: macPaired, lite: lite.availability)"))
        #expect(!text.contains("var macAway = liteSwitch.mode == .lite || (herReady && presence == .away)"), "the old rule is gone")
    }

    /// Spoken with Apple Intelligence off and no Mac: still heard here, so the screen reads the words.
    @Test func spokenTurnsAreStillHeardWithNoMac() {
        let audio = Self.body(of: "func liteAudio(", in: Self.source(Self.model))
        #expect(audio.contains("guard lite.availability.isAvailable || !macPaired else"))
        #expect(audio.contains("await liteText(id: id, sessionId: sessionId, text: heard"))
    }

    /// liteText: the turn's verdict before the hands, before the line or Lite's answer; the line goes out through
    /// onPhone (CrisisBackstop), never straight to the Watch.
    @Test func theCrisisScreenStillRunsFirst() throws {
        let text = Self.source(Self.model)
        let liteText = Self.body(of: "func liteText(", in: text)
        // crash-hunt ec4d60be3: waited for at most lateWait (30 s); a hung screen gives the phrase backstop's verdict,
        // never none (TurnVerdicts.verdict(within:)).
        let verdict = try #require(liteText.range(of: "let screened = await turnVerdict(id, text, within: TurnDoor.lateWait)"))
        #expect(Self.body(of: "func turnVerdict(_ id: String, _ text: String, within seconds", in: text)
            .contains("held(await verdicts.verdict(id, text, within: seconds))"))
        let unavailable = try #require(liteText.range(of: "return await liteUnavailable("))
        let answer = try #require(liteText.range(of: "try await lite.reply(to: text"))
        #expect(verdict.lowerBound < unavailable.lowerBound && verdict.lowerBound < answer.lowerBound)
        let unavailableBody = Self.body(of: "func liteUnavailable(", in: text)
        #expect(unavailableBody.contains("relay(await onPhone(reply, id: id, userText: userText, original: original)"))
        // answerOnIPhone: a spoken turn's screen is told once the words are heard, before the turn's verdict is used.
        let phone = Self.body(of: "func answerOnIPhone(", in: text)
        let screenFirst = try #require(phone.range(of: "screenFirst(id, heard)"))
        let turnVerdict = try #require(phone.range(of: "await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait)"))
        #expect(screenFirst.lowerBound < turnVerdict.lowerBound)
    }
}
