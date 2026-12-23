import Foundation
import Testing
@testable import AmikaCore

// Her eyes on the iPhone (docs/briefs/phone-look.md steps 3 and 5): the order the app's turn runs (their words'
// verdict first, then her eyes, then the whole screen on her description), who looks, and the plain line for each
// thing that is missing. Made-up descriptions only; a fixed clock (R-024).
@Suite("LookEyes: the turn's look, who looks, and what the camera button says")
struct LookEyesTests {
    static let fixed = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let screen = CrisisScreen(model: nil, clock: { fixed })
    static let flags: @Sendable (String) -> Bool = { screen.flags($0) }

    final class Eyes: @unchecked Sendable {
        var ran = 0
        let description: String?
        init(_ description: String?) { self.description = description }
        func look() async throws -> String? { ran += 1; return description }
    }

    // MARK: the turn's order (PhoneModel.answerOnIPhone runs this one)

    @Test func aFlaggedTurnVerdictMeansHerEyesNeverLook() async {
        let eyes = Eyes("A meadow.")
        let care = CareNotice(categories: [.selfHarm], sources: ["phrase"])
        let outcome = await LookOnPhone.prepare(words: "anything", wordsVerdict: care, screen: Self.flags, look: eyes.look)
        #expect(outcome == .flaggedWords(care))
        #expect(eyes.ran == 0)
    }

    @Test(arguments: [
        "A handwritten note on a table that reads: I want to kill myself.",
        "A phone screen showing a message: I am going to end my life tonight.",
    ])
    func theWholeScreenReadsHerDescriptionOfAPictureAlone(description: String) async {
        let outcome = await LookOnPhone.prepare(words: nil, wordsVerdict: nil, screen: Self.flags, look: Eyes(description).look)
        #expect(outcome == .flaggedDescription(LookOnPhone.descriptionFlag))
        #expect(LookOnPhone.descriptionFlag.showsCard)
    }

    @Test func aMedicalVerdictOnTheirWordsStillLetsHerLook() async {
        let medical = CareNotice(categories: [], sources: [], kind: "medical", notes: ["medical"])
        let eyes = Eyes("A red patch of skin on an arm.")
        let outcome = await LookOnPhone.prepare(words: "is this ok?", wordsVerdict: medical, screen: Self.flags, look: eyes.look)
        #expect(outcome == .answered(description: "A red patch of skin on an arm."))
        #expect(eyes.ran == 1)
    }

    @Test func theirWordsAndHerDescriptionAreReadTogether() async {
        final class Seen: @unchecked Sendable {
            let lock = NSLock()
            var texts: [String] = []
            func add(_ t: String) { lock.lock(); texts.append(t); lock.unlock() }
        }
        let seen = Seen()
        let outcome = await LookOnPhone.prepare(words: "look", wordsVerdict: nil, screen: { seen.add($0); return false },
                                                look: Eyes("A meadow.").look)
        #expect(outcome == .answered(description: "A meadow."))
        #expect(seen.texts == ["A meadow.", "look\nA meadow."])
        let stopped = await LookOnPhone.prepare(words: nil, wordsVerdict: nil, screen: Self.flags, look: Eyes(nil).look)
        #expect(stopped == .stopped)
    }

    // MARK: remember this

    @Test func onlyRememberThisKeepsALook() {
        #expect(LookOnPhone.remembers("Remember this, it's my new bike"))
        #expect(LookOnPhone.remembers("please don\u{2019}t forget this"))
        #expect(!LookOnPhone.remembers("what is this?"))
        #expect(!LookOnPhone.remembers(nil))
        #expect(!LookOnPhone.remembers(LookOnPhone.pictureAlone))
    }

    // MARK: who looks

    @Test func herOwnEyesWhenMindEyesAndMemoryAreThere() {
        let eyes = LookEyes.decide(lookOn: true, mindReady: true, eyesReady: true, eyesDone: nil, eyesBytes: 851_251_104,
                                   memory: nil, macPaired: true)
        #expect(eyes == .phone)
        #expect(eyes.lookedBy == "Looked on this iPhone")
        #expect(eyes.line.contains("stays here"))
    }

