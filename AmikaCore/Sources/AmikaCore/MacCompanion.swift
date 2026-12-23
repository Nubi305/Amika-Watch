import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Amika on the Mac (docs/briefs/mac-app.md, decision D-52): the rules of the macOS app, kept here so they are tested
// on Linux. The AmikaMac target only draws windows and calls the system (AppKit, AVFoundation, Carbon hotkeys).

// MARK: Where she sits on the desk

/// A rectangle in AppKit screen points (origin bottom-left, y grows upward).
public struct DeskRect: Codable, Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    var maxX: Double { x + width }
    var maxY: Double { y + height }

    func overlap(_ other: DeskRect) -> Double {
        let w = min(maxX, other.maxX) - max(x, other.x)
        let h = min(maxY, other.maxY) - max(y, other.y)
        return w <= 0 || h <= 0 ? 0 : w * h
    }
}

public enum DeskCorner: String, Codable, Sendable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
}

/// The "on the desk" window: starts in the bottom-right corner of the main screen's visible area (above the Dock),
/// remembers where the user dragged it and how big they made it, and comes back on screen when a display is unplugged.
public enum DeskLayout {
    public static let defaultSize = (width: 240.0, height: 300.0)
    public static let minSide = 140.0
    public static let maxSide = 900.0
    public static let margin = 24.0

    public static func clampSize(width: Double, height: Double, in area: DeskRect) -> (width: Double, height: Double) {
        (min(min(max(width, minSide), maxSide), max(area.width, 1)), min(min(max(height, minSide), maxSide), max(area.height, 1)))
    }

    public static func inCorner(_ corner: DeskCorner, width: Double, height: Double, of area: DeskRect) -> DeskRect {
        let size = clampSize(width: width, height: height, in: area)
        let left = area.x + min(margin, max(area.width - size.width, 0))
        let right = max(area.maxX - size.width - margin, area.x)
        let bottom = area.y + min(margin, max(area.height - size.height, 0))
        let top = max(area.maxY - size.height - margin, area.y)
        let origin: (Double, Double) = switch corner {
        case .topLeft: (left, top)
        case .topRight: (right, top)
        case .bottomLeft: (left, bottom)
        case .bottomRight: (right, bottom)
        }
        return DeskRect(x: origin.0, y: origin.1, width: size.width, height: size.height)
    }

    /// The corner of `area` the window's centre is nearest to (the menu shows it; "remembers the corner").
    public static func nearestCorner(of frame: DeskRect, in area: DeskRect) -> DeskCorner {
        let left = frame.x + frame.width / 2 < area.x + area.width / 2
        let top = frame.y + frame.height / 2 >= area.y + area.height / 2
        switch (left, top) {
        case (true, true): return .topLeft
        case (false, true): return .topRight
        case (true, false): return .bottomLeft
        case (false, false): return .bottomRight
        }
    }

    /// Where to put the desk window now. `areas[0]` is the main screen's visible area. A remembered frame is kept
    /// when it is still on a screen (moved fully inside it); when its screen is gone she goes back to the bottom-right
    /// corner of the main one, at the size the user chose.
    public static func restore(saved: DeskRect?, areas: [DeskRect]) -> DeskRect {
        guard let main = areas.first else {
            return saved ?? DeskRect(x: 0, y: 0, width: defaultSize.width, height: defaultSize.height)
        }
        guard let saved, saved.width.isFinite, saved.height.isFinite, saved.x.isFinite, saved.y.isFinite else {
            return inCorner(.bottomRight, width: defaultSize.width, height: defaultSize.height, of: main)
        }
        guard let area = areas.max(by: { $0.overlap(saved) < $1.overlap(saved) }), area.overlap(saved) > 0 else {
            return inCorner(.bottomRight, width: saved.width, height: saved.height, of: main)
        }
        let size = clampSize(width: saved.width, height: saved.height, in: area)
        let x = min(max(saved.x, area.x), max(area.maxX - size.width, area.x))
        let y = min(max(saved.y, area.y), max(area.maxY - size.height, area.y))
        return DeskRect(x: x, y: y, width: size.width, height: size.height)
    }
}

// MARK: Push-to-talk hotkey

/// The global push-to-talk hotkey: what the user may choose, the numbers macOS wants for it (Carbon
/// RegisterEventHotKey), and what happens when another app already holds it.
public struct MacHotkey: Sendable, Equatable {
    public static let defaultName = "Control+Space"
    public static let fallbacks = ["Control+Space", "Control+Option+Space", "Control+Shift+Space", "F9"]
    static let modifierOrder = ["Control", "Option", "Shift", "Command"]

    /// "Control+Space": modifiers in a fixed order, then the key.
    public let name: String
    /// The Carbon virtual key code (kVK_Space = 49).
    public let keyCode: UInt32
    /// The Carbon modifier mask (cmdKey 256, shiftKey 512, optionKey 2048, controlKey 4096).
    public let carbonModifiers: UInt32

    public struct Invalid: Error, Equatable, Sendable {
        public let userMessage: String
    }

    /// "ctrl + space" -> Control+Space. One key besides the modifiers; a letter, digit or Space needs Control, Option
    /// or Command (a bare letter as a global hotkey would swallow typing everywhere); F1 to F20 may stand alone.
    public static func parse(_ input: String) throws(Invalid) -> MacHotkey {
        var modifiers: [String] = []
        var key: String?
        for raw in input.split(separator: "+", omittingEmptySubsequences: false) {
            let part = raw.trimmingCharacters(in: .whitespaces)
            guard !part.isEmpty else { throw Invalid(userMessage: "The hotkey has an empty part. Write it like Control+Space.") }
            let lower = part.lowercased()
            let modifier: String? = switch lower {
            case "ctrl", "control", "⌃": "Control"
            case "alt", "option", "opt", "⌥": "Option"
            case "shift", "⇧": "Shift"
            case "cmd", "command", "⌘": "Command"
            default: nil
            }
            if let modifier {
                if !modifiers.contains(modifier) { modifiers.append(modifier) }
                continue
            }
            guard key == nil else {
                throw Invalid(userMessage: "The hotkey can have only one key besides Control, Option, Shift and Command.")
            }
            guard let name = keyName(lower) else {
                throw Invalid(userMessage: "\"\(part)\" is not a key the hotkey can use. Use a letter, a digit, Space or F1 to F20.")
            }
            key = name
        }
        guard let key, let code = keyCodes[key] else {
            throw Invalid(userMessage: "The hotkey needs a key besides Control, Option, Shift and Command.")
        }
        let isFunction = key.count > 1 && key.hasPrefix("F")
        if !isFunction {
            if modifiers.isEmpty {
                throw Invalid(userMessage: "Add Control, Option or Command to the hotkey: a single key would stop you typing it anywhere.")
            }
            if modifiers == ["Shift"] { throw Invalid(userMessage: "Shift alone is not enough: add Control, Option or Command.") }
        }
        modifiers.sort { (modifierOrder.firstIndex(of: $0) ?? 0) < (modifierOrder.firstIndex(of: $1) ?? 0) }
        var mask: UInt32 = 0
        for modifier in modifiers {
            switch modifier {
            case "Control": mask |= 4096
            case "Option": mask |= 2048
            case "Shift": mask |= 512
            default: mask |= 256
            }
        }
        return MacHotkey(name: (modifiers + [key]).joined(separator: "+"), keyCode: code, carbonModifiers: mask)
    }

