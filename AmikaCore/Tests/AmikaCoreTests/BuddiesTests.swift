import Foundation
import Testing
@testable import AmikaCore

// The buddies (docs/briefs/buddies.md): the catalog against the art, the person's choice and its sync, the fallbacks
// for moods not drawn yet, the moods chosen from her state, how a buddy moves, and the crisis rule: never a playful
// mood beside the card. Every clock here is a made-up number (R-024).

@Suite("Buddies: catalog and choice")
struct BuddyCatalogTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    @Test func theCatalogIsTheLeadsElevenWithNamesAndDescriptions() {
        #expect(BuddyCatalog.all.count == 11)
        #expect(Set(BuddyCatalog.all.map(\.id)).count == 11)
        #expect(Set(BuddyCatalog.all.map(\.name)).count == 11)
        for buddy in BuddyCatalog.all {
            #expect(!buddy.name.isEmpty && !buddy.kind.isEmpty && buddy.about.count >= 12)
            #expect(buddy.spoken == "\(buddy.name), \(buddy.about)")
            #expect(!buddy.name.localizedCaseInsensitiveContains("amika"))
        }
    }

    @Test func everyBuddyHasItsArtInEveryBundleAndEveryArtFolderIsABuddy() throws {
        let sources = Self.root.appendingPathComponent("ArtSource/buddies")
        let folders = try FileManager.default.contentsOfDirectory(atPath: sources.path).filter { !$0.hasPrefix(".") }
        #expect(Set(folders) == Set(BuddyCatalog.all.map(\.id)))
        for bundle in ["phone", "widgets", "watch", "complication"] {
            for buddy in BuddyCatalog.all {
                let file = Self.root.appendingPathComponent("BuddyArt/\(bundle)/\(BuddyCatalog.folder)/\(buddy.file(.neutral)).\(BuddyCatalog.fileExtension)")
                #expect(FileManager.default.fileExists(atPath: file.path), "\(file.path)")
            }
        }
    }

    @Test func theMoodsAreArtBuddiesPyOwnInTheSameOrder() throws {
        let script = try String(contentsOf: Self.root.appendingPathComponent("art/buddies.py"), encoding: .utf8)
        let line = try #require(script.split(separator: "\n").first { $0.hasPrefix("MOODS = [") })
        let names = line.split(separator: "\"").enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) }
        #expect(names == BuddyMood.allCases.map(\.rawValue))
    }

    @Test func herOwnLookIsTheDefaultAndAnUnknownIdIsHerOwn() {
        #expect(HerLook(stored: nil) == .amika)
        #expect(HerLook(stored: "") == .amika)
        #expect(HerLook(stored: "unicorn") == .amika)
        let seal = BuddyCatalog.buddy(id: "seal")!
        #expect(HerLook(stored: "seal") == .buddy(seal))
        #expect(HerLook.buddy(seal).stored == "seal" && HerLook.amika.stored == "")
        #expect(AmikaSettings().look == .amika && AmikaSettings().lookBuddy == "")
    }

    @Test func onlyHerLookChangesHerNameStaysInWhatVoiceOverSays() {
        let fox = BuddyCatalog.buddy(id: "fox")!
        #expect(HerLook.amika.spokenLabel(.listening) == "Amika is listening")
        #expect(HerLook.buddy(fox).spokenLabel(.listening) == "Amika is listening, looking like Maple the fox")
        #expect(HerLook.buddy(fox).spokenLabel(.idle).hasPrefix("Amika"))
    }

    @Test func theChoiceGoesToTheWatchAndNotToTheBridge() {
        var settings = AmikaSettings()
        settings.look = .buddy(BuddyCatalog.buddy(id: "moon")!)
        let wire = settings.wcDictionary()
        #expect(wire["look_buddy"] as? String == "moon")
        #expect(AmikaSettings(wc: wire).look == settings.look)
        #expect(AmikaSettings.watchOnlyKeys.contains("look_buddy"))
        #expect(AmikaSettings(wc: ["look_buddy": "no-such-buddy"]).lookBuddy == "")
        #expect(AmikaSettings(wc: [:]).lookBuddy == "")
    }

    @Test func savedSettingsFromBeforeBuddiesDecodeAsHerOwnLook() throws {
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as! [String: Any]
        old.removeValue(forKey: "lookBuddy")
        let decoded = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.look == .amika)
        var chosen = AmikaSettings()
        chosen.lookBuddy = "turtle"
        #expect(try JSONDecoder().decode(AmikaSettings.self, from: JSONEncoder().encode(chosen)).lookBuddy == "turtle")
    }
}

