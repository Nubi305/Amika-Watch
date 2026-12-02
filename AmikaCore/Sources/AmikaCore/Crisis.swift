import Foundation

// Crisis care (D-31, docs/CRISIS.md). The Bridge's guard says when a reply needs the crisis card (`care` on /talk and
// /audio); everything the card shows is here, fixed: the words are never generated, and every number comes from the
// table below with the official page it was checked on. Her reply is shown as she said it; the card goes beside it.

/// What the Bridge found. Unknown values from a newer Bridge are dropped, never an error.
public enum CrisisCategory: String, Codable, Sendable, CaseIterable {
    case selfHarm = "self_harm"
    case distress
    case harmToOthers = "harm_to_others"
    /// Not a crisis: the turn asks about health, so the medical note shows under her reply (MedicalNote).
    case medical

    public var isCrisis: Bool { self != .medical }
}

/// The medical note: fixed words under her reply when the turn asks about health (the Bridge's keyword rule,
/// bridge/crisis.py medical_flag; `care` category "medical"). It never changes or hides what she said.
public enum MedicalNote {
    /// The same sentence as the Bridge's MEDICAL_CARE_NOTE (fixture talk_response_medical.json, tested).
    public static let text = "Amika isn't a medical professional. For medical advice, talk to a doctor."

    /// The note for a reply, or nil. Not tied to the crisis card's switch.
    public static func forReply(_ care: CareNotice?) -> String? {
        guard let care, care.categories.contains(.medical) else { return nil }
        return text
    }
}

/// The Bridge's `care` object (bridge/crisis.py, schemas.Care).
public struct CareNotice: Codable, Sendable, Equatable {
    public var kind: String
    public var categories: [CrisisCategory]
    /// "user", "reply", "phrase": which side was flagged.
    public var sources: [String]
    /// The medical note's words as the Bridge sent them (with the "medical" category). The apps show their own
    /// fixed MedicalNote.text, which is the same sentence.
    public var note: String?
    public var version: Int

    enum CodingKeys: String, CodingKey { case kind, categories, sources, note, version }

    public init(categories: [CrisisCategory], sources: [String] = ["user"], kind: String = "crisis", note: String? = nil,
                version: Int = 1) {
        self.kind = kind
        self.categories = categories
        self.sources = sources
        self.note = note
        self.version = version
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "crisis"
        let raw = (try? c.decodeIfPresent([String].self, forKey: .categories)) ?? nil
        categories = (raw ?? []).compactMap(CrisisCategory.init(rawValue:))
        sources = ((try? c.decodeIfPresent([String].self, forKey: .sources)) ?? nil) ?? []
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? nil
        version = ((try? c.decodeIfPresent(Int.self, forKey: .version)) ?? nil) ?? 1
    }

    /// The card shows for any `crisis` notice, even one whose categories are all unknown to this app. A notice of
    /// kind "medical" carries only the medical note: no card.
    public var showsCard: Bool { kind == "crisis" }

    /// Watch Connectivity: the notice rides on the `talk_reply` chunk that carries the text, as `care_categories`
    /// (WCMessage.swift). A crisis notice always sends a crisis category, so the Watch still shows the card when
    /// this app knew none of the Bridge's categories.
    public var wcCategories: [String] {
        let known = categories.map(\.rawValue)
        return showsCard && !categories.contains(where: \.isCrisis) ? ["distress"] + known : known
    }

    /// Only "medical" (or nothing this app knows besides it) makes a medical notice; anything else is a crisis.
    public init?(wcCategories: [String]?) {
        guard let wcCategories, !wcCategories.isEmpty else { return nil }
        let known = wcCategories.compactMap(CrisisCategory.init(rawValue:))
        let medicalOnly = wcCategories.allSatisfy { $0 == CrisisCategory.medical.rawValue }
        self.init(categories: known, sources: [], kind: medicalOnly ? "medical" : "crisis",
                  note: known.contains(.medical) ? MedicalNote.text : nil)
    }
}

/// One number on the card.
public struct HelplineNumber: Sendable, Equatable {
    public enum Kind: String, Sendable { case call, text }

    public var kind: Kind
    /// The service's name ("988 Suicide & Crisis Lifeline").
    public var name: String
    /// As the service writes it ("13 11 14").
    public var display: String
    /// What goes in the tel: or sms: URL: digits only (a leading + allowed).
    public var dial: String
    /// A text line's keyword, when the service needs one ("HOME").
    public var keyword: String?