    static func keyName(_ lower: String) -> String? {
        if lower == "space" || lower == "spacebar" { return "Space" }
        if lower.count == 1, let c = lower.unicodeScalars.first, c.isASCII,
           ("a"..."z").contains(Character(c)) || ("0"..."9").contains(Character(c)) {
            return lower.uppercased()
        }
        if lower.hasPrefix("f"), let n = Int(lower.dropFirst()), (1...20).contains(n) { return "F\(n)" }
        return nil
    }

    /// Carbon's virtual key codes (HIToolbox Events.h: kVK_ANSI_A = 0x00 ... kVK_F20 = 0x5A). They name a position on
    /// the ANSI layout, as RegisterEventHotKey expects.
    static let keyCodes: [String: UInt32] = [
        "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7, "C": 8, "V": 9, "B": 11, "Q": 12, "W": 13,
        "E": 14, "R": 15, "Y": 16, "T": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26,
        "8": 28, "0": 29, "O": 31, "U": 32, "I": 34, "P": 35, "L": 37, "J": 38, "K": 40, "N": 45, "M": 46, "Space": 49,
        "F1": 122, "F2": 120, "F3": 99, "F4": 118, "F5": 96, "F6": 97, "F7": 98, "F8": 100, "F9": 101, "F10": 109,
        "F11": 103, "F12": 111, "F13": 105, "F14": 107, "F15": 113, "F16": 106, "F17": 64, "F18": 79, "F19": 80,
        "F20": 90,
    ]

    public struct Chosen: Sendable, Equatable {
        /// The hotkey that was registered, or nil when every candidate was taken.
        public var active: MacHotkey?
        /// What the user asked for, when it was taken or not valid and another one was used instead.
        public var wantedButUnavailable: String?

        public init(active: MacHotkey?, wantedButUnavailable: String?) {
            self.active = active
            self.wantedButUnavailable = wantedButUnavailable
        }

        /// One plain line for Settings and the menu.
        public var message: String {
            switch (active, wantedButUnavailable) {
            case (let active?, nil): "Hold \(active.name) to talk to Amika."
            case (let active?, let wanted?):
                "\(wanted) could not be used, so hold \(active.name) to talk to Amika. You can change it in Settings."
            case (nil, let wanted?):
                "\(wanted) and the other choices are taken by other apps. Pick a different hotkey in Settings; the Talk button still works."
            case (nil, nil): "No hotkey is set. The Talk button still works."
            }
        }
    }

    /// Tries the wanted hotkey, then the fallbacks, with `register` (false when macOS refuses, e.g. another app has it).
    public static func choose(wanted: String, register: (MacHotkey) -> Bool) -> Chosen {
        let wantedKey = try? parse(wanted)
        var candidates: [MacHotkey] = wantedKey.map { [$0] } ?? []
        for name in fallbacks {
            if let key = try? parse(name), !candidates.contains(key) { candidates.append(key) }
        }
        let active = candidates.first(where: register)
        let gotWanted = active != nil && active == wantedKey
        let label = wantedKey?.name ?? wanted.trimmingCharacters(in: .whitespaces)
        return Chosen(active: active, wantedButUnavailable: gotWanted || label.isEmpty ? nil : label)
    }
}

// MARK: The hour on the Mac

/// What the Mac does at the top of the hour. The rule (docs/MAC_APP.md, "The hour"): the Watch stays the device that
/// speaks the hour. The Mac always may *show* her line; it *says* it aloud only when the shared settings say the
/// Watch will not speak (Voice off, or Haptics only) and this Mac's own "Say the hour aloud on this Mac" is on.
/// The shared settings have one owner, the iPhone (spec 16.8): it sends every change to the Watch and to the Bridge,
/// and the Mac only reads the Bridge's copy and never edits it. So the Watch and the Mac decide from the same
/// values, and the two can never both speak the same hour.
public struct MacHourlyAction: Sendable, Equatable {
    /// Show her line (on the desk window, or as a notification when no Amika window is visible).
    public var show: Bool
    /// Say it aloud on the Mac's speakers.
    public var speak: Bool
    /// Why not, for the status line and the log ("" when she speaks).
    public var reason: String

    public init(show: Bool, speak: Bool, reason: String) {
        self.show = show
        self.speak = speak
        self.reason = reason
    }
}

public enum MacHourly {
    /// The hourly line is shown when a check lands in the first minutes of the hour (a Mac that wakes at :20 does not
    /// announce an hour that is long past).
    public static let windowMinutes = 5

    public static func decide(at date: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                              quietUntil: Date?, speakOnThisMac: Bool) -> MacHourlyAction {
        func silent(_ reason: String) -> MacHourlyAction { MacHourlyAction(show: false, speak: false, reason: reason) }
        if !settings.hourlyTimeVoice && !settings.hourlyDigest { return silent("hourly off") }
        if let quietUntil, date < quietUntil { return silent("quiet until tomorrow") }
        if let mute, mute.isSilenced(at: date, calendar: calendar) { return silent("snoozed or muted today") }
        if settings.quietHours.contains(date, calendar: calendar) { return silent("quiet hours") }
        if watchMaySpeak(settings) { return MacHourlyAction(show: true, speak: false, reason: "the Watch speaks the hour") }
        if !speakOnThisMac { return MacHourlyAction(show: true, speak: false, reason: "voice off on this Mac") }
        return MacHourlyAction(show: true, speak: true, reason: "")
    }