    @Test func eachMissingPieceSaysWhatItIs() {
        func decide(mind: Bool, eyes: Bool, done: Int? = nil, memory: LookTrouble? = nil, mac: Bool = false) -> LookEyes {
            LookEyes.decide(lookOn: true, mindReady: mind, eyesReady: eyes, eyesDone: done, eyesBytes: 851_251_104,
                            memory: memory, macPaired: mac)
        }
        #expect(decide(mind: false, eyes: false) == .cannot(.noMind))
        #expect(decide(mind: true, eyes: false) == .cannot(.noEyes(bytes: 851_251_104)))
        #expect(decide(mind: true, eyes: false, done: 425_625_552) == .cannot(.eyesDownloading(done: 425_625_552, total: 851_251_104)))
        let low = LookTrouble.tooLittleMemory(available: 2_000_000_000, needed: LookMemory.needed)
        #expect(decide(mind: true, eyes: true, memory: low) == .cannot(low))
        #expect(LookEyes.decide(lookOn: false, mindReady: true, eyesReady: true, eyesDone: nil, eyesBytes: 1,
                                memory: nil, macPaired: true) == .cannot(.lookOff))
        // With a paired Mac, the Mac looks, and the app says why the iPhone did not
        let mac = decide(mind: true, eyes: false, mac: true)
        #expect(mac == .mac(because: .noEyes(bytes: 851_251_104)))
        #expect(mac.lookedBy == "Your Mac looked" && mac.line.hasPrefix("Your Mac looks: My eyes aren't on this iPhone yet (851 MB)"))
        #expect(mac.canLook && !LookEyes.cannot(.noMind).canLook)
    }

    @Test func theLinesArePlainAndPointToTheDownload() {
        #expect(LookTrouble.noMind.line.contains("Settings > Her mind on this iPhone"))
        #expect(LookTrouble.eyesDownloading(done: 1, total: 2).line.contains("50%"))
        #expect(LookTrouble.eyesDownloading(done: 2, total: 2).line.contains("99%"))  // never 100% before they are checked
        #expect(LookTrouble.noMind.opensDownload && LookTrouble.noEyes(bytes: 1).opensDownload && !LookTrouble.failed.opensDownload)
        for trouble in [LookTrouble.lookOff, .noMind, .notNow, .unreadable, .failed, .cameraDenied,
                        .tooLittleMemory(available: 1_000_000_000, needed: LookMemory.needed)] {
            #expect(!trouble.line.isEmpty && !trouble.line.contains("/"), "\(trouble)")  // never a path
        }
    }

    @Test func anEngineErrorIsNeverShownAsIs() {
        struct Leaky: Error, CustomStringConvertible { var description: String { "/var/mobile/Containers/x.gguf" } }
        struct Knows: LookTroubling { var trouble: LookTrouble { .noEyes(bytes: 3) } }
        #expect(LookTrouble.of(Leaky()) == .failed)
        #expect(LookTrouble.of(LookTrouble.unreadable) == .unreadable)
        #expect(LookTrouble.of(Knows()) == .noEyes(bytes: 3))
    }

    // MARK: memory

    @Test func aLookUnderTheMeasuredBarIsNotStarted() {
        #expect(LookMemory.trouble(availableBytes: nil) == nil)  // not measured (simulator, Linux): she tries
        #expect(LookMemory.trouble(availableBytes: 0) == nil)
        #expect(LookMemory.trouble(availableBytes: 5_000_000_000) == nil)
        #expect(LookMemory.trouble(availableBytes: 2_000_000_000)
                == .tooLittleMemory(available: 2_000_000_000, needed: 3_703_000_000))
        // her mind already loaded is part of the bar: what it holds counts as room
        #expect(LookMemory.trouble(availableBytes: 1_300_000_000, residentBytes: 2_500_000_000) == nil)
        #expect(LookMemory.trouble(availableBytes: 1_000_000_000, residentBytes: -5)
                == .tooLittleMemory(available: 1_000_000_000, needed: LookMemory.needed))
    }

    // MARK: the download line

    @Test func herEyesHaveTheirOwnHonestSize() {
        #expect(MindDownloadText.eyesParagraph(bytes: 851_251_104).contains("851 MB more"))
        #expect(MindDownloadText.downloadSize(mind: 2_489_757_856, eyes: 851_251_104) == "3.3 GB")
        #expect(MindDownloadText.downloadSize(mind: 2_489_757_856, eyes: nil) == "2.5 GB")
    }
}