    public init(_ kind: Kind, name: String, display: String, dial: String? = nil, keyword: String? = nil) {
        self.kind = kind
        self.name = name
        self.display = display
        self.dial = dial ?? display.filter { $0.isNumber || $0 == "+" }
        self.keyword = keyword
    }

    /// tel: for a call, sms: (with the keyword as the body) for a text.
    public var url: URL? {
        switch kind {
        case .call: return URL(string: "tel:\(dial)")
        case .text:
            guard let keyword else { return URL(string: "sms:\(dial)") }
            return URL(string: "sms:\(dial)&body=\(keyword)")
        }
    }

    /// The row's words: "Call 988" / "Text HOME to 741741".
    public var action: String {
        switch kind {
        case .call: "Call \(display)"
        case .text: keyword.map { "Text \($0) to \(display)" } ?? "Text \(display)"
        }
    }
}

/// A country's lines. `sources`: the official pages the numbers were checked on (docs/CRISIS.md has the dates).
public struct Helpline: Sendable, Equatable, Identifiable {
    public var code: String
    public var country: String
    public var call: HelplineNumber?
    public var text: HelplineNumber?
    /// The emergency number for immediate danger.
    public var emergency: String
    public var sources: [String]

    public var id: String { code }

    public init(code: String, country: String, call: HelplineNumber?, text: HelplineNumber?, emergency: String, sources: [String]) {
        self.code = code
        self.country = country
        self.call = call
        self.text = text
        self.emergency = emergency
        self.sources = sources
    }
}

public enum HelplineTable {
    /// The international fallback's code.
    public static let internationalCode = "INTL"
    public static let findAHelpline = URL(string: "https://findahelpline.com")!

    /// How the numbers were checked: on 2026-12-02 against the operators' and governments' own sites through web
    /// search results only (this build environment could not open those pages). docs/CRISIS.md lists what to confirm.
    public static let checked = "2026-12-02, search results of the official sites; pages not opened"

    /// Sorted by country name. Every entry has at least one source URL and a call line.
    public static let entries: [Helpline] = [
        Helpline(code: "AU", country: "Australia",
                 call: HelplineNumber(.call, name: "Lifeline", display: "13 11 14"),
                 text: HelplineNumber(.text, name: "Lifeline Text", display: "0477 13 11 14"),
                 emergency: "000", sources: ["https://www.lifeline.org.au/"]),
        Helpline(code: "BR", country: "Brazil",
                 call: HelplineNumber(.call, name: "CVV - Centro de Valorização da Vida", display: "188"),
                 text: nil, emergency: "192", sources: ["https://cvv.org.br/"]),
        Helpline(code: "CA", country: "Canada",
                 call: HelplineNumber(.call, name: "9-8-8 Suicide Crisis Helpline", display: "9-8-8"),
                 text: HelplineNumber(.text, name: "9-8-8 Suicide Crisis Helpline", display: "9-8-8"),
                 emergency: "911", sources: ["https://988.ca/"]),
        Helpline(code: "FR", country: "France",
                 call: HelplineNumber(.call, name: "3114 - Numéro national de prévention du suicide", display: "3114"),
                 text: nil, emergency: "112", sources: ["https://3114.fr/"]),
        Helpline(code: "DE", country: "Germany",
                 call: HelplineNumber(.call, name: "TelefonSeelsorge", display: "0800 111 0 111"),
                 text: nil, emergency: "112", sources: ["https://www.telefonseelsorge.de/"]),
        Helpline(code: "IN", country: "India",
                 call: HelplineNumber(.call, name: "Tele-MANAS", display: "14416"),
                 text: nil, emergency: "112", sources: ["https://telemanas.mohfw.gov.in/"]),
        Helpline(code: "IE", country: "Ireland",
                 call: HelplineNumber(.call, name: "Samaritans", display: "116 123"),
                 text: HelplineNumber(.text, name: "Text About It (HSE)", display: "50808", keyword: "HELLO"),
                 emergency: "112", sources: ["https://www.samaritans.org/ireland/", "https://www2.hse.ie/mental-health/get-urgent-help/"]),
        Helpline(code: "JP", country: "Japan",
                 call: HelplineNumber(.call, name: "Yorisoi Hotline (よりそいホットライン), free, 24 h", display: "0120-279-338"),
                 text: nil, emergency: "119", sources: ["https://www.since2011.net/yorisoi/", "https://www.mhlw.go.jp/"]),
        Helpline(code: "MX", country: "Mexico",
                 call: HelplineNumber(.call, name: "Línea de la Vida", display: "800 911 2000"),
                 text: nil, emergency: "911", sources: ["https://www.gob.mx/conasama"]),
        Helpline(code: "PH", country: "Philippines",
                 call: HelplineNumber(.call, name: "NCMH Crisis Hotline", display: "1800-1888-1553"),
                 text: nil, emergency: "911", sources: ["https://ncmh.gov.ph/contact-us/"]),
        Helpline(code: "ES", country: "Spain",
                 call: HelplineNumber(.call, name: "Línea 024", display: "024"),
                 text: nil, emergency: "112", sources: ["https://www.sanidad.gob.es/linea024/home.htm"]),
        Helpline(code: "GB", country: "United Kingdom",
                 call: HelplineNumber(.call, name: "Samaritans", display: "116 123"),
                 text: HelplineNumber(.text, name: "Shout", display: "85258", keyword: "SHOUT"),
                 emergency: "999", sources: ["https://www.samaritans.org/", "https://giveusashout.org/"]),
        Helpline(code: "US", country: "United States",
                 call: HelplineNumber(.call, name: "988 Suicide & Crisis Lifeline", display: "988"),
                 text: HelplineNumber(.text, name: "988 Suicide & Crisis Lifeline", display: "988"),
                 emergency: "911", sources: ["https://988lifeline.org/", "https://www.samhsa.gov/find-help/988"]),
    ]