    /// Her hourly clip is played when it has a voice in it: hers, or the stock one (labelled so: HourlyVoiceLabel).
    /// The Bridge's chime (voice "tone") is not her line: the Mac then only shows the words, as the Watch and iPhone
    /// never play the chime for it.
    public static func playsClip(voice: String) -> Bool { HourlyRuntime.isSpoken(voice: voice) }

    /// True when, by the shared settings alone, the Watch (or the iPhone standing in for it) may speak the hour.
    /// HourlyPolicy can still silence the Watch for its own reasons (Focus, Theater Mode, a workout): then nobody
    /// speaks, which is the safe side of "never both".
    public static func watchMaySpeak(_ settings: AmikaSettings) -> Bool {
        settings.voice && !settings.hapticsOnly
    }

    /// The key of the hour `date` is in when it is inside the announcing window, e.g. "2026-12-02T15"; nil otherwise.
    public static func hourKey(at date: Date, calendar: Calendar) -> String? {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard let y = c.year, let m = c.month, let d = c.day, let h = c.hour, let min = c.minute, min < windowMinutes else {
            return nil
        }
        return String(format: "%04d-%02d-%02dT%02d", y, m, d, h)
    }

    /// Her line for this hour, the same words the Watch says.
    public static func line(at date: Date, calendar: Calendar, clock: HourClock, settings: AmikaSettings,
                            digestSummary: String?) -> String {
        TimeText.hourlyAnnouncement(at: date, calendar: calendar, clock: clock, includeTime: settings.hourlyTimeVoice,
                                    digestSummary: settings.hourlyDigest ? digestSummary : nil)
    }
}

/// "Quiet until tomorrow" in the menu bar: nothing from the Mac until the end of quiet hours (07:00 unless set
/// otherwise) on the next morning. Chosen after midnight but before 04:00, "tomorrow" is the morning about to come.
public enum MacQuiet {
    public static func untilTomorrow(from now: Date, calendar: Calendar, quietHours: QuietHours) -> Date {
        let hour = calendar.component(.hour, from: now)
        let today = calendar.startOfDay(for: now)
        let day = hour < 4 ? today : (calendar.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86_400))
        var target = calendar.date(bySettingHour: quietHours.end.hour, minute: quietHours.end.minute, second: 0, of: day)
            ?? now.addingTimeInterval(12 * 3600)
        if target <= now { target = calendar.date(byAdding: .day, value: 1, to: target) ?? target.addingTimeInterval(86_400) }
        return target
    }

    public static func isActive(until: Date?, now: Date) -> Bool {
        if let until { return now < until }
        return false
    }
}

// MARK: Notifications

/// One macOS notification. Short and plain: an approval's title, a count of messages, her hourly line. Mail subjects
/// and bodies are never put in notifications (they show on the lock screen).
public struct MacNotice: Sendable, Equatable {
    public enum Kind: String, Sendable { case approval, needsReply, hourly }
    /// Where a click on the notification takes the user in the full window.
    public enum Route: String, Sendable { case approvals, digest, home }

    public var kind: Kind
    public var title: String
    public var body: String
    public var route: Route
    /// Stable per thing, so the system replaces a notification instead of stacking copies.
    public var id: String

    public init(kind: Kind, title: String, body: String, route: Route, id: String) {
        self.kind = kind
        self.title = title
        self.body = body
        self.route = route
        self.id = id
    }
}

/// Decides when the Mac speaks up with a notification: only while no Amika window is visible (when one is, the
/// window shows these things itself), and once per thing. Call `plan` at every check, also while a window is
/// visible, so what the user already saw is not announced again once the window is hidden.
public struct MacNoticePlanner: Sendable, Equatable {
    public static let titleMax = 60
    public static let bodyMax = 180

    private var seenApprovals: Set<String> = []
    private var seenNeedsReply: Set<String> = []
    private var lastHourKey: String?

    public init() {}

    public struct Snapshot: Sendable {
        public var now: Date
        public var calendar: Calendar
        /// A window that shows her line can be seen (the desk window or the full window).
        public var windowVisible: Bool
        /// The full window can be seen: only it lists approvals and messages, so only it marks them as seen. The desk
        /// window shows her face and her line, nothing of what waits (review B4).
        public var fullWindowVisible: Bool
        public var quietUntil: Date?
        public var settings: AmikaSettings
        public var approvals: [Approval]
        public var digest: DigestResponse?
        /// Her line for this hour (MacHourly.line) when MacHourly.decide says to show it; nil otherwise.
        public var hourlyLine: String?

        public init(now: Date, calendar: Calendar, windowVisible: Bool, fullWindowVisible: Bool, quietUntil: Date? = nil,
                    settings: AmikaSettings, approvals: [Approval] = [], digest: DigestResponse? = nil,
                    hourlyLine: String? = nil) {
            self.now = now
            self.calendar = calendar
            self.windowVisible = windowVisible || fullWindowVisible
            self.fullWindowVisible = fullWindowVisible
            self.quietUntil = quietUntil
            self.settings = settings
            self.approvals = approvals
            self.digest = digest
            self.hourlyLine = hourlyLine
        }
    }

