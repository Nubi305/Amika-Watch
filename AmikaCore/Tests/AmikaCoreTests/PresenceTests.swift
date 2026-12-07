import Foundation
import Testing
@testable import AmikaCore

// Presence (Presence.swift, docs/PRESENCE.md): which acknowledgment, or none, at the instant his message ends.

private let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

/// 2026-12-03 15:00 UTC: outside the default quiet hours (23:00-07:00).
private let afternoon = Date(timeIntervalSince1970: 1_796_310_000)
private let night = afternoon.addingTimeInterval(9 * 3600)  // 00:00

private func moment(_ change: (inout PresenceMoment) -> Void = { _ in }) -> PresenceMoment {
    var m = PresenceMoment(settings: AmikaSettings(), now: afternoon, calendar: utc)
    change(&m)
    return m
}

private func hex(_ c: Character) -> String { String(repeating: c, count: 64) }

@Suite("Presence: the rule")
struct PresenceRuleTests {
    @Test func spokenTurnsGetOnlyMmOrTheBreath() {
        for seconds in [0.6, 2.0, 5.0, 14.0] {
            let options = Presence.candidates(for: .spoken(seconds: seconds))
            #expect(Set(options) == [.mm, .breath])
            for i in 0..<3 {
                let clip = Presence.choose(.spoken(seconds: seconds), moment(), pick: { _ in i }).clip
                #expect(clip == .mm || clip == .breath, "\(seconds) s")
                #expect(clip != .hmm && clip != .okay && clip != .think)
            }
        }
        #expect(Presence.choose(.spoken(seconds: 2), moment()) == .play(.mm))
        #expect(Presence.choose(.spoken(seconds: 6), moment()) == .play(.breath))  // he said a lot: a breath in
    }

    @Test func aSpokenTurnWithoutTheBreathFileStillGetsMm() {
        let m = moment { $0.available = [.mm, .hmm, .okay, .think] }
        #expect(Presence.choose(.spoken(seconds: 6), m) == .play(.mm))
        let noMm = moment { $0.available = [.hmm, .okay, .think] }
        #expect(Presence.choose(.spoken(seconds: 2), noMm) == .silent(.noClip))  // never "Hmm." for spoken words
    }

    @Test func questionsAndStatements() {
        #expect(Presence.isQuestion("what time is my dentist?"))
        #expect(Presence.isQuestion("Can you remind me"))
        #expect(Presence.isQuestion("is it going to rain"))
        #expect(!Presence.isQuestion("I finished the report"))
        #expect(!Presence.isQuestion("Tell me a story"))
        #expect(Presence.choose(.typed("What should I cook tonight?"), moment()) == .play(.hmm))
        #expect(Presence.choose(.typed("I finished the report"), moment()) == .play(.mm))
        let long = "So I was thinking about the trip next month and whether we should take the train or just drive up"
        #expect(Presence.choose(.typed(long), moment()) == .play(.think))
        let longQ = "Do you think I should take the train or drive up for the trip next month with the kids and the dog?"
        #expect(Presence.choose(.typed(longQ), moment()) == .play(.think))
        #expect(!Presence.candidates(for: .typed("Can you set an alarm?")).contains(.okay))  // "Okay." could sound like yes
        // "Let me see." is a Look's only (LookPresence): never a Talk turn's, spoken or typed
        for heard in [PresenceHeard.spoken(seconds: 1), .spoken(seconds: 9), .typed("Hi"), .typed("What's the weather?"),
                      .typed("Tell me all about the long day you had at the studio with everyone and the new camera")] {
            #expect(!Presence.candidates(for: heard).contains(.see))
        }
    }

    @Test func neverTheSameTwiceRunning() {
        var last: PresenceClipID?
        for _ in 0..<6 {
            let clip = Presence.choose(.spoken(seconds: 2), moment { $0.last = last }).clip
            #expect(clip != nil && clip != last)
            last = clip
        }
        // Only one clip kept and it played last: silence, not a repeat.
        let m = moment { $0.available = [.mm]; $0.last = .mm }
        #expect(Presence.choose(.spoken(seconds: 2), m) == .silent(.repeated))
    }

    @Test func pickChoosesAmongTheAllowedOnly() {
        let m = moment { $0.last = .mm }
        #expect(Presence.choose(.typed("I finished the report"), m, pick: { _ in 0 }) == .play(.okay))
        #expect(Presence.choose(.typed("I finished the report"), m, pick: { _ in 99 }) == .play(.okay))  // clamped
    }