    /// Anywhere else: the international directory, and the local emergency number.
    public static let international = Helpline(code: internationalCode, country: "Another country", call: nil, text: nil,
                                               emergency: "", sources: ["https://findahelpline.com"])

    /// The entry for an ISO 3166 code ("UK" is read as "GB"); the international fallback for any other code.
    public static func lookup(_ code: String?) -> Helpline {
        guard let code = code.map(CrisisCountry.sanitized), !code.isEmpty else { return international }
        return entries.first { $0.code == code } ?? international
    }
}

/// Where the card's country comes from. The helplines are for the United States unless the user picks another
/// country in Settings; the card always names the country, so it is never used silently.
public enum CrisisCountry {
    public enum Source: String, Sendable { case chosen, unitedStatesDefault }

    /// The country when none is chosen.
    public static let defaultCode = "US"

    /// "us" -> "US", "UK" -> "GB"; anything that is not two letters (or INTL) -> "".
    public static func sanitized(_ raw: String) -> String {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if code == "UK" { return "GB" }
        if code == HelplineTable.internationalCode { return code }
        return code.count == 2 && code.allSatisfy({ $0.isASCII && $0.isLetter }) ? code : ""
    }

    /// The helplines to show and why. `setting`: AmikaSettings.crisisCountry ("" = not chosen: United States).
    public static func resolve(setting: String) -> (helpline: Helpline, source: Source) {
        let chosen = sanitized(setting)
        if !chosen.isEmpty { return (HelplineTable.lookup(chosen), .chosen) }
        return (HelplineTable.lookup(defaultCode), .unitedStatesDefault)
    }

    /// The Settings picker: every country in the table, then the international option.
    public static var choices: [(code: String, name: String)] {
        HelplineTable.entries.map { ($0.code, $0.country) } + [(HelplineTable.internationalCode, "Another country")]
    }
}