    public mutating func plan(_ snap: Snapshot) -> [MacNotice] {
        let hushed = MacQuiet.isActive(until: snap.quietUntil, now: snap.now)
        let quietHours = snap.settings.quietHours.contains(snap.now, calendar: snap.calendar)
        var out: [MacNotice] = []

        // Approvals: she is waiting for a Yes. Quiet hours do not hide them (nothing happens without the user, and
        // they may be why the user is up); "Quiet until tomorrow" does, and they are announced when it ends.
        let pending = Set(snap.approvals.map(\.id))
        seenApprovals.formIntersection(pending)
        if snap.fullWindowVisible {
            seenApprovals.formUnion(pending)
        } else if !hushed {
            for approval in snap.approvals where seenApprovals.insert(approval.id).inserted {
                let title = Self.clean(approval.title, max: Self.bodyMax)
                out.append(MacNotice(kind: .approval, title: "Amika needs your Yes",
                                     body: title.isEmpty ? "She is waiting for you to approve or deny something." : title,
                                     route: .approvals, id: "approval-\(Self.clean(approval.id, max: 64))"))
            }
        }

        // Messages that need a reply: one notification with the count, never who wrote or what.
        if let digest = snap.digest {
            let needing = Set(digest.items.filter { $0.urgency == .needsReply }.map(\.id))
            let fresh = needing.subtracting(seenNeedsReply)
            let silenced = hushed || quietHours
            if snap.fullWindowVisible || !silenced {
                // During quiet hours nothing is marked seen, so the morning's first check announces the night's mail.
                seenNeedsReply = needing
            }
            if !snap.fullWindowVisible, !silenced, !fresh.isEmpty {
                let count = needing.count
                out.append(MacNotice(kind: .needsReply,
                                     title: count == 1 ? "1 message needs your reply" : "\(count) messages need your reply",
                                     body: "Open Amika to read and answer. Nothing is sent without your Yes.",
                                     route: .digest, id: "needs-reply"))
            }
        }

        // Her hourly line, once per hour, when no window (desk or full) is there to show it.
        if let key = MacHourly.hourKey(at: snap.now, calendar: snap.calendar), key != lastHourKey {
            lastHourKey = key
            if let line = snap.hourlyLine.map({ Self.clean($0, max: Self.bodyMax) }), !line.isEmpty, !snap.windowVisible, !hushed {
                out.append(MacNotice(kind: .hourly, title: "Amika", body: line, route: .home, id: "hourly"))
            }
        }
        return out
    }

    /// Delete All: forget what was announced, so nothing of the old data is kept even as an id.
    public mutating func forget() { self = MacNoticePlanner() }

    /// One line of plain text: control characters, bidi controls and line breaks go, runs of spaces collapse, and a
    /// long text is cut at `max` characters with an ellipsis. Titles come from OpenAmika's tools.
    public static func clean(_ text: String, max: Int) -> String {
        let plain = DisplayText.withoutBidiControls(text)
        let flat = String(plain.unicodeScalars.map { scalar -> Character in
            scalar.properties.generalCategory == .control || scalar.properties.isWhitespace ? " " : Character(scalar)
        })
        let words = flat.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        guard words.count > max else { return words }
        let cut = String(words.prefix(Swift.max(max - 1, 0))).trimmingCharacters(in: .whitespaces)
        return cut + "…"
    }
}

// MARK: Crisis care on the Mac (D-31, D-68)

/// The Bridge's verdict is the reply's `care`, and it goes on her chat line, where the window shows
/// `CrisisCard.forReply` and the medical note. The card never waits for that line (care-after M5, TurnCards): the phrase
/// backstop reads what they typed at Send and what they said as soon as it is heard (never when the card is switched
/// off), and the stream's `care` event brings the Bridge's flag while she is still answering. So a turn that fails
/// before the Bridge answers has its card too.
public enum MacCare {
    /// What her chat line carries for a reply the Bridge made.
    public static func forReply(_ reply: TalkResponse) -> CareNotice? { reply.care }

    /// The backstop's verdict on their words, typed or heard: the card is up at once, and stays when the turn fails.
    public static func atOnce(_ words: String?, settings: AmikaSettings) -> CareNotice? {
        CrisisBackstop.care(forUserText: words, bridge: nil, cardEnabled: settings.crisisCard)
    }

    /// The fixed line a card lands beside when her turn ended without a line of hers (stopped, talked over, cut).
    public static func cutLine(anyWords: Bool) -> String { anyWords ? LateFlag.lineNothingUndone : StreamRelay.stoppedLine }

    /// The card is never left behind a click: a turn that carries one opens the full window (the desk window shows
    /// only her face and her line). The medical note alone does not.
    public static func opensFullWindow(care: CareNotice?, settings: AmikaSettings) -> Bool {
        CrisisCard.forReply(care, settings: settings) != nil
    }

    /// A reply with no words still gets a chat line when there is a card or a note to show beside it.
    public static func needsLine(text: String, care: CareNotice?, settings: AmikaSettings) -> Bool {
        !text.isEmpty || CrisisCard.forReply(care, settings: settings) != nil || care?.showsMedicalNote == true
    }
}

// MARK: Her art on the Mac

/// The Mac fetches her art pack from the Bridge itself (`GET /art/manifest`, `/art/file/...`), like the iPhone's
/// ArtPackSync but with no Watch to serve: it keeps the phone target (the largest), only downloads files whose hash
/// changed, checks each SHA-256 and switches to a pack only when it is whole (ArtPackStore). A failed download keeps
/// the art she had. One "no pack" answer keeps it too; two in a row remove it (ArtPackAbsence).
/// How the Mac's windows frame her face. Her alive picture moves inside its box: breath scales her about the pivot
/// near her chin (AliveDirector.breathAmplitude), a happy or waiting bounce lifts her (AliveFrame.bobY, in percent of
/// her size) and sway turns her by up to AliveDirector.swayAmplitude degrees. Drawn at the full box, the top of her
/// head left the desk window (the person's Mac, 2026-12-16). She is drawn at `faceFill` of the box, at its bottom,
/// so the room above her covers the most those moves lift her (tested in MacCompanionTests by sampling the director).
public enum MacCompanionLayout {
    /// The share of the face box her picture fills; the rest is room above her head.
    public static let faceFill = 0.9
    /// The smallest face the desk window shows, points.
    public static let deskFaceMinimum = 80.0

    /// Her face's box in the desk window: the room left after her words and the buttons, square, never under the
    /// minimum.
    public static func deskFaceSize(width: Double, height: Double) -> Double {
        max(deskFaceMinimum, min(width, height))
    }

    /// The most the top of her picture rises above its rest, as a share of her size: breath about a pivot at
    /// `pivotY` (0 top, 1 bottom) plus the bounce, from a director's frames.
    public static func topLift(scale: Double, bobY: Double, pivotY: Double) -> Double {
        pivotY * (scale - 1) - bobY / 100
    }
}