@Suite("Buddies: pictures and fallbacks")
struct BuddyPicturesTests {
    @Test func aMoodNotDrawnYetFallsBackToNeutral() {
        let onlyNeutral: (BuddyMood) -> Bool = { $0 == .neutral }
        for mood in BuddyMood.allCases {
            #expect(BuddyPictures.resolve(mood, has: onlyNeutral) == .neutral)
        }
    }

    @Test func excitedFallsBackToHappyFirst() {
        #expect(BuddyPictures.resolve(.excited, has: { $0 == .neutral || $0 == .happy }) == .happy)
        #expect(BuddyPictures.resolve(.excited, has: { _ in true }) == .excited)
    }

    @Test func aBlinkOrTalkNotDrawnKeepsTheMoodItWasOver() {
        let has: (BuddyMood) -> Bool = { $0 == .neutral || $0 == .sleepy }
        #expect(BuddyPictures.resolve(.blink, base: .sleepy, has: has) == .sleepy)
        #expect(BuddyPictures.resolve(.talk, base: .thinking, has: has) == .neutral)
        #expect(BuddyPictures.resolve(.blink, base: .sleepy, has: { $0 != .neutral }) == .blink)
    }

    @Test func noPicturesAtAllIsNil() {
        #expect(BuddyPictures.resolve(.happy, has: { _ in false }) == nil)
    }

    @Test func caringNeverFallsBackToAPlayfulPicture() {
        for drawn in [Set<BuddyMood>([.neutral, .happy, .excited]), [.neutral], [.neutral, .caring]] {
            let shown = BuddyPictures.resolve(.caring, has: { drawn.contains($0) })
            #expect(shown == .caring || shown == .neutral)
        }
    }
}

@Suite("Buddies: moods from her state")
struct BuddyMoodTests {
    @Test func eachStateHasItsMood() {
        #expect(BuddyMoods.mood(for: .listening, care: false) == .listening)
        #expect(BuddyMoods.mood(for: .listeningForWakeWord, care: false) == .listening)
        #expect(BuddyMoods.mood(for: .thinking, care: false) == .thinking)
        #expect(BuddyMoods.mood(for: .working, care: false) == .thinking)
        #expect(BuddyMoods.mood(for: .talking, care: false) == .neutral)
        #expect(BuddyMoods.mood(for: .sleeping, care: false) == .sleepy)
        #expect(BuddyMoods.mood(for: .sad, care: false) == .caring)
        #expect(BuddyMoods.mood(for: .idle, care: false, hour: 14) == .neutral)
    }

    @Test func goodNewsIsExcitedFirstThenHappy() {
        #expect(BuddyMoods.mood(for: .happy, care: false, inState: 0.5) == .excited)
        #expect(BuddyMoods.mood(for: .happy, care: false, inState: BuddyMoods.excitedFor + 0.1) == .happy)
        #expect(BuddyMoods.mood(for: .happy, care: false) == .happy)
    }

