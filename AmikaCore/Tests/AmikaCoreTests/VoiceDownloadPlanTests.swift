// ipa-room: her Kokoro voice left the .ipa (205.2 MB, over the 200 MB bar) and downloads with her mind, or on its own
// when the Mac is her brain. These hold the plan: the voice with the mind (one ask, one line, honest sizes), the voice
// alone, text until it is here, and the crisis screen never waiting on it (R-022). No real date anywhere (R-024).
import Foundation
import Testing
@testable import AmikaCore

@Suite("Her voice downloads with her mind (ipa-room)")
struct VoiceDownloadPlanTests {
    static let voiceBytes = 94_809_695
    static let mindBytes = 2_489_757_856

    static func manifest() throws -> PhoneModelManifest { try ModelFetchTests.repoManifest() }

    static func source(_ path: String) throws -> String {
        try String(contentsOf: ModelFetchTests.repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// The VAD's files at their pinned sizes: what this build's bundle holds besides the built files.
    static func bundle(_ manifest: PhoneModelManifest) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: manifest.bundledFiles.map { ($0.local, $0.size) })
    }

    @Test func aFreshInstallNeedsEveryVoiceFileAndNothingElse() throws {
        let manifest = try Self.manifest()
        let plan = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: [:])
        #expect(plan.bytes == Self.voiceBytes && !plan.isComplete)
        #expect(plan.missing == manifest.files(roles: ["voice"]))
        #expect(plan.missing.allSatisfy(manifest.isFetchable))  // all pinned on Hugging Face, SHA-256 and size
        // Never the VAD, the crisis screen or the meaning factors: those are in the app from the first launch.
        let bundled = Set(manifest.bundledFiles.map(\.local))
        #expect(plan.missing.allSatisfy { !bundled.contains($0.local) && $0.builtBy == nil })
    }

    @Test func checkedFilesAreNotFetchedAgainAndAllCheckedIsComplete() throws {
        let manifest = try Self.manifest()
        let voice = manifest.files(roles: ["voice"])
        var verified = Dictionary(uniqueKeysWithValues: voice.dropLast().map { ($0.local, $0.sha256) })
        let partial = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: verified)
        #expect(partial.missing == [voice.last!] && partial.bytes == voice.last!.size)
        // A file checked against an older pin is fetched again.
        verified[voice[0].local] = String(repeating: "0", count: 64)
        #expect(VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: verified)
            .missing.contains(voice[0]))
        let all = Dictionary(uniqueKeysWithValues: voice.map { ($0.local, $0.sha256) })
        #expect(VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: all).isComplete)
        // An older build that still bundles her voice needs nothing.
        let older = Dictionary(uniqueKeysWithValues: manifest.files(roles: ["voice", "vad"]).map { ($0.local, $0.size) })
        #expect(VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: older, verified: [:]).isComplete)
    }

    // MARK: with her mind: one ask, one download, one progress line

    @Test func theAskNamesBothSizesAndTheTotal() throws {
        let manifest = try Self.manifest()
        let mind = try #require(manifest.mind)
        let plan = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: [:])
        #expect(plan.withMind(mindBytes: mind.bytes) == Self.mindBytes + Self.voiceBytes)
        let gate = MindDownloadGate.decide(mind: mind, consent: nil, network: .wifi, voiceBytes: plan.bytes)
        #expect(gate == .ask(bytes: Self.mindBytes + Self.voiceBytes, licence: "Gemma Terms of Use"))
        let paragraphs = MindDownloadText.askParagraphs(bytes: Self.mindBytes + Self.voiceBytes, licence: mind.licence,
                                                        voiceBytes: plan.bytes)
        #expect(paragraphs[0] == "Amika's mind and voice are a 2.6 GB download (her voice 95 MB).")
        #expect(paragraphs.allSatisfy { $0.count <= BridgeDiscovery.maxParagraph }, "\(paragraphs.map(\.count))")
        #expect(OnboardingText.mindAsk(bytes: Self.mindBytes + Self.voiceBytes, voiceBytes: plan.bytes)
            == "Her mind and voice are a 2.6 GB download (her voice 95 MB). It needs Wi-Fi unless you allow cellular.")
        // Her voice already here: the ask is her mind's alone, in the words it always had.
        #expect(MindDownloadGate.decide(mind: mind, consent: nil, network: .wifi, voiceBytes: 0)
            == .ask(bytes: Self.mindBytes, licence: "Gemma Terms of Use"))
        #expect(MindDownloadText.askParagraphs(bytes: Self.mindBytes, licence: mind.licence)[0]
            == "Amika's mind is a 2.5 GB download.")
        #expect(OnboardingText.mindAsk(bytes: Self.mindBytes) == "Her mind is a 2.5 GB download. It needs Wi-Fi unless you allow cellular.")
        // Consent given: the gate goes on as before; the voice share never asks again.
        let consent = MindDownloadConsent(sha256: mind.files[0].sha256)
        #expect(MindDownloadGate.decide(mind: mind, consent: consent, network: .wifi, voiceBytes: plan.bytes)
            == .go(allowCellular: false))
        #expect(MindDownloadGate.decide(mind: mind, consent: consent, network: .cellular, voiceBytes: plan.bytes) == .waitForWiFi)
    }

    @Test func oneProgressLineCountsHerVoiceThenHerMind() {
        let voice = Self.voiceBytes, mind = Self.mindBytes, total = voice + mind
        #expect(VoiceDownloadPlan.done(voiceDone: 0, voiceBytes: voice, mindDone: nil, mindBytes: mind) == 0)
        #expect(VoiceDownloadPlan.done(voiceDone: 50_000_000, voiceBytes: voice, mindDone: nil, mindBytes: mind) == 50_000_000)
        #expect(VoiceDownloadPlan.done(voiceDone: voice, voiceBytes: voice, mindDone: 1_000, mindBytes: mind) == voice + 1_000)
        #expect(VoiceDownloadPlan.done(voiceDone: voice, voiceBytes: voice, mindDone: mind, mindBytes: mind) == total)
        // Never past the total, never below zero, whatever a callback says.
        #expect(VoiceDownloadPlan.done(voiceDone: voice * 2, voiceBytes: voice, mindDone: mind * 2, mindBytes: mind) == total)
        #expect(VoiceDownloadPlan.done(voiceDone: -5, voiceBytes: voice, mindDone: -5, mindBytes: mind) == 0)
        // Her voice here before: the line is her mind's alone.
        #expect(VoiceDownloadPlan.done(voiceDone: 0, voiceBytes: 0, mindDone: 1_250_000_000, mindBytes: 2_500_000_000) == 1_250_000_000)
        #expect(MindDownloadText.progress(done: VoiceDownloadPlan.done(voiceDone: voice, voiceBytes: voice, mindDone: 0, mindBytes: mind),
                                          of: total) == "Downloading her mind: 3% of 2.6 GB")
    }

    // MARK: on its own (the Mac is her brain)

    @Test func herVoiceAloneIsAbout95MBAndSaysWhy() {
        #expect(VoiceDownloadText.downloadAlone(bytes: Self.voiceBytes) == "Download her voice (95 MB)")
        #expect(VoiceDownloadText.aloneNote.contains("with her mind") && VoiceDownloadText.aloneNote.contains("Mac"))
        #expect(VoiceDownloadText.status(.notDownloaded(bytes: Self.voiceBytes))
            == "Not on this iPhone (95 MB). She replies in text until it is.")
        #expect(VoiceDownloadText.status(.downloading(done: 47_404_848, total: Self.voiceBytes))
            == "Downloading her voice: 50% of 95 MB")
        #expect(VoiceDownloadText.status(.ready) == "On this iPhone")
        #expect(VoiceDownloadText.status(.inTheApp) == "In the app")
    }

    // MARK: a failed or paused voice download says so, like her mind's

    @Test func aStoppedOrPausedVoiceDownloadSaysSoAndThatSheRepliesInText() {
        let total = Self.voiceBytes
        #expect(VoiceDownloadText.status(.paused(done: 9_480_970, total: total))
            == "Paused at 10% of 95 MB. She replies in text until it is here.")
        #expect(VoiceDownloadText.status(.failed(.network, done: 0, total: total))
            == "Her voice's download stopped: the connection ended. Try again. She replies in text until it is here.")
        #expect(VoiceDownloadText.status(.failed(.checksum, done: 0, total: total)).contains("did not match its checksum"))
        #expect(VoiceDownloadText.status(.failed(.disk, done: 0, total: total)).contains("out of space"))
        for state: VoiceDownloadState in [.paused(done: 1, total: 2), .failed(.network, done: 0, total: 2),
                                          .failed(.checksum, done: 0, total: 2), .failed(.disk, done: 0, total: 2),
                                          .notDownloaded(bytes: 2)] {
            #expect(VoiceDownloadText.status(state).contains("replies in text"), "\(state)")
        }
        #expect(VoiceDownloadText.percent(5, 0) == 0 && VoiceDownloadText.percent(9, 4) == 100)
    }

    // MARK: text until her voice is here; nothing pretends to speak

    @Test func sheSpeaksOnlyWithEveryVoiceFileHereAndTheGuardClear() throws {
        let manifest = try Self.manifest()
        let none = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: [:])
        #expect(ReplyAudio.decide(voice: none, guardDisabled: false) == .text)
        let voice = manifest.files(roles: ["voice"])
        let most = Dictionary(uniqueKeysWithValues: voice.dropFirst().map { ($0.local, $0.sha256) })
        let partial = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: Self.bundle(manifest), verified: most)
        #expect(ReplyAudio.decide(voice: partial, guardDisabled: false) == .text)  // one file short is still text
        let complete = VoiceDownloadPlan(missing: [])
        #expect(ReplyAudio.decide(voice: complete, guardDisabled: false) == .kokoro)
        #expect(ReplyAudio.decide(voice: complete, guardDisabled: true) == .text)
    }

    @Test func theAppSpeaksOnlyWhenTheVoiceIsReadyAndSaysTextOtherwise() throws {
        let source = try Self.source("AmikaPhone/Services/LiteVoice.swift")
        // speak's first line: nothing is made, and nothing claims to be, until the voice is here.
        let speak = try #require(source.range(of: "func speak(_ text: String)"))
        let body = String(source[speak.upperBound...].prefix(260))
        #expect(body.contains("guard voiceReady, !text.isEmpty"))
        #expect(source.contains("ReplyAudio.decide(voice: plan, guardDisabled: guardState.disabled) == .kokoro"))
        // Kokoro reads the downloaded folder; the VAD reads the bundle.
        #expect(source.contains("KokoroVoice(modelsDirectory: voiceDirectory)"))
        #expect(source.contains("vadDirectory.appendingPathComponent(\"silero-vad-coreml/"))
        // The ask's networks: with her mind, the consent's; the session follows them.
        #expect(source.contains("configuration.allowsCellularAccess = allowCellular"))
        #expect(source.contains("configuration.allowsExpensiveNetworkAccess = allowCellular"))
    }

    // MARK: the crisis screen never waits on her voice (R-022)

    @Test func theCrisisScreenIsBundledAndNeedsNoDownload() throws {
        let manifest = try Self.manifest()
        let screen = try #require(manifest.crisisScreen)
        let factors = try #require(manifest.meaningFactors)
        #expect(manifest.bundledFiles.contains(screen) && manifest.bundledFiles.contains(factors))
        let vad = try #require(manifest.model("silero_vad"))
        #expect(vad.delivery == .bundled)
        // Nothing the crisis path reads is in any download: not the voice plan, not her mind.
        let plan = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: [:], verified: [:])
        let downloaded = Set(plan.missing.map(\.local)).union(manifest.mind?.files.map(\.local) ?? [])
        #expect(!downloaded.contains(screen.local) && !downloaded.contains(factors.local))
        // The app reads the screen from the bundle only.
        let app = try Self.source("AmikaPhone/Services/PhoneCrisisScreen.swift")
        #expect(app.contains("crisisScreen, let root = PhoneModels.bundledVoice"))
    }

    @Test func theCrisisCardIsDecidedBeforeHerVoiceIsAskedFor() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let relay = try #require(model.range(of: "private func relayLite("))
        let body = String(model[relay.upperBound...].prefix(900))
        let card = try #require(body.range(of: "await onPhone("))
        let voice = try #require(body.range(of: "LiteVoice.shared.speak("))
        #expect(card.lowerBound < voice.lowerBound)  // the card, its helplines and the check-in first
    }

    // MARK: the app's download: her voice first, then her mind, in one run

    @Test func theMindsDownloadFetchesHerVoiceFirstAndPauseStopsBoth() throws {
        let source = try Self.source("AmikaPhone/Services/ModelDownloads.swift")
        let voice = try #require(source.range(of: "await voice.download(bridge: nil, allowCellular: cellular)"))
        let mind = try #require(source.range(of: "let outcome = await fetcher.run()"))
        #expect(voice.lowerBound < mind.lowerBound)
        #expect(source.contains("LiteVoice.shared.pause()\n        BackgroundModelTransport.shared.pause()"))
        #expect(source.contains("MindDownloadGate.decide(mind: mind, consent: consent, network: network, voiceBytes: voiceBytes, ready: ready)"))
        // A paused voice ends the run (Resume goes on), unless "Download on cellular" paused it to start again on the
        // cellular session (MindVoicePhase, first-run's freeze); a failed one says so and her mind goes on.
        let paused = try #require(source.components(separatedBy: "if case .paused = voice.state {").dropFirst().first)
        let block = String(paused.prefix(600))
        #expect(block.contains("running = false") && block.contains("return"))
        #expect(block.contains("MindVoicePhase.afterPause(restartForCellular: restartAfterStop) == .startAgain"))
    }
}