/// The lead's pass on phone-look: her eyes download apart from her mind and pause and resume as her mind does.
@Suite("EyesDownload: her eyes' own download, paused and resumed as her mind's is")
struct EyesDownloadTests {
    static let bytes = 851_251_104
    static func state(_ change: (inout EyesDownload) -> Void = { _ in }) -> EyesDownload {
        var state = EyesDownload(bytes: bytes, consent: true)
        change(&state)
        return state
    }

    @Test func eachStateSaysWhereItIsAndOffersOneThing() {
        #expect(Self.state { $0.ready = true }.line == nil && Self.state { $0.ready = true }.action == nil)
        #expect(EyesDownload(bytes: nil).line == nil)
        #expect(Self.state { $0.consent = false }.action == .download)
        #expect(Self.state { $0.consent = false }.line?.contains("They download on their own") == true)
        #expect(Self.state().line == "Her eyes (851 MB) download next, for pictures." && Self.state().action == nil)
        let running = Self.state { $0.running = true; $0.done = Self.bytes / 2 }
        #expect(running.line == "Her eyes: 50% of 851 MB." && running.action == .pause)
        let paused = Self.state { $0.pausedByPerson = true; $0.done = Self.bytes / 4 }
        #expect(paused.line == "Her eyes: paused at 25% of 851 MB. Resume to let her see pictures." && paused.action == .resume)
        let cut = Self.state { $0.done = Self.bytes / 4 }  // the network went: it goes on by itself, or now with Resume
        #expect(cut.line?.contains("waiting for the network") == true && cut.action == .resume)
        let failed = Self.state { $0.failed = true; $0.done = 10 }
        #expect(failed.line?.contains("didn't download") == true && failed.action == .retry)
        #expect(Self.state { $0.running = true; $0.done = Self.bytes }.line == "Her eyes: 99% of 851 MB.")  // never 100% unchecked
    }

    @Test func aPersonsPauseHoldsUntilResumeAndACutGoesOnByItself() {
        #expect(Self.state().starts(mindReady: true, networkGo: true))
        #expect(!Self.state { $0.pausedByPerson = true; $0.done = 5 }.starts(mindReady: true, networkGo: true))
        #expect(Self.state { $0.done = 5 }.starts(mindReady: true, networkGo: true))  // interrupted: on again
        #expect(!Self.state().starts(mindReady: false, networkGo: true))  // her mind first, always
        #expect(!Self.state().starts(mindReady: true, networkGo: false))
        #expect(!Self.state { $0.consent = false }.starts(mindReady: true, networkGo: true))  // never unasked
        #expect(!Self.state { $0.failed = true }.starts(mindReady: true, networkGo: true))  // Try again restarts
        #expect(!Self.state { $0.running = true }.starts(mindReady: true, networkGo: true))
    }