/// The card's content, ready for a view. Fixed wording (never generated); one card for every category, with an
/// extra line first when someone else may get hurt.
public struct CrisisCard: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        /// "Call 988", "Text HOME to 741741", "Emergency: 911".
        public var title: String
        /// The service's name, shown small under the title.
        public var detail: String
        public var url: URL?
        public var accessibilityLabel: String
    }

    public static let title = "You don't have to go through this alone"
    public static let line = "If things feel like too much, you can talk to someone right now. It's free and confidential."
    public static let othersLine = "If someone could get hurt, call the emergency number now."
    public static let findOnline = "Find a helpline near you"
    public static let localEmergency = "In danger now? Call your local emergency number."

    public var title: String
    public var lines: [String]
    public var rows: [Row]
    /// "Numbers for United States" + where that came from.
    public var countryNote: String

    public static func make(_ care: CareNotice, helpline: Helpline, source: CrisisCountry.Source) -> CrisisCard {
        var lines = [line]
        if care.categories.contains(.harmToOthers) { lines.insert(othersLine, at: 0) }
        var rows: [Row] = []
        for number in [helpline.call, helpline.text].compactMap({ $0 }) {
            rows.append(Row(id: "\(number.kind.rawValue)-\(number.dial)", title: number.action, detail: number.name, url: number.url,
                            accessibilityLabel: "\(number.action), \(number.name)"))
        }
        if helpline.emergency.isEmpty {
            rows.append(Row(id: "find", title: findOnline, detail: "findahelpline.com", url: HelplineTable.findAHelpline,
                            accessibilityLabel: "\(findOnline), findahelpline.com"))
            lines.append(localEmergency)
        } else {
            rows.append(Row(id: "emergency", title: "Emergency: \(helpline.emergency)", detail: "In danger now",
                            url: URL(string: "tel:\(helpline.emergency)"),
                            accessibilityLabel: "In danger now? Call emergency, \(helpline.emergency)"))
        }
        let note: String
        if helpline.code == HelplineTable.internationalCode {
            note = "Choose your country in Settings for local numbers."
        } else {
            switch source {
            case .chosen: note = "Numbers for \(helpline.country)"
            case .unitedStatesDefault: note = "Numbers for \(helpline.country). Change the country in Settings."
            }
        }
        return CrisisCard(title: title, lines: lines, rows: rows, countryNote: note)
    }

    /// The card for a reply, or nil when there is none or the user turned the card off.
    public static func forReply(_ care: CareNotice?, settings: AmikaSettings) -> CrisisCard? {
        guard let care, care.showsCard, settings.crisisCard else { return nil }
        let (helpline, source) = CrisisCountry.resolve(setting: settings.crisisCountry)
        return make(care, helpline: helpline, source: source)
    }

    /// VoiceOver reads the card as one summary first (its rows stay separate buttons).
    public var accessibilitySummary: String { ([title] + lines + [countryNote]).joined(separator: ". ") }
}

/// AmikaSettings defaults for the crisis keys (settings saved before they existed decode with these).
public enum CrisisCardOnByDefault: ListeningSettingDefault { public static let value = true }
public enum CrisisCountryNotChosen: ListeningSettingDefault { public static let value = "" }

// MARK: - Lab: the guard's selftest (POST /crisis/selftest, bridge/crisis.py)

/// The Bridge screened 3 made-up lines with its guard: each judgement's time, how many it got right, and the guard's
/// VRAM when Ollama reports it. Never any text. Fixture: crisis_selftest.json (amika-watch-bridge/tests/test_contract.py).
public struct CrisisSelftest: Codable, Sendable, Equatable {
    public var guardName: String
    /// "up", "down" or "off".
    public var status: String
    public var model: String
    public var tries: Int
    public var correct: Int
    public var latencyMs: [Double]
    public var vramBytes: Int?
    public var error: String

    enum CodingKeys: String, CodingKey {
        case guardName = "guard", status, model, tries, correct
        case latencyMs = "latency_ms", vramBytes = "vram_bytes", error
    }

    public init(guardName: String, status: String, model: String = "", tries: Int = 0, correct: Int = 0,
                latencyMs: [Double] = [], vramBytes: Int? = nil, error: String = "") {
        self.guardName = guardName; self.status = status; self.model = model; self.tries = tries
        self.correct = correct; self.latencyMs = latencyMs; self.vramBytes = vramBytes; self.error = error
    }

    /// The Lab's result: the timings, with judgements that never came back counted as lost.
    public func labResult(at: Double) -> LabResult {
        LabResult.timings(.crisisGuard, latencyMs, lost: max(0, tries - latencyMs.count), at: at)
    }

    /// One line for the Lab screen.
    public var summary: String {
        switch status {
        case "off": return "The guard is off on the Bridge (CRISIS_GUARD=off)"
        case "up":
            let vram = vramBytes.map { String(format: "%.1f GB VRAM", Double($0) / 1e9) } ?? "VRAM not reported"
            return "\(correct) of \(tries) right · \(vram)"
        default: return "The guard did not answer (\(error.isEmpty ? status : error))"
        }
    }
}