public enum MacArtPack {
    public enum Outcome: Sendable, Equatable {
        /// The kept pack is the Bridge's (or the Bridge's pack has no target the Mac can draw).
        case upToDate
        /// A new pack was committed: reload the players.
        case updated
        /// The Bridge has no pack; what is kept stays for now.
        case noPackKept
        /// The Bridge has had no pack twice in a row: the kept art was removed. Reload the players.
        case removed
        /// Nothing changed; the line is for Settings.
        case failed(String)
    }

    public static let target = AliveManifest.phoneTarget
    public static let hashProblem = "A file from the Bridge didn't match its checksum. Amika keeps the art she had."
    public static let downloadProblem = "Couldn't download Amika's art. She keeps the art she had."
    /// Seconds between checks while connected (the first one right after connecting).
    public static let checkInterval: TimeInterval = 300

    public static func shouldCheck(last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= checkInterval || now < last
    }

    public static func sync(client: BridgeClient, store: ArtPackStore,
                            absence: ArtPackAbsence) async -> (outcome: Outcome, absence: ArtPackAbsence) {
        var absence = absence
        do {
            guard let index = try await client.artIndex() else {
                store.discardStaging()
                if absence.answered(hasPack: false) == .remove {
                    let had = store.hasFiles
                    store.deleteAll()
                    return (had ? .removed : .noPackKept, absence)
                }
                return (.noPackKept, absence)
            }
            _ = absence.answered(hasPack: true)
            let wanted = [ArtPackPlan.targets(in: index, watchTargets: []).phone].compactMap { $0 }
            let installed = store.installed()
            guard !wanted.isEmpty, ArtPackPlan.needsUpdate(index, wanted: wanted, installed: installed) else {
                return (.upToDate, absence)
            }
            for item in ArtPackPlan.downloads(index, wanted: wanted, installed: installed) {
                let data = try await client.artFile(target: item.target, name: item.file.name)
                try store.stage(version: index.version, target: item.target, file: item.file, data: data)
            }
            try store.commit(version: index.version, targets: index.targets.filter { wanted.contains($0.key) })
            return (.updated, absence)
        } catch ArtPackStore.Problem.hashMismatch {
            store.discardStaging()
            return (.failed(hashProblem), absence)
        } catch {
            store.discardStaging()
            return (.failed(downloadProblem), absence)
        }
    }

    /// Settings: where her art comes from. `drawn`: the players can draw the kept pack on this Mac.
    public static func statusLine(drawn: Bool, syncing: Bool, onDisk: Bool) -> String {
        if drawn { return "From the Bridge on this Mac" }
        if syncing { return "Downloading…" }
        return onDisk ? "Not shown (the downloaded art could not be read)" : "Not imported"
    }
}

// MARK: Connecting to the Bridge on this Mac

/// Pairing on the same computer: the app asks the Bridge at 127.0.0.1 for a one-time pairing link (`GET /pair/local`,
/// answered only on this Mac and never to a browser), then trades it for the key like the iPhone does after scanning
/// the QR code. Nobody types the key; it goes straight into the Keychain.
public enum MacPairing {
    public static let defaultBridge = "http://127.0.0.1:8000"
    public static let keychainService = "com.amika.mac.bridge"
    public static let keychainAccount = "api-key"

    struct LocalLink: Decodable { var link: String }

    public enum Failure: Error, Equatable, Sendable {
        /// Nothing answers at the address: the Bridge is not running.
        case bridgeNotRunning
        /// Something answers, but it is not a Bridge that can pair this way (an older Bridge, another program).
        case notABridge
        case pairing(PairingError)
        case link(PairingLink.ParseError)

        public var userMessage: String {
            switch self {
            case .bridgeNotRunning: MacConnect.notRunning
            case .notABridge: "The program at that address is not an Amika Bridge that can pair with this Mac. Update the Bridge (git pull, then ./install.sh)."
            case .pairing(.codeExpired): "The pairing code ran out before it was used. Try again."
            case .pairing(.rateLimited): "The Bridge is taking a break after too many tries. Wait 10 minutes, then try again."
            case .pairing: MacConnect.notRunning
            case .link(.tooNew): "This Bridge is newer than the app. Update Amika on this Mac."
            case .link: "The Bridge sent a pairing code this app cannot read. Update Amika and the Bridge to the same version."
            }
        }
    }

    /// The Bridge's address the user typed (or the default): http only to this Mac itself, anything else by the
    /// same policy as the iPhone (BridgeURLPolicy).
    public static func bridgeURL(_ text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed.isEmpty ? defaultBridge : trimmed), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", url.host?.isEmpty == false, url.user == nil, url.query == nil else {
            return nil
        }
        if case .rejected = BridgeURLPolicy.check(url) { return nil }
        return url
    }

    public static func isThisMac(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return host == "127.0.0.1" || host == "localhost" || host == "::1" || host == "[::1]"
    }

    public static func pair(bridge: URL, deviceName: String, transport: HTTPTransport,
                            timeout: TimeInterval = 5) async throws(Failure) -> PairingResult {
        let base = bridge.absoluteString.hasSuffix("/") ? String(bridge.absoluteString.dropLast()) : bridge.absoluteString
        guard let url = URL(string: base + "/pair/local") else { throw .notABridge }
        let response: HTTPResponse
        do {
            response = try await transport.send(HTTPRequest(method: "GET", url: url, headers: ["Accept": "application/json"],
                                                            body: nil, timeout: timeout))
        } catch {
            throw .bridgeNotRunning
        }
        guard response.status == 200, let local = try? JSONDecoder().decode(LocalLink.self, from: response.body) else {
            throw .notABridge
        }
        let scanned: PairingLink
        do {
            scanned = try PairingLink.parse(local.link)
        } catch {
            throw .link(error)
        }
        // The link lists the addresses the iPhone would use (LAN, Tailscale). This app is on the Bridge's own
        // computer, so it keeps talking to the address that just answered.
        let here = PairingLink(version: scanned.version, bridgeName: scanned.bridgeName, urls: [bridge], token: scanned.token,
                               skipped: [])
        do {
            return try await Pairer(transport: transport, timeout: timeout).pair(here, deviceName: deviceName)
        } catch {
            throw .pairing(error)
        }
    }
}