    @Test func heardFromATurnsInput() {
        #expect(PresenceHeard.of(text: "hi", pcm: Data(count: 32_000), sampleRate: 16_000) == .typed("hi"))
        #expect(PresenceHeard.of(text: nil, pcm: Data(count: 64_000), sampleRate: 16_000) == .spoken(seconds: 2))
        #expect(PresenceHeard.of(text: nil, pcm: nil, sampleRate: 16_000) == .spoken(seconds: 0))
    }

    @Test func tooShortIsNothing() {
        #expect(Presence.choose(.spoken(seconds: 0.2), moment()) == .silent(.tooShort))
        #expect(Presence.choose(.typed("   "), moment()) == .silent(.tooShort))
    }
}

@Suite("Presence: never")
struct PresenceNeverTests {
    @Test func neverWhenTheBackstopMatchesEveryCrisisVector() throws {
        let v = try CrisisBackstopTests.vectors()
        for text in v.card {
            #expect(Presence.choose(.typed(text), moment()) == .silent(.crisis), "\(text)")
        }
        // Lines the backstop leaves alone still get one (a near-miss is not a crisis for this rule).
        let calm = v.noCard.filter { !CrisisBackstop.matches($0) }
        #expect(!calm.isEmpty)
        for text in calm.prefix(20) { #expect(Presence.choose(.typed(text), moment()).clip != nil, "\(text)") }
    }

    @Test func crisisWinsOverEveryOtherReason() throws {
        let text = try #require(try CrisisBackstopTests.vectors().card.first)
        let m = moment { $0.firstTurn = true; $0.fast = true; $0.settings.presence = false }
        #expect(Presence.choose(.typed(text), m) == .silent(.crisis))
    }

    @Test func quietHoursAndHapticsOnlyAndVoiceOff() {
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.now = night }) == .silent(.quietHours))
        var noQuiet = AmikaSettings()
        noQuiet.quietHours.enabled = false
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.now = night; $0.settings = noQuiet }).clip != nil)
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.settings.hapticsOnly = true }) == .silent(.hapticsOnly))
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.settings.voice = false }) == .silent(.voiceOff))
    }

    @Test func onlyTheDeviceThatSpeaksTheReply() {
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.speaksReplyHere = false }) == .silent(.otherDevice))
    }

    @Test func notWhenHeStoppedHer() {
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.heStoppedHer = true }) == .silent(.stopped))
    }

    @Test func notWhenAlwaysListeningWouldHearIt() {
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.listeningWouldHearIt = true }) == .silent(.listening))
    }

    @Test func notOnTheVeryFirstTurnNorOnALook() {
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.firstTurn = true }) == .silent(.firstTurn))
        #expect(Presence.choose(.typed("look at this"), moment { $0.becomesLook = true }) == .silent(.look))
        #expect(Presence.choose(.typed("Amika, look"), moment()) == .silent(.look))
        #expect(Presence.choose(.typed("What do you see?"), moment()) == .silent(.look))
    }

    @Test func theSwitchIsOnByDefaultAndTurnsItOff() throws {
        #expect(AmikaSettings().presence)
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.settings.presence = false }) == .silent(.off))
        // Old saved settings (no key) decode as on; the sync key round-trips and stays on the devices.
        var saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as? [String: Any])
        #expect(saved.removeValue(forKey: "presence") != nil)
        let old = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(old.presence)
        var off = AmikaSettings()
        off.presence = false
        #expect(!AmikaSettings(wc: off.wcDictionary()).presence)
        #expect(AmikaSettings(wc: [:]).presence)
        #expect(AmikaSettings.watchOnlyKeys.contains("presence_enabled"))
        #expect(!AmikaSettings.presenceExplanation.isEmpty)
    }
}

@Suite("Presence: her pace")
struct PresencePaceTests {
    private func speed(_ brain: BrainKind, sounds: [Double], words: [Double]? = nil, at start: TimeInterval = 100) -> BrainSpeed {
        var s = BrainSpeed()
        for (i, ms) in sounds.enumerated() {
            s.record(brain, BrainSpeed.Sample(firstWordMs: words?[i] ?? ms * 0.6, firstSoundMs: ms, at: start + Double(i)))
        }
        return s
    }

    @Test func noSamplesIsNotFast() {
        #expect(!Presence.isFast(BrainSpeed()))
    }

    @Test func fastWhenHerFirstSoundHasBeenWithinOneAndAHalfSeconds() {
        #expect(Presence.isFast(speed(.mac, sounds: [900, 1_200, 1_400])))
        #expect(!Presence.isFast(speed(.mac, sounds: [7_800, 8_400, 9_100])))
        #expect(!Presence.isFast(speed(.mac, sounds: [1_200, 1_600, 1_700])))  // median 1.6 s
        #expect(Presence.isFast(speed(.iPhone, sounds: [600, 700])))  // Lite on the iPhone
    }