    @Test func sleepyAtNightAndInQuietHoursWhenIdle() {
        #expect(BuddyMoods.mood(for: .idle, care: false, hour: 23.5) == .sleepy)
        #expect(BuddyMoods.mood(for: .idle, care: false, hour: 3) == .sleepy)
        #expect(BuddyMoods.mood(for: .idle, care: false, hour: 6) == .neutral)
        #expect(BuddyMoods.mood(for: .idle, care: false, quietHours: true, hour: 12) == .sleepy)
        // Awake for the person at night: listening stays listening.
        #expect(BuddyMoods.mood(for: .listening, care: false, hour: 23.5) == .listening)
    }

    @Test func inCareEveryStateIsCaringNeverPlayful() {
        for state in PetState.allCases {
            for inState in [0.0, 1, 100] {
                for hour in [3.0, 12, 23] {
                    let mood = BuddyMoods.mood(for: state, care: true, quietHours: hour == 3, hour: hour, inState: inState)
                    #expect(mood == .caring)
                    #expect(!mood.isPlayful)
                }
            }
        }
    }
}

@Suite("Buddies: alive")
struct BuddyMotionTests {
    static let times = stride(from: 0.0, to: 30, by: 0.05).map { 1_000_000 + $0 }

    @Test func itBreathesWithSquashAndStretch() {
        let frames = Self.times.map { BuddyMotion.frame(at: $0, mood: .neutral) }
        let tallest = frames.map(\.scaleY).max()!, shortest = frames.map(\.scaleY).min()!
        #expect(abs(tallest - 1.03) < 0.002 && abs(shortest - 0.97) < 0.002)
        for f in frames {
            // wider as it squashes, narrower as it stretches
            #expect((f.scaleY - 1) * (f.scaleX - 1) <= 0)
        }
    }

    @Test func itBobsGentlyUpwardOnlyAndMoreWhenExcited() {
        let neutral = Self.times.map { BuddyMotion.frame(at: $0, mood: .neutral).bobY }
        let excited = Self.times.map { BuddyMotion.frame(at: $0, mood: .excited).bobY }
        #expect(neutral.allSatisfy { $0 <= 0 } && excited.allSatisfy { $0 <= 0 })
        #expect(neutral.min()! < -0.01 && neutral.min()! >= -0.0151)
        #expect(excited.min()! < -0.045)
        #expect(Self.times.map { BuddyMotion.frame(at: $0, mood: .sleepy).bobY }.allSatisfy { $0 == 0 })
    }