/// What the Mac app says about the connection, in one line each, with the way out.
public enum MacConnect {
    /// docs/INSTALL.md: the installer starts the Bridge at login; this starts it by hand.
    public static let startCommand = ".venv/bin/python main.py"
    public static let notRunning = "The Bridge is not running on this Mac. In Terminal, go to the amika-watch-bridge folder and run: \(startCommand)"
    public static let notPaired = "This Mac is not paired with the Bridge yet."
    public static let pairButton = "Pair with the Bridge on this Mac"
    public static let paired = "Paired. The key is in this Mac's Keychain."
    public static let wrongKey = "The Bridge does not accept this Mac's key any more. Pair again."
    public static let openAmikaDown = "The Bridge is running, but OpenAmika is not answering. Start OpenAmika; until then Amika gives short stand-in answers."
    public static let micDenied = "Amika cannot use the microphone. Allow it in System Settings > Privacy & Security > Microphone, or type instead."
    public static let micWhy = "Amika listens only while you hold the hotkey or the Talk button, and sends what you said to the Bridge on this Mac."

    public enum State: Sendable, Equatable {
        case notPaired, connecting, connected(openAmika: String), bridgeDown, wrongKey, blocked, problem(String)
    }

    public struct Status: Sendable, Equatable {
        public var line: String
        /// What to do about it, or nil when all is well.
        public var fix: String?
        public var tone: BannerTone
    }

    public static func status(_ state: State) -> Status {
        switch state {
        case .notPaired: Status(line: notPaired, fix: "Press \"\(pairButton)\".", tone: .info)
        case .connecting: Status(line: "Connecting to the Bridge…", fix: nil, tone: .info)
        case .connected(let openAmika):
            switch openAmika {
            case "up", "live": Status(line: "Connected. OpenAmika is up.", fix: nil, tone: .success)
            case "mock": Status(line: "Connected. The Bridge is in mock mode: Amika gives canned answers.",
                                fix: "Set OPENAMIKA_MODE=live in the Bridge's .env when OpenAmika runs.", tone: .info)
            default: Status(line: ErrorMatrix.row(.openAmikaDown).phoneText ?? "OpenAmika down", fix: openAmikaDown, tone: .warning)
            }
        case .bridgeDown: Status(line: "Bridge offline", fix: notRunning, tone: .error)
        case .wrongKey: Status(line: ErrorMatrix.row(.bridgeAuthFailed).phoneText ?? "Bridge auth failed", fix: wrongKey, tone: .error)
        case .blocked: Status(line: "The Bridge blocked this Mac for 10 minutes after too many wrong keys.",
                              fix: "Wait 10 minutes, then pair again.", tone: .error)
        case .problem(let text): Status(line: text, fix: nil, tone: .warning)
        }
    }

    public static func state(for error: BridgeError) -> State {
        switch error {
        case .unauthorized: .wrongKey
        case .rateLimited: .blocked
        case .unreachable: .bridgeDown
        case .badStatus(503): .connected(openAmika: "down")
        default: .problem(error.userMessage)
        }
    }

    /// After the Mac wakes or the Bridge was away: seconds to wait before each quiet try. Only when all have failed
    /// does the app say the Bridge is offline; after that it keeps checking every 30 s.
    public static let wakeRetryDelays: [TimeInterval] = [0, 2, 5, 10, 20]
    public static let steadyInterval: TimeInterval = 30

    /// In the steady 30 s checks one missed answer stays unsaid; the second in a row says "offline" (about a minute).
    public static let steadyQuietFailures = 2

    /// True while a failure should stay unsaid: after a wake the Bridge may need a moment (every quick try);
    /// otherwise only one missed steady check.
    public static func staysQuiet(failedTries: Int, waking: Bool) -> Bool {
        failedTries < (waking ? wakeRetryDelays.count : steadyQuietFailures)
    }
}

// MARK: Talking

/// The Mac's talk turn, as the desk window and the full window show it.
public enum MacTalkPhase: Sendable, Equatable {
    case idle, listening, thinking, talking

    public var pet: PetState {
        switch self {
        case .idle: .idle
        case .listening: .listening
        case .thinking: .thinking
        case .talking: .talking
        }
    }

    public var caption: String {
        switch self {
        case .idle: ""
        case .listening: "Listening…"
        case .thinking: "Thinking…"
        case .talking: ""
        }
    }
}

public enum MacTalk {
    /// Shorter than this is a slip of the finger, not a sentence: nothing is sent.
    public static let minimumSeconds = 0.3
    /// A held key is cut here (the Bridge's own limit for one turn is longer).
    public static let maximumSeconds = 60.0
    public static let tooShort = "Hold the key while you speak, then let go."
    public static let heardNothing = "I didn't hear anything. Try again, or type."

    /// What pressing the hotkey or the Talk button does now. He can cut her off at any moment (barge-in): while she
    /// speaks, and while she is still thinking (8-13 s on an Intel Mac), a press ends her turn and starts listening.
    public enum Press: Sendable, Equatable { case startListening, stopHerThenListen, ignore }

    public static func onPress(_ phase: MacTalkPhase) -> Press {
        switch phase {
        case .idle: .startListening
        case .talking, .thinking: .stopHerThenListen
        case .listening: .ignore
        }
    }

    /// Whether the Stop button shows: whenever there is a turn of hers to end.
    public static func canStop(_ phase: MacTalkPhase) -> Bool { phase == .talking || phase == .thinking }

    /// Whether a recording is worth sending: long enough, and not silence.
    public static func worthSending(seconds: Double, peak: Double) -> Bool {
        seconds >= minimumSeconds && peak >= 0.01
    }

    /// 32-bit float samples (-1...1) to 16-bit little-endian PCM, the Bridge's `pcm16_24k_mono`.
    public static func pcm16(_ samples: [Float]) -> Data {
        var data = Data(capacity: samples.count * 2)
        for sample in samples {
            let clipped = sample.isNaN ? 0 : max(-1, min(1, sample))
            let value = Int16((clipped * 32767).rounded())
            data.append(UInt8(truncatingIfNeeded: value))
            data.append(UInt8(truncatingIfNeeded: value >> 8))
        }
        return data
    }

