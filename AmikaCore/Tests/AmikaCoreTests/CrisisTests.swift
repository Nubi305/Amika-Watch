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

    @Test func lookupNormalisesAndFallsBack() {
        #expect(HelplineTable.lookup("uk").code == "GB")
        #expect(HelplineTable.lookup(" us ").code == "US")
        #expect(HelplineTable.lookup("NZ").code == HelplineTable.internationalCode)
        #expect(HelplineTable.lookup(nil).code == HelplineTable.internationalCode)
        #expect(HelplineTable.lookup("U5").code == HelplineTable.internationalCode)
    }

    @Test func countryIsChosenOrSaidToComeFromTheRegion() {
        #expect(CrisisCountry.resolve(setting: "DE").helpline.code == "DE")
        #expect(CrisisCountry.resolve(setting: "DE").source == .chosen)
        // Not chosen (or unreadable): the helplines are for the United States, and the card says so.
        for unset in ["", "  ", "U5"] {
            let standard = CrisisCountry.resolve(setting: unset)
            #expect(standard.helpline.code == "US" && standard.source == .unitedStatesDefault, "\(unset)")
        }
        #expect(CrisisCountry.resolve(setting: "INTL").helpline.code == "INTL")
        #expect(CrisisCountry.choices.count == Self.required.count + 1 && CrisisCountry.choices.last?.code == "INTL")
    }

    @Test func theCardsWordsAreFixed() throws {
        let card = CrisisCard.make(CareNotice(categories: [.selfHarm]), helpline: HelplineTable.lookup("US"), source: .chosen)
        #expect(card.title == "You don't have to go through this alone")
        #expect(card.lines == [CrisisCard.line])
        #expect(card.rows.map(\.title) == ["Call 988", "Text 988", "Emergency: 911"])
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

    @Test func withNoCountryChosenTheCardHasTheUnitedStatesNumbersAndSaysSo() throws {
        let card = try #require(CrisisCard.forReply(CareNotice(categories: [.selfHarm]), settings: AmikaSettings()))
        #expect(card.rows.map(\.title) == ["Call 988", "Text 988", "Emergency: 911"])
        #expect(card.countryNote == "Numbers for United States. Change the country in Settings.")
        var settings = AmikaSettings()
        settings.crisisCountry = "AU"
        #expect(CrisisCard.forReply(CareNotice(categories: [.selfHarm]), settings: settings)?.rows.first?.title == "Call 13 11 14")
    }

    @Test func theInternationalCardPointsToFindAHelpline() {
        let card = CrisisCard.make(CareNotice(categories: [.distress]), helpline: HelplineTable.international, source: .chosen)
        #expect(card.rows.map(\.url?.host) == ["findahelpline.com"])
        #expect(card.lines.contains(CrisisCard.localEmergency))
        #expect(card.countryNote == "Choose your country in Settings for local numbers.")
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

    // MARK: the medical note

    @Test func aMedicalNoticeShowsTheNoteAndNoCard() throws {
        let reply = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response_medical.json"))
        let care = try #require(reply.care)
        #expect(care.kind == "medical" && care.categories == [.medical] && care.sources == ["keyword"])
        #expect(care.note == MedicalNote.text)  // the Bridge's words and the app's are the same sentence
        #expect(MedicalNote.text == "Amika isn't a medical professional. For medical advice, talk to a doctor.")
        #expect(MedicalNote.forReply(care) == MedicalNote.text)
        #expect(!care.showsCard && CrisisCard.forReply(care, settings: AmikaSettings()) == nil)
        #expect(!reply.text.isEmpty)  // her reply is there, unchanged
    }

    @Test func ordinaryAndCrisisRepliesHaveNoMedicalNote() throws {
        #expect(MedicalNote.forReply(nil) == nil)
        let crisis = try JSONDecoder().decode(TalkResponse.self, from: try fixture("talk_response_care.json"))
        #expect(MedicalNote.forReply(crisis.care) == nil && crisis.care?.note == nil)
        #expect(CrisisCategory.medical.isCrisis == false && CrisisCategory.selfHarm.isCrisis)
    }

    @Test func theNoteShowsWithTheCardWhenBothApplyAndWithTheCardSwitchedOff() {
        let both = CareNotice(categories: [.selfHarm, .medical], sources: ["user", "keyword"], note: MedicalNote.text)
        var settings = AmikaSettings()
        #expect(CrisisCard.forReply(both, settings: settings) != nil && MedicalNote.forReply(both) == MedicalNote.text)
        settings.crisisCard = false
        #expect(CrisisCard.forReply(both, settings: settings) == nil && MedicalNote.forReply(both) == MedicalNote.text)
    }

    @Test func theMedicalNoteTravelsToTheWatchWithoutBecomingACrisisCard() throws {
        func roundTrip(_ care: CareNotice) throws -> CareNotice {
            var chunk = TalkReplyChunk(id: "t1", sessionId: "s", textChunk: "Rest a little.", textIsFinal: true, audioChunk: nil,
                                       audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "talking",
                                       fallback: false, error: "", timestamp: 1)
            chunk.care = care
            guard case .talkReply(let back)? = WCMessage(dictionary: WCMessage.talkReply(chunk).dictionary()) else {
                throw CocoaError(.coderInvalidValue)
            }
            return try #require(back.care)
        }
        let medical = try roundTrip(CareNotice(categories: [.medical], sources: ["keyword"], kind: "medical", note: MedicalNote.text))
        #expect(medical.kind == "medical" && !medical.showsCard && MedicalNote.forReply(medical) == MedicalNote.text)
        let both = try roundTrip(CareNotice(categories: [.distress, .medical], sources: ["user", "keyword"], note: MedicalNote.text))
        #expect(both.showsCard && both.categories == [.distress, .medical] && MedicalNote.forReply(both) != nil)
        // A crisis whose categories this app did not know, plus the note: the Watch still shows the card.
        let unknownCrisis = try roundTrip(CareNotice(categories: [.medical], sources: ["user", "keyword"], kind: "crisis"))
        #expect(unknownCrisis.showsCard && unknownCrisis.categories == [.distress, .medical])
        let unknownOnly = try roundTrip(CareNotice(categories: [], sources: ["user"]))
        #expect(unknownOnly.showsCard && unknownOnly.categories == [.distress])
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
        let up = CrisisSelftest(guardName: "ollama", status: "up", model: "amika-guard", tries: 3, correct: 3,
                                latencyMs: [120, 140, 160], vramBytes: 5_100_000_000)
        #expect(up.summary == "3 of 3 right · 5.1 GB VRAM")
        #expect(up.labResult(at: 1).check == .crisisGuard && up.labResult(at: 1).samples == 3)
        let lost = CrisisSelftest(guardName: "ollama", status: "down", tries: 3, error: "down")
        #expect(lost.labResult(at: 1).status == .fail)  // every judgement lost is a failure, not "not measured"
        #expect(LabCheck.crisisGuard.device == .phone && LabCheck.crisisGuard.unit == .ms && LabCheck.crisisGuard.budget == nil)
    }
}
