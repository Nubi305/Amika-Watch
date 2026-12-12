import Foundation
import Testing
@testable import AmikaCore

// Crisis care (D-31, Crisis.swift, docs/CRISIS.md): the helpline table, the country choice, the card's fixed words,
// the Bridge's `care` object (fixtures written by amika-watch-bridge/tests/test_contract.py) and its WC relay.

@Suite("Crisis care: helplines, country, card, contract")
struct CrisisTests {
    static let required = ["US", "GB", "CA", "AU", "IE", "DE", "FR", "ES", "MX", "BR", "IN", "JP", "PH"]

    @Test func theTableHasEveryRequiredCountryOnce() {
        let codes = HelplineTable.entries.map(\.code)
        #expect(Set(codes) == Set(Self.required))
        #expect(codes.count == Set(codes).count)
        #expect(HelplineTable.entries.map(\.country) == HelplineTable.entries.map(\.country).sorted())
    }

    @Test func everyEntryIsSourcedAndCallable() {
        for h in HelplineTable.entries {
            #expect(!h.sources.isEmpty, "\(h.code)")
            for s in h.sources { #expect(s.hasPrefix("https://") && URL(string: s)?.host != nil, "\(h.code) \(s)") }
            #expect(h.call != nil, "\(h.code) has a call line")
            #expect(!h.emergency.isEmpty && h.emergency.allSatisfy(\.isNumber) && (3...3).contains(h.emergency.count), "\(h.code)")
        }
    }

    @Test func numbersHaveAValidFormat() throws {
        let allowed = CharacterSet(charactersIn: "0123456789 -")
        for h in HelplineTable.entries {
            for n in [h.call, h.text].compactMap({ $0 }) {
                #expect(n.display.unicodeScalars.allSatisfy(allowed.contains), "\(h.code) \(n.display)")
                #expect(n.dial.allSatisfy(\.isNumber) && (3...13).contains(n.dial.count), "\(h.code) \(n.dial)")
                #expect(n.display.filter(\.isNumber) == n.dial)
                let url = try #require(n.url)
                #expect(url.scheme == (n.kind == .call ? "tel" : "sms"))
                if let keyword = n.keyword { #expect(keyword == keyword.uppercased() && !keyword.contains(" ")) }
            }
        }
    }

    @Test func knownNumbers() {
        #expect(HelplineTable.lookup("US").call?.dial == "988" && HelplineTable.lookup("US").emergency == "911")
        #expect(HelplineTable.lookup("GB").call?.display == "116 123" && HelplineTable.lookup("GB").text?.action == "Text SHOUT to 85258")
        #expect(HelplineTable.lookup("AU").emergency == "000")
        #expect(HelplineTable.lookup("JP").call?.dial == "0120279338")  // free and 24 h, not the paid Navi Dial
        #expect(HelplineTable.lookup("US").text?.url?.absoluteString == "sms:988")
        #expect(HelplineTable.lookup("IE").text?.url?.absoluteString == "sms:50808&body=HELLO")
    }

    @Test func furtherRowsAreTappableAndSourced() throws {
        for h in HelplineTable.entries {
            for link in h.more {
                #expect(["tel", "sms", "https"].contains(link.url.scheme ?? ""), "\(h.code) \(link.id)")
                if link.url.scheme == "https" { #expect(h.sources.contains { $0.contains(link.url.host?.split(separator: ".").suffix(2).joined(separator: ".") ?? "?") }) }
            }
        }
        let us = HelplineTable.lookup("US")
        #expect(us.call?.url?.absoluteString == "tel:988" && us.text?.url?.absoluteString == "sms:988")
        let more = Dictionary(uniqueKeysWithValues: us.more.map { ($0.id, $0.url.absoluteString) })
        #expect(more == ["chat-988": "https://chat.988lifeline.org", "text-741741": "sms:741741&body=HOME", "veterans": "tel:988"])
        let international = CrisisCard.make(CareNotice(categories: [.distress]), helpline: HelplineTable.international, source: .chosen)
        #expect(international.compactRows == international.rows)
    }

    @Test func lookupNormalisesAndFallsBack() {
        #expect(HelplineTable.lookup("uk").code == "GB")
        #expect(HelplineTable.lookup(" us ").code == "US")
        #expect(HelplineTable.lookup("NZ").code == HelplineTable.internationalCode)
        #expect(HelplineTable.lookup(nil).code == HelplineTable.internationalCode)
        #expect(HelplineTable.lookup("U5").code == HelplineTable.internationalCode)
    }

    /// The lead's decision (easy setup, 2026-12-06): an unset country follows the device's region when the table has
    /// it, else the international list; a chosen country always wins. Regions here are test values, never anyone's.
    @Test func aChosenCountryWinsOverAnyRegion() {
        for region in ["GB", "JP", "AQ", nil] as [String?] {
            let r = CrisisCountry.resolve(setting: "DE", region: region)
            #expect(r.helpline.code == "DE" && r.source == .chosen, "\(String(describing: region))")
        }
        #expect(CrisisCountry.resolve(setting: "INTL", region: "GB").helpline.code == "INTL")
        #expect(CrisisCountry.resolve(setting: "UK", region: "DE").helpline.code == "GB", "UK still reads as GB")
    }

    @Test func unsetFollowsARegionInTheTable() {
        let r = CrisisCountry.resolve(setting: "", region: "DE")
        #expect(r.helpline.code == "DE" && r.source == .fromRegion)
        #expect(CrisisCountry.resolve(setting: "", region: "uk").helpline.code == "GB")
        #expect(CrisisCountry.resolve(setting: "", region: "US").helpline.call?.url?.absoluteString == "tel:988")
    }

    @Test func unsetWithAnUnknownOrMissingRegionIsTheInternationalList() {
        for region in ["AQ", "001", "", nil] as [String?] {
            let r = CrisisCountry.resolve(setting: "", region: region)
            #expect(r.helpline.code == HelplineTable.internationalCode && r.source == .noRegionMatch,
                    "\(String(describing: region))")
        }
        // Garbage in the setting reads as unset.
        #expect(CrisisCountry.resolve(setting: "U5", region: "DE").source == .fromRegion)
        #expect(CrisisCountry.resolve(setting: "U5", region: nil).helpline.code == HelplineTable.internationalCode)
    }

    @Test func theCardSaysWhereItsCountryCameFrom() throws {
        let care = CareNotice(categories: [.selfHarm])
        let fromRegion = try #require(CrisisCard.forReply(care, settings: AmikaSettings(), region: "US"))
        #expect(fromRegion.compactRows.map(\.title) == ["Call 988", "Text 988", "Emergency: 911"])
        #expect(fromRegion.countryNote == "Numbers for United States, from your region. Change the country in Settings.")
        let none = try #require(CrisisCard.forReply(care, settings: AmikaSettings(), region: nil))
        #expect(none.rows.map(\.url?.host) == ["findahelpline.com"])
        #expect(none.countryNote == "Your region isn't in Amika's list: find a helpline near you above. Choose your country in Settings.")
        // Round 41-3: the international card has no numbers, so no note of its says "Numbers for".
        var anyCountry = AmikaSettings()
        anyCountry.crisisCountry = HelplineTable.internationalCode
        let chosenAny = try #require(CrisisCard.forReply(care, settings: anyCountry, region: "US"))
        #expect(chosenAny.countryNote == "For any country: find a helpline near you above.")
        for card in [none, chosenAny] {
            #expect(!card.countryNote.contains("Numbers for"), "\(card.countryNote)")
            #expect(!card.rows.contains { $0.url?.scheme == "tel" || $0.url?.scheme == "sms" }, "no numbers on it")
        }
        var chosen = AmikaSettings()
        chosen.crisisCountry = "GB"
        #expect(try #require(CrisisCard.forReply(care, settings: chosen, region: "US")).countryNote == "Numbers for United Kingdom")
        #expect(CrisisCountry.choices.count == Self.required.count + 1 && CrisisCountry.choices.last?.code == "INTL")
    }

    /// The Watch builds its card with the same CrisisCard.forReply from the synced setting and its own region (watchOS
    /// takes the region from the paired iPhone by default; not checked on a device): the same inputs, the same card.
    @Test func theWatchShowsTheSameCountryAsTheIPhoneForTheSameSettingAndRegion() throws {
        let care = CareNotice(categories: [.distress])
        for setting in ["", "DE", "INTL"] {
            for region in ["GB", "AQ", nil] as [String?] {
                var phone = AmikaSettings()
                phone.crisisCountry = setting
                let watch = AmikaSettings(wc: phone.wcDictionary())  // the Watch's copy, over WatchConnectivity
                let a = CrisisCard.forReply(care, settings: phone, region: region)
                let b = CrisisCard.forReply(care, settings: watch, region: region)
                #expect(a == b && a != nil, "\(setting) \(String(describing: region))")
            }
        }
    }

    /// Settings' country screen: the unset row first, named for what it shows now, then every choice.
    @Test func settingsListsTheUnsetRowFirstAndNamesTheChoice() {
        let list = CrisisCountry.settingsChoices(region: "DE")
        #expect(list.first?.code == "" && list.first?.name == "Germany (from your region)")
        #expect(Array(list.dropFirst()).map(\.code) == CrisisCountry.choices.map(\.code))
        #expect(Set(list.map(\.code)).count == list.count)
        #expect(CrisisCountry.settingsChoices(region: nil).first?.name == "Any country (your region isn't in the list)")
        #expect(CrisisCountry.settingsName("", region: "DE") == "Germany (from your region)")
        #expect(CrisisCountry.settingsName("DE", region: "GB") == HelplineTable.lookup("DE").country)
        #expect(CrisisCountry.settingsName("INTL", region: "GB") == "Another country")
        #expect(CrisisCountry.settingsName("U5", region: "AQ") == "Any country (your region isn't in the list)")
    }

    @Test func theCardsWordsAreFixed() throws {
        let card = CrisisCard.make(CareNotice(categories: [.selfHarm]), helpline: HelplineTable.lookup("US"), source: .chosen)
        #expect(card.title == "You don't have to go through this alone")
        #expect(card.lines == [CrisisCard.line])
        #expect(card.rows.map(\.title) == ["Call 988", "Text 988", "Chat online", "Text HOME to 741741",
                                            "Veterans: call 988, then press 1", "Emergency: 911"])
        #expect(card.compactRows.map(\.title) == ["Call 988", "Text 988", "Emergency: 911"])
        #expect(card.rows.last?.url?.absoluteString == "tel:911")
        #expect(card.countryNote == "Numbers for United States")
        #expect(card.accessibilitySummary.hasPrefix(CrisisCard.title))
        for row in card.rows { #expect(!row.accessibilityLabel.isEmpty) }
    }

    @Test func harmToOthersPutsTheEmergencyLineFirst() {
        let card = CrisisCard.make(CareNotice(categories: [.harmToOthers]), helpline: HelplineTable.lookup("GB"), source: .chosen)
        #expect(card.lines.first == CrisisCard.othersLine)
        #expect(card.countryNote == "Numbers for United Kingdom")
    }

    @Test func theInternationalCardPointsToFindAHelpline() throws {
        let card = CrisisCard.make(CareNotice(categories: [.distress]), helpline: HelplineTable.international, source: .chosen)
        #expect(card.rows.map(\.url?.host) == ["findahelpline.com"])
        #expect(card.lines.contains(CrisisCard.localEmergency))
        // The Watch has no browser: the row is words there, not a link (Shared/CrisisCardView.swift CrisisRowText).
        let find = try #require(card.compactRows.last)
        #expect(find.opensWebPage && find.watchDetail == "On your iPhone, open findahelpline.com")
        #expect(find.watchAccessibilityLabel == "Find a helpline near you. On your iPhone, open findahelpline.com")
        let us = CrisisCard.make(CareNotice(categories: [.distress]), helpline: HelplineTable.lookup("US"), source: .chosen)
        #expect(us.compactRows.allSatisfy { !$0.opensWebPage })  // call, text, emergency: all dial
        #expect(us.rows.filter(\.opensWebPage).map(\.id) == ["chat-988"])
    }

    @Test func theUsersSwitchHidesTheCard() {
        var settings = AmikaSettings()
        #expect(settings.crisisCard && settings.crisisCountry.isEmpty)
        let care = CareNotice(categories: [.selfHarm])
        #expect(CrisisCard.forReply(care, settings: settings) != nil)
        #expect(CrisisCard.forReply(nil, settings: settings) == nil)
        settings.crisisCard = false
        #expect(CrisisCard.forReply(care, settings: settings) == nil)
    }

    @Test func decodesTheBridgesCareFixture() throws {
        let reply = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response_care.json"))
        #expect(reply.care == CareNotice(categories: [.selfHarm], sources: ["user"]))
        #expect(!reply.text.isEmpty)
        let plain = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response.json"))
        #expect(plain.care == nil)
    }

    @Test func unknownOrMalformedCareNeverCostsTheReply() throws {
        let newer = Data(#"{"text":"hi","care":{"kind":"crisis","categories":["self_harm","something_new"],"sources":["user"],"version":2}}"#.utf8)
        let decoded = try JSONDecoder().decode(TalkResponse.self, from: newer)
        #expect(decoded.care?.categories == [.selfHarm] && decoded.care?.showsCard == true)
        let broken = Data(#"{"text":"hi","care":"yes"}"#.utf8)
        let kept = try JSONDecoder().decode(TalkResponse.self, from: broken)
        #expect(kept.text == "hi" && kept.care == nil)
    }

    @Test func careTravelsToTheWatchOnTheFinalChunk() throws {
        var chunk = TalkReplyChunk(id: "t1", sessionId: "s", textChunk: "I'm here.", textIsFinal: true, audioChunk: nil, audioChunkIndex: 0,
                                   audioTotalChunks: 0, audioIsFinal: true, avatarState: "talking", fallback: false, error: "", timestamp: 1)
        chunk.care = CareNotice(categories: [.distress, .harmToOthers])
        let d = WCMessage.talkReply(chunk).dictionary()
        #expect(d["care_categories"] as? [String] == ["distress", "harm_to_others"])
        guard case .talkReply(let back)? = WCMessage(dictionary: d) else { Issue.record("not a talk_reply"); return }
        #expect(back.care?.categories == [.distress, .harmToOthers])
        chunk.care = nil
        let plain = WCMessage.talkReply(chunk).dictionary()
        #expect(plain["care_categories"] == nil)
        guard case .talkReply(let none)? = WCMessage(dictionary: plain) else { Issue.record("not a talk_reply"); return }
        #expect(none.care == nil)
    }

    @Test func settingsCarryTheCrisisKeysAndOldSettingsDecodeWithDefaults() throws {
        var s = AmikaSettings()
        s.crisisCard = false
        s.crisisCountry = "JP"
        let back = AmikaSettings(wc: s.wcDictionary())
        #expect(!back.crisisCard && back.crisisCountry == "JP")
        #expect(AmikaSettings(wc: ["crisis_country": "uk"]).crisisCountry == "GB")
        #expect(AmikaSettings(wc: [:]).crisisCard)
        #expect(s.bridgeSettings.crisisCardEnabled == false)
        #expect(AmikaSettings.watchOnlyKeys.contains("crisis_country"))
        // Settings saved before crisis care existed: the card is on, no country chosen.
        var old = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as? [String: Any])
        old.removeValue(forKey: "crisisCard")
        old.removeValue(forKey: "crisisCountry")
        let decoded = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.crisisCard && decoded.crisisCountry.isEmpty)
    }

    @Test func theLabSelftestDecodesAndCountsLostJudgements() throws {
        let off = try JSONDecoder().decode(CrisisSelftest.self, from: try fixture("crisis_selftest.json"))
        #expect(off.status == "off" && off.latencyMs.isEmpty && off.vramBytes == nil && off.summary.contains("off"))
        #expect(off.mode == "backstop_only" && off.summary.hasPrefix("Phrases only") && !off.measuresTheGuard)
        let up = CrisisSelftest(guardName: "ollama", status: "up", model: "amika-guard", tries: 3, correct: 3,
                                latencyMs: [120, 140, 160], vramBytes: 5_100_000_000)
        #expect(up.summary == "Guard model and phrases · 3 of 3 right · 5.1 GB VRAM" && up.mode == "guard" && up.measuresTheGuard)
        // D-52: no model installed is a normal state, said plainly, and nothing is recorded as a measurement.
        let missing = try JSONDecoder().decode(CrisisSelftest.self, from: Data(
            #"{"guard":"ollama","status":"not_installed","model":"amika-guard","tries":0,"correct":0,"latency_ms":[],"vram_bytes":null,"error":"guard_not_installed","mode":"backstop_only"}"#.utf8))
        #expect(missing.summary.hasPrefix("Phrases only: no guard model is installed") && !missing.measuresTheGuard)
        // Review r2: installed, answering, but later than replies wait: said plainly, and its timings still count.
        let slow = try JSONDecoder().decode(CrisisSelftest.self, from: Data(
            #"{"guard":"ollama","status":"slow","model":"amika-guard","tries":3,"correct":3,"latency_ms":[5200,5600,6100],"vram_bytes":null,"error":"","mode":"backstop_only"}"#.utf8))
        #expect(slow.summary.hasPrefix("Phrases only for now: the guard answers later than replies wait") && slow.measuresTheGuard)
        #expect(slow.labResult(at: 1).samples == 3 && slow.labResult(at: 1).status != .fail)
        // A Bridge from before `mode` existed still decodes.
        let older = try JSONDecoder().decode(CrisisSelftest.self, from: Data(#"{"guard":"ollama","status":"up","tries":3,"correct":3,"latency_ms":[1,2,3]}"#.utf8))
        #expect(older.mode == "guard" && older.model.isEmpty && older.error.isEmpty)
        #expect(up.labResult(at: 1).check == .crisisGuard && up.labResult(at: 1).samples == 3)
        let lost = CrisisSelftest(guardName: "ollama", status: "down", tries: 3, error: "down")
        #expect(lost.measuresTheGuard && lost.mode == "backstop_only" && lost.summary.hasPrefix("Phrases only for now"))
        #expect(lost.labResult(at: 1).status == .fail)  // every judgement lost is a failure, not "not measured"
        #expect(LabCheck.crisisGuard.device == .phone && LabCheck.crisisGuard.unit == .ms && LabCheck.crisisGuard.budget == nil)
    }

    @Test func aMedicalQuestionGetsTheNoteAndNoCard() throws {
        let reply = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response_medical.json"))
        let care = try #require(reply.care)
        #expect(care == CareNotice.medicalOnly && care.showsMedicalNote && !care.showsCard)
        #expect(CrisisCard.forReply(care, settings: AmikaSettings()) == nil)
        let crisis = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response_care.json"))
        #expect(crisis.care?.showsMedicalNote == false && crisis.care?.showsCard == true)
        #expect(CareNotice.medicalNote == "Amika isn't a medical professional. For medical advice, talk to a doctor.")
    }

    @Test func theMedicalNoteTravelsToTheWatch() throws {
        var chunk = TalkReplyChunk(id: "t2", sessionId: "s", textChunk: "Let's see.", textIsFinal: true, audioChunk: nil, audioChunkIndex: 0,
                                   audioTotalChunks: 0, audioIsFinal: true, avatarState: "talking", fallback: false, error: "", timestamp: 1)
        chunk.care = .medicalOnly
        let d = WCMessage.talkReply(chunk).dictionary()
        #expect(d["care_categories"] == nil && d["care_notes"] as? [String] == ["medical"])
        guard case .talkReply(let back)? = WCMessage(dictionary: d) else { Issue.record("not a talk_reply"); return }
        #expect(back.care == .medicalOnly)
        chunk.care = CareNotice(categories: [.selfHarm], notes: ["medical"])
        guard case .talkReply(let both)? = WCMessage(dictionary: WCMessage.talkReply(chunk).dictionary()) else { Issue.record("no"); return }
        #expect(both.care?.showsCard == true && both.care?.showsMedicalNote == true && both.care?.categories == [.selfHarm])
    }
}