    /// The microphone's samples (usually 44.1 or 48 kHz) at the Bridge's rate. Going down, each output sample is the
    /// average of the input it covers (a plain low-pass); going up, the line between neighbours.
    public static func resample(_ samples: [Float], from: Double, to: Double = Double(AudioFormat.sampleRate)) -> [Float] {
        guard from > 0, to > 0, !samples.isEmpty, from != to else { return samples }
        let count = Int((Double(samples.count) * to / from).rounded(.down))
        guard count > 0 else { return [] }
        let step = from / to
        var out = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let start = Double(i) * step
            if step > 1 {
                let lo = Int(start), hi = min(max(Int(start + step), lo + 1), samples.count)
                var sum: Float = 0
                for j in lo..<hi { sum += samples[j] }
                out[i] = sum / Float(hi - lo)
            } else {
                let lo = min(Int(start), samples.count - 1), hi = min(lo + 1, samples.count - 1)
                let t = Float(start - Double(lo))
                out[i] = samples[lo] * (1 - t) + samples[hi] * t
            }
        }
        return out
    }

    /// What goes with every turn from the Mac: the time where the user is, and that this is the Mac.
    public static func context(now: Date, timeZone: TimeZone, digestSummary: String?, quietHours: Bool) -> TalkContext {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return TalkContext(time: formatter.string(from: now), timezone: timeZone.identifier, device: "mac",
                           digestSummary: digestSummary, quietHours: quietHours)
    }

    /// How far her mouth opens (0...1) for a loudness in decibels (AVAudioPlayer metering: -160 silent, 0 full).
    public static func mouthOpen(decibels: Double) -> Double {
        guard decibels.isFinite else { return 0 }
        let floor = -45.0
        return max(0, min(1, (decibels - floor) / -floor))
    }

    /// Her mouth moves smoothly: opens fast, closes slower.
    public static func smoothedMouth(previous: Double, target: Double) -> Double {
        let rate = target > previous ? 0.6 : 0.3
        return previous + (target - previous) * rate
    }
}

/// How much of her voice he heard this turn, for POST /talk/stop's `played_ms` when he cuts her off: the sentences
/// that played to their end, plus how far into the one playing now. The Bridge places the cut with it, and her brain
/// keeps only what he heard (bridge/interruption.py, amika-brain barge.py).
public struct MacPlayedClock: Sendable, Equatable {
    public private(set) var finishedSeconds: Double = 0

    public init() {}

    /// A new turn: nothing of it played yet.
    public mutating func reset() { finishedSeconds = 0 }

    /// One sentence's voice (`pcmBytes` of 16-bit mono PCM) played to its end.
    public mutating func finished(pcmBytes: Int, sampleRate: Int = AudioFormat.sampleRate) {
        finishedSeconds += Self.seconds(pcmBytes: pcmBytes, sampleRate: sampleRate)
    }

    public static func seconds(pcmBytes: Int, sampleRate: Int = AudioFormat.sampleRate) -> Double {
        guard pcmBytes > 0, sampleRate > 0 else { return 0 }
        return Double(pcmBytes / 2) / Double(sampleRate)
    }

    /// At the cut: `current` is the playing sentence's position in seconds (nil when none is playing).
    public func playedMs(current: Double?) -> Int {
        let seconds = finishedSeconds + max(0, current.flatMap { $0.isFinite ? $0 : nil } ?? 0)
        return min(600_000, Int((seconds * 1000).rounded()))  // the Bridge's own limit (StopRequest.played_ms)
    }
}

/// The Mac's turn, streamed (intel-waits): the Mac app reads POST /talk/stream and /audio/stream, as the iPhone does,
/// so her voice starts with her first sentence instead of after her whole reply, and no request has to outlast a slow
/// Intel brain (the stream stays open with the Bridge's keep-alives). Fed one event at a time; says what to do with it.
public struct MacStreamTurn: Sendable, Equatable {
    public enum Step: Sendable, Equatable {
        /// What speech to text heard (a spoken turn): his line in the chat.
        case heard(String)
        /// Her words so far, for the caption.
        case words(String)
        /// One sentence of her voice (24 kHz mono PCM16), to play before the next.
        case play(Data)
        /// The turn is over: her whole line (and its care notice) for the chat. Its voice already played.
        case finish(TalkResponse)
        /// The Bridge's screening flagged the words while she is still answering: the card, now (care-after M5).
        case care(CareNotice)
        case nothing
    }

    public private(set) var words = ""
    public private(set) var finished = false
    /// Message E (care-after): the turn is flagged: none of her words are shown or said until the reply is whole and has
    /// passed the care check (CareReply), and then only what it says of them.
    public private(set) var flagged = false
    /// The flag landed on words a mind wrote freely that were already out: the turn is over with this fixed line.
    public private(set) var takenBack: TalkResponse?
    private var his = ""
    private let emergency: String
    private var heldVoice = Data()
    private var care: CareNotice?  // one that came while she spoke stands (M5)

    /// `his`: their typed words (a spoken turn's come with the stream), read by the phrase backstop at once.
    /// `emergency`: the help card's number on this Mac (CareReply.emergency).
    public init(his: String = "", emergency: String = "") {
        self.emergency = emergency
        self.his = his
        flagged = Self.flags(his)
    }

    private static func flags(_ words: String) -> Bool {
        CrisisBackstop.care(forUserText: words, cardEnabled: true)?.showsCard == true
    }

    /// Whether what is out of her words may stay beside the card.
    public var wordsMayStay: Bool { words.isEmpty || CareReply.passes(words, emergency: emergency) }

    private mutating func flag(_ care: CareNotice?) {
        flagged = true
        guard !wordsMayStay else { return }
        finished = true
        words = CareReply.line
        var reply = TalkResponse(text: words, avatarState: "idle")
        reply.care = care
        takenBack = reply
    }

    /// The whole reply on a flagged turn: its own voice only when no word of it was changed.
    private func checked(_ reply: TalkResponse) -> TalkResponse {
        guard flagged else { return reply }
        var out = reply
        out.text = CareReply.said(reply.text, his: his, check: CareReply.Check(flagged: true, emergency: emergency))
        if out.text != reply.text { out.avatarState = "idle" }
        out.audioBase64 = out.text == reply.text && !heldVoice.isEmpty ? heldVoice.base64EncodedString() : nil
        return out
    }

