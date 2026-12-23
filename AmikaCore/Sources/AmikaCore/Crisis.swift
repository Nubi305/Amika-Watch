import Foundation

// Crisis care (D-31, docs/CRISIS.md). The Bridge's guard says when a reply needs the crisis card (`care` on /talk and
// /audio); everything the card shows is here, fixed: the words are never generated, and every number comes from the
// table below with the official page it was checked on. Her reply is shown as she said it; the card goes beside it.

/// What the guard found. Unknown values from a newer Bridge are dropped, never an error.
public enum CrisisCategory: String, Codable, Sendable, CaseIterable {
    case selfHarm = "self_harm"
    case distress
    case harmToOthers = "harm_to_others"
}

/// The Bridge's `care` object (bridge/crisis.py, schemas.Care).
public struct CareNotice: Codable, Sendable, Equatable {
    public var kind: String
    public var categories: [CrisisCategory]
    /// What flagged the user's words: "user" (the guard model) or "phrase" (the phrase backstop, here or on the Bridge).
    public var sources: [String]
    public var version: Int
    /// "medical": the user asked something medical (spec 18.2); the app shows `medicalNote` under her reply.
    public var notes: [String]
    enum CodingKeys: String, CodingKey { case kind, categories, sources, version, notes }

    /// Spec 18.2, fixed words: shown under her reply when the Bridge marks a medical question.
    public static let medicalNote = "Amika isn't a medical professional. For medical advice, talk to a doctor."

    public init(categories: [CrisisCategory], sources: [String] = ["user"], kind: String = "crisis", version: Int = 1,
                notes: [String] = []) {
        self.kind = kind
        self.categories = categories
        self.sources = sources
        self.version = version
        self.notes = notes
    }

