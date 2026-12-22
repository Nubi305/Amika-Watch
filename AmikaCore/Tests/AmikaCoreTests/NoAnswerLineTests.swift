import Foundation
import Testing
@testable import AmikaCore

/// crash-hunt: with no Mac, when nothing on this iPhone can answer, Chat says what is missing and what to do in one
/// plain line, never "try me again in a moment" when trying again cannot help, and never a word about a Mac.
@Suite("The line when nothing can answer")
struct NoAnswerLineTests {
    private let macLine = BridgeError.unreachable("").userMessage

    @Test func noMindDownloadedSaysWhereToGetIt() {
        let why = NoAnswerWhy.of(mindReady: false, downloading: false, done: nil, total: 0, mindOff: false, lite: .deviceNotEligible)
        let line = NoMacText.shown(macLine, paired: false, why: why)
        #expect(line.contains("Settings > Her Mind"))
        #expect(!line.contains("again in a moment"))
        #expect(!NoMacText.mentionsMac(line))
        #expect(!line.contains("Apple Intelligence"))  // this iPhone cannot have Lite: not offered
    }

    @Test func appleIntelligenceOffIsOfferedWhenItWouldGiveLite() {
        let why = NoAnswerWhy.of(mindReady: false, downloading: false, done: nil, total: 0, mindOff: false, lite: .appleIntelligenceNotEnabled)
        #expect(NoMacText.line(why).contains("turn on Apple Intelligence"))
    }

    @Test func aDownloadInProgressSaysHowFar() {
        let why = NoAnswerWhy.of(mindReady: false, downloading: true, done: 1_250, total: 2_500, mindOff: false, lite: .unknown)
        #expect(why == .mindDownloading(percent: 50))
        #expect(NoMacText.line(why).contains("(50%)"))
        #expect(NoMacText.line(.mindDownloading(percent: nil)) == "My mind is still downloading. I'll answer as soon as it's here.")
    }

    @Test func herMindOffAfterACrashSaysSoAndOutranksTheRest() {
        let why = NoAnswerWhy.of(mindReady: true, downloading: false, done: nil, total: 0, mindOff: true, lite: .available)
        #expect(why == .mindOffAfterCrash(liteOff: false))
        #expect(NoMacText.line(why).contains("after a crash"))
        #expect(NoMacText.line(why).contains("Try again in Settings > About > Crashes and Hangs"))  // the way back on this build (review, Fable)
        #expect(!NoMacText.mentionsMac(NoMacText.line(why)))
    }

    /// Review (Fable): her mind is there but this reply failed (probe 50703768283 answered every message with "Try me
    /// again in a moment"): she says what to do when it keeps happening, not "try again" forever.
    @Test func aReadyMindThatFailedSaysWhatToDoIfItKeepsHappening() {
        let line = NoMacText.line(.mindNotReady)
        #expect(line != NoMacText.line)
        #expect(line.contains("Crashes and Hangs") && line.contains("restart"))
        #expect(!NoMacText.mentionsMac(line))
    }

    @Test func noReasonOrAPairedMacKeepsTheOldWords() {
        #expect(NoMacText.line(nil) == NoMacText.line)
        #expect(NoMacText.shown(macLine, paired: true, why: .mindNotDownloaded(liteOff: false)) == macLine)
        // a model's words are never swapped
        let hers = TalkResponse(text: "The Brooklyn Bridge is lovely.", avatarState: "happy")
        #expect(NoMacText.shown(hers, original: nil, paired: false, why: .mindNotDownloaded(liteOff: false)) == hers)
    }
}

/// crash-shield: in Safe Mode, a person with no Mac and no Lite reads why her mind is resting and what to do.
@Suite("No-answer line in Safe Mode")
struct NoAnswerSafeModeTests {
    @Test func safeModeSaysWhyAndHowToLeaveIt() {
        let why = NoAnswerWhy.of(mindReady: true, downloading: false, done: nil, total: 0, mindOff: false,
                                 lite: .appleIntelligenceNotEnabled, safeMode: true)
        #expect(why == .safeMode)
        let line = NoMacText.line(why)
        #expect(line.contains("Safe Mode") && line.contains("Try everything again") && line.contains("crisis help"))
    }
}