    public mutating func step(_ event: StreamEvent) -> Step {
        guard !finished else { return .nothing }
        switch event {
        case .transcript(let text):
            his = text
            if Self.flags(text) { flag(CrisisBackstop.care(forUserText: text, cardEnabled: true)) }
            return .heard(text)
        case .text(let delta):
            guard !flagged else { return .nothing }
            words += delta
            return .words(words)
        case .sentence(let sentence):
            guard !flagged else {
                heldVoice.append(sentence.audio ?? Data())
                return .nothing
            }
            return sentence.audio.map(Step.play) ?? .nothing
        case .done(let done):
            if done.care?.notice.answersWithTheFixedLine == true { flag(done.care?.notice) }
            if let takenBack { return .finish(takenBack) }
            finished = true
            var reply = TalkResponse(text: done.text, avatarState: done.avatarState, fallback: done.fallback, error: done.error,
                                     emotion: done.emotion)
            reply.care = done.care?.notice ?? care
            return .finish(checked(reply))
        case .error(let failure):
            // Nothing of hers could go out: the Bridge's fallback line, as a 503 from /talk carried it.
            if failure.care?.notice.answersWithTheFixedLine == true { flag(failure.care?.notice) }
            if let takenBack { return .finish(takenBack) }
            finished = true
            var reply = TalkResponse(text: failure.fallbackText, avatarState: "sad", fallback: true, error: failure.error)
            reply.care = failure.care?.notice ?? care
            return .finish(checked(reply))
        case .care(let care):
            if care.notice.showsCard { self.care = care.notice }
            if care.notice.answersWithTheFixedLine { flag(care.notice) }  // one only a model gave: the card, and her own reply
            return .care(care.notice)
        case .status, .tool, .approval:
            return .nothing
        }
    }
}

// MARK: The full window

/// The full window's sections, in sidebar order.
public enum MacSection: String, Sendable, CaseIterable, Identifiable {
    case home, digest, approvals, status, settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .home: "Amika"
        case .digest: "Messages"
        case .approvals: "Approvals"
        case .status: "Status"
        case .settings: "Settings"
        }
    }

    public var symbol: String {
        switch self {
        case .home: "heart.fill"
        case .digest: "envelope.fill"
        case .approvals: "checkmark.shield.fill"
        case .status: "waveform.path.ecg"
        case .settings: "gearshape.fill"
        }
    }

    public init(_ route: MacNotice.Route) {
        switch route {
        case .approvals: self = .approvals
        case .digest: self = .digest
        case .home: self = .home
        }
    }
}

/// Words of the full window that are rules, not decoration.
public enum MacText {
    /// Replies leave only after an explicit Yes (spec 18.3); the button says what it does.
    public static let sendQuestion = "Send this reply?"
    public static let sendYes = "Yes, send"
    public static let sendNo = "Not yet"
    /// Approvals are never automatic: the two buttons are the only way.
    public static let approve = "Approve"
    public static let deny = "Deny"
    public static let approvalsEmpty = "Nothing is waiting for your Yes."
    public static let digestEmpty = "All caught up. Nothing needs you."
    public static let chatEmpty = "Say hi. Hold the hotkey, press Talk, or type."
    /// Routes the Bridge on the lead branch does not have yet; the window says so instead of showing a blank.
    public static let comingLater = "Our Story, the calendar and the weather appear here when the Bridge offers them."
    public static let speakHourLabel = "Say the hour aloud on this Mac"
    public static let speakHourNote = "Amika speaks the hour on one device only. While Voice is on, that is the Watch; this Mac shows her line. On the iPhone, turn Voice off (or Haptics only on), then turn this on, to hear the hour here instead."
    public static let sharedSettingsNote = "These are set in Amika on the iPhone, which keeps the Watch, the Bridge and this Mac in step. This Mac only reads them."
    public static let launchAtLoginLabel = "Open Amika when I log in"
    public static let clickThroughLabel = "Let clicks pass through her on the desk"
    public static let clickThroughNote = "With this on you cannot drag or double-click her; turn it off here or in the menu bar."

    public static func replySent(to name: String) -> String { "Sent to \(name)." }
    public static func replyFailed(_ error: String) -> String {
        error.isEmpty ? "The reply was not sent. Try again." : "The reply was not sent: \(error)"
    }
}

// MARK: Delete All on the Mac

/// What Delete All removes on the Mac (spec 20.2, D-29): every key of the app's UserDefaults domain except how to
/// reach the Bridge (DeleteAll.keptKeys; the key stays in the Keychain, as on the iPhone) and what is only this Mac's
/// furniture: where she sits, the hotkey, launch at login. Chat lines, the digest and her last words are never kept
/// on disk by the Mac app; they live in memory and are cleared too.
public enum MacDeleteAll {
    public static let furnitureKeys: Set<String> = [
        MacDefaults.deskFrame, MacDefaults.hotkey, MacDefaults.clickThrough, MacDefaults.onDesk, MacDefaults.speakHour,
        MacDefaults.launchAtLoginAsked,
    ]

    public static func keysToRemove(from domainKeys: some Sequence<String>) -> [String] {
        DeleteAll.keysToRemove(from: domainKeys).filter { $0.hasPrefix("amika.") && !furnitureKeys.contains($0) }
    }

    public static let doneLine = "Deleted. Amika keeps nothing on this Mac."
    public static let bridgeUnreachableLine =
        "This Mac is wiped, but the Bridge could not be reached. Delete again when the Bridge is running."
    public static let notPairedLine =
        "This Mac is wiped. It is not paired with a Bridge, so nothing was deleted there: pair, then delete again."
}

/// The Mac app's UserDefaults keys, in one place.
public enum MacDefaults {
    public static let bridgeURL = "amika.bridgeURL"
    public static let deskFrame = "amika.mac.deskFrame"
    public static let hotkey = "amika.mac.hotkey"
    public static let clickThrough = "amika.mac.clickThrough"
    public static let onDesk = "amika.mac.onDesk"
    public static let speakHour = "amika.mac.speakHour"
    public static let launchAtLoginAsked = "amika.mac.launchAtLoginAsked"
    public static let quietUntil = "amika.mac.quietUntil"
    public static let sessionId = "amika.mac.sessionId"
    public static let artAbsence = "amika.mac.artAbsence"
}