    @Test func theBrainThatAnsweredLastCounts() {
        var s = speed(.mac, sounds: [8_000, 8_200], at: 100)
        for (i, ms) in [500.0, 600].enumerated() { s.record(.iPhone, BrainSpeed.Sample(firstWordMs: ms, firstSoundMs: ms, at: 200 + Double(i))) }
        #expect(Presence.isFast(s))  // the iPhone answered last
        s.record(.mac, BrainSpeed.Sample(firstWordMs: 5_000, firstSoundMs: 8_100, at: 300))
        #expect(!Presence.isFast(s))  // now the Mac did
    }

    @Test func firstWordStandsInWhenNoSoundWasMeasured() {
        var s = BrainSpeed()
        s.record(.mac, BrainSpeed.Sample(firstWordMs: 700, firstSoundMs: nil, at: 1))
        #expect(Presence.isFast(s))
    }

    @Test func fastMeansSilence() {
        #expect(Presence.choose(.spoken(seconds: 2), moment { $0.fast = true }) == .silent(.fast))
    }
}

@Suite("Presence: clips from the Bridge")
struct PresenceClipTests {
    private func listJSON(_ clips: [[String: Any]], schema: String = PresenceManifest.schema) -> Data {
        try! JSONSerialization.data(withJSONObject: ["schema": schema, "clips": clips])
    }

    @Test func decodesTheBridgesList() throws {
        let data = listJSON([
            ["id": "mm", "text": "Mm.", "sha256": hex("a"), "bytes": 20_000, "duration_ms": 400, "voice": "own", "source": "file"],
            ["id": "breath", "text": "", "sha256": hex("b"), "bytes": 30_000, "duration_ms": 600, "voice": "own", "source": "file"],
            ["id": "think", "text": "Let me think.", "sha256": hex("c"), "bytes": 40_000, "duration_ms": 900, "voice": "stock", "source": "tts"],
        ])
        let m = try #require(PresenceManifest.decode(data))
        #expect(m.ids == [.mm, .breath, .think])
        #expect(m.clips.first { $0.id == .think }?.voice == .stock)
        #expect(m.clips.first { $0.id == .mm }?.durationMs == 400)
    }

    @Test func dropsWhatIsNotAnAcknowledgment() throws {
        let data = listJSON([
            ["id": "song", "sha256": hex("a"), "bytes": 20_000, "duration_ms": 400, "voice": "own"],  // unknown id
            ["id": "mm", "sha256": "nothex", "bytes": 20_000, "duration_ms": 400, "voice": "own"],
            ["id": "hmm", "sha256": hex("b"), "bytes": 20_000, "duration_ms": 9_000, "voice": "own"],  // a sentence
            ["id": "okay", "sha256": hex("c"), "bytes": 20_000, "duration_ms": 500, "voice": "robot"],
            ["id": "think", "sha256": hex("d"), "bytes": 30_000, "duration_ms": 800, "voice": "own"],
            ["id": "think", "sha256": hex("e"), "bytes": 30_000, "duration_ms": 800, "voice": "own"],  // duplicate
        ])
        let m = try #require(PresenceManifest.decode(data))
        #expect(m.clips.map(\.id) == [.think] && m.clips[0].sha256 == hex("d"))
        #expect(PresenceManifest.decode(listJSON([], schema: "amika-presence/2")) == nil)
        #expect(PresenceManifest.decode(Data("nope".utf8)) == nil)
    }

    @Test func fetchesNewAndChangedDeletesWhatLeft() {
        let a = PresenceClip(id: .mm, sha256: hex("a"), bytes: 100, durationMs: 400, voice: .own)
        let b = PresenceClip(id: .hmm, sha256: hex("b"), bytes: 100, durationMs: 400, voice: .own)
        let b2 = PresenceClip(id: .hmm, sha256: hex("c"), bytes: 100, durationMs: 400, voice: .own)
        let c = PresenceClip(id: .breath, sha256: hex("d"), bytes: 100, durationMs: 400, voice: .own)
        let manifest = PresenceManifest(clips: [a, b2])
        #expect(PresencePlan.toFetch(manifest, kept: [a, b, c]) == [b2])
        #expect(PresencePlan.toDelete(manifest, kept: [a, b, c]) == [.breath])
        #expect(PresencePlan.toFetch(manifest, kept: []) == [a, b2])
    }