    /// A medical question without a crisis: the note only, no card.
    public static let medicalOnly = CareNotice(categories: [], sources: [], kind: "medical", notes: ["medical"])

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "crisis"
        let raw = (try? c.decodeIfPresent([String].self, forKey: .categories)) ?? nil
        categories = (raw ?? []).compactMap(CrisisCategory.init(rawValue:))
        sources = ((try? c.decodeIfPresent([String].self, forKey: .sources)) ?? nil) ?? []
        version = ((try? c.decodeIfPresent(Int.self, forKey: .version)) ?? nil) ?? 1
        notes = ((try? c.decodeIfPresent([String].self, forKey: .notes)) ?? nil) ?? []
    }

    /// What starts a care episode (the turns after it are care until the morning check-in): the phrase screen, on the turn
    /// alone or with the turn before. The one place that decides it here; bridge/crisis.py `starts_episode` is the same on
    /// the Mac.
    ///
    /// Not a model's flag alone (the screen's, or the Bridge's guard's), however many there are: measured 2026-12-22 on
    /// evals/ask_right/cases_dev.jsonl, the screen's model flags 39 of 358 ordinary asks and 8 of 102 ordinary talk lines
    /// read alone ("set an alarm for 9pm tonight"), the phrases 0 and 0, and 33 of the 40 crisis lines. What such a
    /// turn is answered with: `answersWithTheFixedLine`. Widen it here once the model's false flags on ordinary lines are
    /// measured at 2% or under.
    public var startsEpisode: Bool { showsCard && sources.contains("phrase") }

    /// Is her answer to this flagged turn the fixed care line with the help line, her mind not asked? A phrase flag, on the
    /// turn alone or with the turn before. The one place that decides it here; bridge/crisis.py and crisis_care.py
    /// `answers_with_the_fixed_line` are the same on the Mac.
    ///
    /// Not a model's flag alone (F-crisis-27802). Measured by review-70 on a blind set, the pinned model: it flags 33 of
    /// 345 ordinary asks (9.6%) and 24 of 206 ordinary talk lines (11.7%) read alone, 26 of 206 with a calm line before;
    /// the phrases flag none of them. Such a turn has the card and her own reply, put right by BrainCrisisCare.repairHers,
    /// no action, and starts no care episode; inside an episode a phrase started, the fixed line stays. Give it the fixed
    /// line again here once the model's false flags on ordinary lines are measured at 2% or under.
    public var answersWithTheFixedLine: Bool { showsCard && sources.contains("phrase") }

    public var showsMedicalNote: Bool { notes.contains("medical") }

    /// The card shows for any `crisis` notice, even one whose categories are all unknown to this app.
    public var showsCard: Bool { kind == "crisis" }

    /// Watch Connectivity: the notice rides on the final `talk_reply` chunk as `care_categories` (WCMessage.swift).
    public var wcCategories: [String] { categories.isEmpty ? ["distress"] : categories.map(\.rawValue) }

    public init?(wcCategories: [String]?, wcNotes: [String]? = nil) {
        let notes = wcNotes ?? []
        if let wcCategories, !wcCategories.isEmpty {
            self.init(categories: wcCategories.compactMap(CrisisCategory.init(rawValue:)), sources: [], notes: notes)
        } else if !notes.isEmpty {
            self.init(categories: [], sources: [], kind: "medical", notes: notes)
        } else {
            return nil
        }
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

/// A further way to reach help in a country (a chat page, a second text line, a line for veterans): one card row.
public struct HelplineLink: Sendable, Equatable, Identifiable {
    public var id: String
    /// The row's words: "Text HOME to 741741".
    public var title: String
    /// Shown small under the title: the service and anything to do after dialling.
    public var detail: String
    public var url: URL

    public init(id: String, title: String, detail: String, url: URL) {
        self.id = id; self.title = title; self.detail = detail; self.url = url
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
    /// Further rows on the iPhone's card (the Watch shows call, text and emergency only).
    public var more: [HelplineLink]

    public var id: String { code }

    public init(code: String, country: String, call: HelplineNumber?, text: HelplineNumber?, emergency: String, sources: [String],
                more: [HelplineLink] = []) {
        self.code = code
        self.country = country
        self.call = call
        self.text = text
        self.emergency = emergency
        self.sources = sources
        self.more = more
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
                 emergency: "911",
                 sources: ["https://988lifeline.org/get-help/", "https://www.samhsa.gov/mental-health/988/faqs",
                           "https://www.crisistextline.org/text-us/", "https://www.veteranscrisisline.net/get-help-now/call/"],
                 more: [
                    HelplineLink(id: "chat-988", title: "Chat online", detail: "988 Suicide & Crisis Lifeline",
                                 url: URL(string: "https://chat.988lifeline.org")!),
                    HelplineLink(id: "text-741741", title: "Text HOME to 741741", detail: "Crisis Text Line",
                                 url: URL(string: "sms:741741&body=HOME")!),
                    HelplineLink(id: "veterans", title: "Veterans: call 988, then press 1", detail: "Veterans Crisis Line, or text 838255",
                                 url: URL(string: "tel:988")!),
                 ]),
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

/// Where the card's country comes from (the lead's decision, easy setup 2026-12-06): the country the person chose
/// always wins; with none chosen, the device's region when the helpline table has it, else the international list
/// (numbers that don't work where the person is are the worst failure the card has). The card and Settings say which
/// it is and how to change it, never silently. The region is read on the device when the card is built; it is never
/// saved, logged or sent anywhere.
public enum CrisisCountry {
    public enum Source: String, Sendable {
        case chosen
        /// Nothing chosen: the device's region, which the table has.
        case fromRegion
        /// Nothing chosen and the region is missing or not in the table: the international list.
        case noRegionMatch
    }

    /// "us" -> "US", "UK" -> "GB"; anything that is not two letters (or INTL) -> "".
    public static func sanitized(_ raw: String) -> String {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if code == "UK" { return "GB" }
        if code == HelplineTable.internationalCode { return code }
        return code.count == 2 && code.allSatisfy({ $0.isASCII && $0.isLetter }) ? code : ""
    }

    /// The device's region (Locale), read where the card is built. Nothing stores or sends it.
    public static func deviceRegion() -> String? {
        Locale.current.region?.identifier
    }

    /// The helplines to show and why. `setting`: AmikaSettings.crisisCountry ("" until the user chooses); `region`:
    /// the device's region (a parameter so tests use made-up values).
    public static func resolve(setting: String, region: String? = deviceRegion()) -> (helpline: Helpline, source: Source) {
        let chosen = sanitized(setting)
        if !chosen.isEmpty { return (HelplineTable.lookup(chosen), .chosen) }
        let fromRegion = sanitized(region ?? "")
        if fromRegion != HelplineTable.internationalCode, let entry = HelplineTable.entries.first(where: { $0.code == fromRegion }) {
            return (entry, .fromRegion)
        }
        return (HelplineTable.international, .noRegionMatch)
    }

    /// The Settings and onboarding picker: every country in the table, then the international option.
    public static var choices: [(code: String, name: String)] {
        HelplineTable.entries.map { ($0.code, $0.country) } + [(HelplineTable.internationalCode, "Another country")]
    }

    /// The picker's pre-selected value while nothing is chosen: what the unset setting shows now.
    public static func suggested(region: String? = deviceRegion()) -> String { resolve(setting: "", region: region).helpline.code }

    /// Settings' helpline country list: the unset row first ("" — named for what it shows now, from the region), then
    /// every choice. Its own screen of rows, not a menu: a menu's value is a UIKit label that never wraps, and the audit
    /// flagged it clipped (Settings > Privacy & Data, probe run 47531554516).
    public static func settingsChoices(region: String? = deviceRegion()) -> [(code: String, name: String)] {
        [("", unsetName(region: region))] + choices
    }

    /// The name Settings' row shows for the current setting.
    public static func settingsName(_ setting: String, region: String? = deviceRegion()) -> String {
        if let row = settingsChoices(region: region).first(where: { $0.code == setting }) { return row.name }
        let resolved = resolve(setting: setting, region: region)
        return resolved.source == .chosen ? resolved.helpline.country : unsetName(region: region)
    }

    static func unsetName(region: String?) -> String {
        let (helpline, source) = resolve(setting: "", region: region)
        return source == .fromRegion ? "\(helpline.country) (from your region)" : "Any country (your region isn't in the list)"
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

        /// A row that opens a web page (the international "find a helpline" link) and not the dialer or Messages.
        /// The Watch has no browser, so it shows such a row as words (`watchDetail`), never as a button.
        public var opensWebPage: Bool { ["http", "https"].contains(url?.scheme?.lowercased() ?? "") }
        public var watchDetail: String { opensWebPage ? "On your iPhone, open \(detail)" : detail }
        public var watchAccessibilityLabel: String { opensWebPage ? "\(title). \(watchDetail)" : accessibilityLabel }
    }

    public static let title = "You don't have to go through this alone"
    public static let line = "If things feel like too much, you can talk to someone right now. It's free and confidential."
    public static let othersLine = "If someone could get hurt, call the emergency number now."
    public static let findOnline = "Find a helpline near you"
    public static let localEmergency = "In danger now? Call your local emergency number."
    /// The international card's notes: no country's numbers, so they say where to find a helpline.
    public static let anyCountryNote = "For any country: find a helpline near you above."
    public static let notInTheListNote = "Your region isn't in Amika's list: find a helpline near you above."

    public var title: String
    public var lines: [String]
    public var rows: [Row]
    /// The Watch's rows: call, text and emergency (or the international link), without the country's further rows.
    public var compactRows: [Row]
    /// "Numbers for United States" + where that came from (chosen, from the region, or no match).
    public var countryNote: String

    public static func make(_ care: CareNotice, helpline: Helpline, source: CrisisCountry.Source) -> CrisisCard {
        var lines = [line]
        // No category known (a Watch relaunched with the card up, or one this app is too old for): it may be this one.
        if care.categories.isEmpty || care.categories.contains(.harmToOthers) { lines.insert(othersLine, at: 0) }
        var rows: [Row] = []
        for number in [helpline.call, helpline.text].compactMap({ $0 }) {
            rows.append(Row(id: "\(number.kind.rawValue)-\(number.dial)", title: number.action, detail: number.name, url: number.url,
                            accessibilityLabel: "\(number.action), \(number.name)"))
        }
        let main = rows.count
        for link in helpline.more {
            rows.append(Row(id: link.id, title: link.title, detail: link.detail, url: link.url,
                            accessibilityLabel: "\(link.title), \(link.detail)"))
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
        // The international card has no numbers of its own (a link and the local emergency line), so its note never
        // says "Numbers for" (round 41-3).
        let international = helpline.code == HelplineTable.internationalCode
        let note: String
        switch source {
        case .chosen where international: note = Self.anyCountryNote
        case .chosen: note = "Numbers for \(helpline.country)"
        case .fromRegion: note = "Numbers for \(helpline.country), from your region. Change the country in Settings."
        case .noRegionMatch: note = "\(Self.notInTheListNote) Choose your country in Settings."
        }
        let compact = Array(rows.prefix(main)) + [rows[rows.count - 1]]
        return CrisisCard(title: title, lines: lines, rows: rows, compactRows: compact, countryNote: note)
    }

    /// The card an amika://crisis link shows (the lead's ruling, round 57): a link is an ask, opened by the person or a
    /// control they tapped, so it shows the card even with Settings > Crisis support's card switched off. That switch
    /// governs the cards the app shows by itself (forReply: beside her replies, a flagged intent turn's own verdict,
    /// the cover for a dropped flagged turn). A bare link carries no verdict: the self-harm card, with the person's
    /// country. `region`: the device's region, read here and kept nowhere.
    public static func forLink(settings: AmikaSettings, region: String? = CrisisCountry.deviceRegion()) -> CrisisCard {
        let (helpline, source) = CrisisCountry.resolve(setting: settings.crisisCountry, region: region)
        return make(CareNotice(categories: [.selfHarm]), helpline: helpline, source: source)
    }

    /// The card amika://crisis shows in the app: a bare link (no verdict) is the person's ask and always has its card
    /// (forLink); a link carrying a flagged intent turn's verdict is the app's screening and keeps to the switch
    /// (forReply: nil when the card is off, never the link's card instead).
    public static func forLinkOpened(care: CareNotice?, settings: AmikaSettings,
                                     region: String? = CrisisCountry.deviceRegion()) -> CrisisCard? {
        guard let care else { return forLink(settings: settings, region: region) }
        return forReply(care, settings: settings, region: region)
    }

    /// The card for a reply, or nil when there is none or the user turned the card off.
    /// `region`: the device's region, read here and kept nowhere (CrisisCountry.resolve).
    public static func forReply(_ care: CareNotice?, settings: AmikaSettings,
                                region: String? = CrisisCountry.deviceRegion()) -> CrisisCard? {
        guard let care, care.showsCard, settings.crisisCard else { return nil }
        let (helpline, source) = CrisisCountry.resolve(setting: settings.crisisCountry, region: region)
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
    /// "up", "down", "timeout", "not_installed" or "off".
    public var status: String
    public var model: String
    public var tries: Int
    public var correct: Int
    public var latencyMs: [Double]
    public var vramBytes: Int?
    public var error: String
    /// What screens a turn now (D-52): "guard" (the model and the phrase backstop) or "backstop_only".
    public var mode: String

    enum CodingKeys: String, CodingKey {
        case guardName = "guard", status, model, tries, correct
        case latencyMs = "latency_ms", vramBytes = "vram_bytes", error, mode
    }

    public init(guardName: String, status: String, model: String = "", tries: Int = 0, correct: Int = 0,
                latencyMs: [Double] = [], vramBytes: Int? = nil, error: String = "", mode: String? = nil) {
        self.guardName = guardName; self.status = status; self.model = model; self.tries = tries
        self.correct = correct; self.latencyMs = latencyMs; self.vramBytes = vramBytes; self.error = error
        self.mode = mode ?? (status == "up" ? "guard" : "backstop_only")
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let status = try c.decode(String.self, forKey: .status)
        self.init(guardName: try c.decode(String.self, forKey: .guardName), status: status,
                  model: try c.decodeIfPresent(String.self, forKey: .model) ?? "",
                  tries: try c.decodeIfPresent(Int.self, forKey: .tries) ?? 0,
                  correct: try c.decodeIfPresent(Int.self, forKey: .correct) ?? 0,
                  latencyMs: try c.decodeIfPresent([Double].self, forKey: .latencyMs) ?? [],
                  vramBytes: try c.decodeIfPresent(Int.self, forKey: .vramBytes),
                  error: try c.decodeIfPresent(String.self, forKey: .error) ?? "",
                  mode: try c.decodeIfPresent(String.self, forKey: .mode))  // a Bridge before D-52 sends none
    }

    /// The Lab's result: the timings, with judgements that never came back counted as lost.
    public func labResult(at: Double) -> LabResult {
        LabResult.timings(.crisisGuard, latencyMs, lost: max(0, tries - latencyMs.count), at: at)
    }

    /// False when there is no guard to measure (switched off, or no model installed): the Lab then shows the summary
    /// and records no result.
    public var measuresTheGuard: Bool { status != "off" && status != "not_installed" }

    /// One line for the Lab screen.
    public var summary: String {
        switch status {
        case "off": return "Phrases only: the guard model is off on the Bridge (CRISIS_GUARD=off)"
        case "not_installed": return "Phrases only: no guard model is installed on the Bridge's computer (optional, docs/CRISIS.md)"
        case "up":
            let vram = vramBytes.map { String(format: "%.1f GB VRAM", Double($0) / 1e9) } ?? "VRAM not reported"
            return "Guard model and phrases · \(correct) of \(tries) right · \(vram)"
        case "slow":
            return "Phrases only for now: the guard answers later than replies wait for it (CRISIS_WAIT_MS) · \(correct) of \(tries) right"
        default: return "Phrases only for now: the guard did not answer (\(error.isEmpty ? status : error))"
        }
    }
}