    @Test func itBlinksEveryFewSecondsBriefly() {
        let step = 0.01
        let ts = stride(from: 0.0, to: 90, by: step).map { 50_000 + $0 }
        let blinking = ts.map { BuddyMotion.frame(at: $0, mood: .neutral, seed: 7).picture == .blink }
        var starts = [Double](), run = 0, longest = 0
        for (i, on) in blinking.enumerated() {
            if on { run += 1; longest = max(longest, run); if run == 1 { starts.append(ts[i]) } } else { run = 0 }
        }
        #expect(starts.count >= 15 && starts.count <= 21)  // one in each 4.5 s cell
        #expect(Double(longest) * step <= BuddyMotion.blinkLength + 0.02)
        for (a, b) in zip(starts, starts.dropFirst()) { #expect(b - a > 0.15 && b - a < 9) }
        // the same seed and time blink alike; another seed blinks elsewhere
        #expect(ts.map { BuddyMotion.blinking(at: $0, seed: 7) } == blinking)
        #expect(ts.map { BuddyMotion.blinking(at: $0, seed: 8) } != blinking)
    }

    @Test func talkAlternatesWithNeutralInTimeWithHerVoice() {
        let t = 2_000.0
        #expect(BuddyMotion.frame(at: t, mood: .neutral, voice: .open(0.8)).picture == .talk)
        #expect(BuddyMotion.frame(at: t, mood: .neutral, voice: .open(0.1)).picture != .talk)
        #expect(BuddyMotion.frame(at: t, mood: .neutral, voice: .silent).picture != .talk)
        let flaps = stride(from: 0.0, to: 2, by: 0.09).map { BuddyMotion.frame(at: t + $0, mood: .neutral, voice: .untimed).picture }
        #expect(flaps.contains(.talk) && flaps.contains { $0 != .talk })
        // At a real reference-date time (about 8e8 s): the flap's count is past a 32-bit Int, as on a Series 8 Watch.
        let late = stride(from: 0.0, to: 2, by: 0.09).map { BuddyMotion.frame(at: 800_000_000 + $0, mood: .neutral, voice: .untimed).picture }
        #expect(late.contains(.talk) && late.contains { $0 != .talk })
    }

    @Test func reduceMotionAndLowPowerAreAStillOfTheMood() {
        for conditions in [BuddyConditions(reduceMotion: true), BuddyConditions(lowPower: true), BuddyConditions(stillFrame: true)] {
            for t in Self.times {
                let f = BuddyMotion.frame(at: t, mood: .happy, voice: .open(1), conditions: conditions)
                #expect(f == BuddyFrame(mood: .happy, picture: .happy, scaleX: 1, scaleY: 1, bobY: 0, dimmed: false, still: true))
            }
        }
    }

    @Test func alwaysOnIsTheStillNeutralPictureDimmed() {
        for mood in BuddyMood.allCases {
            let f = BuddyMotion.frame(at: 123, mood: mood, voice: .open(1), conditions: BuddyConditions(luminanceReduced: true))
            #expect(f.picture == .neutral && f.dimmed && f.still && f.scaleY == 1 && f.bobY == 0)
        }
        #expect(BuddyMotion.dimmedOpacity < 1)
    }

    @Test func widgetsGetTheMoodsStill() {
        #expect(BuddyMotion.still(.sleepy).picture == .sleepy && BuddyMotion.still(.sleepy).still)
        #expect(BuddyMotion.still(.excited, care: true).picture == .caring)
    }
}

@Suite("Buddies: crisis and care")
struct BuddyCareTests {
    static let conditionsInCare = [BuddyConditions(care: true), BuddyConditions(reduceMotion: true, care: true),
                                   BuddyConditions(care: true, stillFrame: true), BuddyConditions(lowPower: true, care: true)]

    @Test func beside_the_card_a_buddy_is_caring_or_neutral_still_and_calm() {
        for state in PetState.allCases {
            let mood = BuddyMoods.mood(for: state, care: true, inState: 0)
            for conditions in Self.conditionsInCare {
                for voice in [BuddyVoice.silent, .open(1), .untimed] {
                    for t in stride(from: 0.0, to: 20, by: 0.07).map({ 7_000 + $0 }) {
                        let f = BuddyMotion.frame(at: t, mood: mood, voice: voice, conditions: conditions)
                        let drawn = BuddyPictures.resolve(f.picture, base: f.mood, has: { _ in true })!
                        #expect([.caring, .neutral, .blink].contains(drawn), "\(state) \(conditions) \(drawn)")
                        #expect(!drawn.isPlayful)
                        #expect(f.scaleX == 1 && f.scaleY == 1 && f.bobY == 0, "still: no breath, no bob")
                        #expect(drawn != .talk, "calm: no mouth flapping beside the card")
                    }
                }
            }
        }
    }

    @Test func even_a_playful_mood_passed_in_care_is_shown_caring() {
        for mood in [BuddyMood.happy, .excited, .talk, .blink] {
            let f = BuddyMotion.frame(at: 1, mood: mood, conditions: BuddyConditions(care: true))
            #expect(f.mood == .caring)
        }
    }

    @Test func with_only_neutral_drawn_care_shows_neutral() {
        let f = BuddyMotion.frame(at: 5, mood: BuddyMoods.mood(for: .happy, care: true, inState: 0),
                                  conditions: BuddyConditions(care: true))
        let shown = BuddyPictures.resolve(f.picture, base: f.mood, has: { $0 == .neutral })
        #expect(shown == .neutral)
    }
}