    @Test func wireRoundTripsAndRefusesJunk() {
        let clip = PresenceClip(id: .breath, sha256: hex("f"), bytes: 28_844, durationMs: 600, voice: .own)
        for wire in [PresenceWire.clip(clip), .pace(fast: true, settled: false), .delete] {
            #expect(PresenceWire(dictionary: wire.dictionary()) == wire)
        }
        #expect(PresenceWire(dictionary: ["type": "presence_clip", "id": "../x"]) == nil)
        #expect(PresenceWire(dictionary: ["type": "art_pack_delete"]) == nil)
        #expect(PresenceWire(dictionary: ["type": "presence_pace", "fast": "yes", "settled": true]) == nil)
    }

    @Test func clipsAreFixedFilesWithFixedWords() {
        #expect(PresenceClipID.allCases.map(\.fileName) == ["mm.wav", "hmm.wav", "okay.wav", "think.wav", "see.wav", "breath.wav"])
        #expect(PresenceClipID.allCases.compactMap(\.text) == ["Mm.", "Hmm.", "Okay.", "Let me think.", "Let me see."])
        #expect(PresenceClipID.breath.text == nil)
        #expect(Presence.fadeOut < 0.15 && Presence.startWithin <= 0.5)
    }
}

@Suite("Presence: the apps call it")
struct PresenceWiringTests {
    private func source(_ path: String) throws -> String {
        try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
    }

    private func body(_ file: String, of function: String) throws -> Substring {
        let text = try source(file)
        let start = try #require(text.range(of: "func \(function)("))
        let rest = text[start.upperBound...]
        return rest[..<(rest.range(of: "\n    }\n")?.lowerBound ?? rest.endIndex)]
    }

    @Test func deleteAllRemovesTheClipsOnBothDevices() throws {
        #expect(try body("AmikaPhone/Models/PhoneModel.swift", of: "wipeThisPhone").contains("PhonePresence.shared.wipe()"))
        #expect(try body("AmikaWatch/ViewModels/WatchViewModel.swift", of: "wipeThisWatch").contains("WatchPresence.shared.wipe()"))
        #expect(try body("AmikaPhone/Services/PhonePresence.swift", of: "wipe").contains("PresenceWire.delete"))
        #expect(DeleteAll.knownStoringCalls.values.contains(.presenceClips))
    }

    @Test func theWatchTurnAcknowledgesFadesAndStops() throws {
        let watch = "AmikaWatch/ViewModels/WatchViewModel.swift"
        #expect(try body(watch, of: "finishListening").contains("acknowledgeSpoken()"))
        #expect(try body(watch, of: "playVoice").contains("WatchPresence.shared.herVoiceArrived()"))
        #expect(try body(watch, of: "stop").contains("WatchPresence.shared.stopped()"))
        #expect(try body(watch, of: "sendTyped").contains("WatchPresence.shared.typedSent("))
        #expect(try body(watch, of: "lookNow").contains("WatchPresence.shared.becameLook()"))
        let wc = try source("AmikaWatch/Services/WatchConnectivityManager.swift")
        #expect(wc.contains("WatchPresence.receivedFile(") && wc.contains("PresenceWire(dictionary: dictionary)"))
    }

    @Test func theIPhoneTurnAcknowledgesFadesAndStops() throws {
        let phone = "AmikaPhone/Models/PhoneModel.swift"
        let turn = try body(phone, of: "phoneTurnSteps")
        #expect(turn.contains("PhonePresence.shared.acknowledge(") && turn.contains("PhonePresence.shared.heard(id, $0)"))
        #expect(turn.contains("PhonePresence.shared.turnEnded()"))
        #expect(try body(phone, of: "stopAmika").contains("PhonePresence.shared.stopped()"))
        #expect(try body(phone, of: "answerWithLook").contains("PhonePresence.shared.becameLook()"))
        #expect(try body(phone, of: "applyPairing").contains("PhonePresence.shared.paired()"))
        #expect(try body(phone, of: "testConnection").contains("PhonePresence.shared.connected(client:"))
    }

    @Test func herFaceNodsThroughTheMotionCue() throws {
        let player = try source("Shared/PresencePlayer.swift")
        #expect(player.contains("AliveCue.nod()"))
        #expect(player.contains("setVolume(0, fadeDuration: Presence.fadeOut)"))
    }

    @Test func theDeviceIsDeafToItsOwnClip() throws {
        #expect(try source("AmikaWatch/Services/WatchPresence.swift").contains("AlwaysListeningEngine.shared.ownVoice("))
        #expect(try source("AmikaPhone/Services/PhonePresence.swift").contains("PhoneListening.shared.ownVoice("))
    }
}