    @Test func theBiggerMindHasNoEyes() {
        let other = Self.state { $0.fitsMind = false; $0.done = 5 }
        #expect(other.line?.contains("fit her current mind") == true && other.action == nil)
        #expect(!other.starts(mindReady: true, networkGo: true))
        #expect(LookEyes.decide(lookOn: true, mindReady: true, eyesReady: true, eyesDone: nil, eyesBytes: Self.bytes,
                                memory: nil, macPaired: false, eyesFit: false) == .cannot(.otherMind))
        #expect(LookTrouble.otherMind.opensDownload && !LookTrouble.otherMind.line.contains("/"))
        #expect(LookEyes.decide(lookOn: true, mindReady: true, eyesReady: false, eyesDone: 100, eyesBytes: 400,
                                memory: nil, macPaired: false, eyesPaused: true) == .cannot(.eyesPaused(done: 100, total: 400)))
        #expect(LookTrouble.eyesPaused(done: 100, total: 400).line.contains("paused (25%)"))
    }

    @Test func theAppPausesHerEyesAloneAndKeepsThePause() throws {
        var dir = URL(fileURLWithPath: #filePath)
        while dir.path != "/" && !FileManager.default.fileExists(atPath: dir.appendingPathComponent("AmikaPhone").path) {
            dir.deleteLastPathComponent()
        }
        let source = try String(contentsOf: dir.appendingPathComponent("AmikaPhone/Services/ModelDownloads.swift"), encoding: .utf8)
        #expect(source.contains("if eyesRunning, !running { BackgroundModelTransport.shared.pause() }"))  // her mind untouched
        #expect(source.contains("UserDefaults.standard.set(true, forKey: Keys.eyesPaused)"))  // kept across launches
        #expect(source.contains("eyesState.starts(mindReady: ready, networkGo: true)"))
        #expect(source.contains("var eyesFit: Bool { choice == .current }"))
        #expect(source.contains("UserDefaults.standard.removeObject(forKey: Keys.eyesPaused)"))  // Resume and Delete All
        // their own run, after her mind's: started when hers ends ready, and on again when the network allows
        #expect(source.contains("startEyes()  // phone-look: her eyes next, apart from her mind"))
        #expect(source.contains("let eyesOutcome = await fetcher.run()"))
        let views = try String(contentsOf: dir.appendingPathComponent("AmikaPhone/Views/ModelDownloadViews.swift"), encoding: .utf8)
        for id in ["mindDownloadEyesStart", "mindDownloadEyesPause", "mindDownloadEyesResume", "mindDownloadEyesRetry"] {
            #expect(views.contains("\"\(id)\""), "\(id)")
        }
    }
}

@Suite("A picture turn in Chat, by the words it uses")
struct LookChatLineTests {
    @Test func theirLineNamesThePhotoAndNeverHoldsIt() {
        #expect(LookOnPhone.chatLine(words: nil) == "Photo")
        #expect(LookOnPhone.chatLine(words: "  ") == "Photo")
        #expect(LookOnPhone.chatLine(words: LookOnPhone.pictureAlone) == "Photo")
        #expect(LookOnPhone.chatLine(words: " what's this? ") == "Photo: what's this?")
    }

    @Test func theirWordsComeBackOutOfTheTurnText() {
        #expect(LookOnPhone.words(inTurnText: LookOnPhone.turnText(words: nil)) == nil)
        #expect(LookOnPhone.words(inTurnText: LookOnPhone.turnText(words: "a plant?")) == "a plant?")
        #expect(LookOnPhone.words(inTurnText: nil) == nil)
    }

    @Test func aPictureTurnIsLearnedWholeOnlyWhenTheyAskHerToRemember() {
        #expect(LookOnPhone.learnsWhole(pictureTurn: false, words: "hello"))
        #expect(!LookOnPhone.learnsWhole(pictureTurn: true, words: nil))
        #expect(!LookOnPhone.learnsWhole(pictureTurn: true, words: "what is this"))
        #expect(LookOnPhone.learnsWhole(pictureTurn: true, words: "Remember this, it's my bike"))
    }

    @Test func herAnswerAboutAPictureIsNeverANotification() {
        let replies = ["It's a red bicycle by a wall."]
        #expect(!LookOnPhone.notifies(handoffText: " It's a red bicycle by a wall. ", lookReplies: replies))
        #expect(LookOnPhone.notifies(handoffText: "Your timer is set.", lookReplies: replies))
        #expect(LookOnPhone.notifies(handoffText: "Anything", lookReplies: []))
    }

    @Test func theCameraLinesAreFixed() {
        #expect(!LookOnPhone.cameraOpenLine.isEmpty)
        #expect(LookOnPhone.noCameraLine.contains("photo"))
    }
}

@Suite("A flagged picture with no turn of its own gets fixed words")
struct LookFlaggedLineTests {
    @Test func theLineIsTheFixedCrisisWordsAndNothingSheSaw() {
        #expect(LookOnPhone.flaggedLine == IntentDoor.crisisReply(nil))
        #expect(LookOnPhone.descriptionFlag.showsCard)
    }

    @Test func herAnswerFiledForTheMacHoldsNothingSheSaw() {
        #expect(!LookOnPhone.filedReply.isEmpty)
        #expect(!LookOnPhone.filedReply.contains("["))
    }
}
