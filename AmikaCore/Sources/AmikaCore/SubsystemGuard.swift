import Foundation

// crash-shield step 4 (docs/briefs/crash-shield.md): crash-hunt's MindCrashGuard, for every part of the app that can
// step down. A marker is written as a subsystem's risky work begins (her mind's load or reply, her voice, her 3D look,
// her art pack), at the level it runs at, and removed when that work returns or throws. A marker found at the next
// launch means the app ended inside it: that subsystem steps down one rung for the rest of this build, says so once in
// plain words, and comes back with the next build (a fix) or the person's "Try again".
//
// The rungs: full -> reduced -> off where a reduced way exists (her mind: GPU -> CPU -> off), else full -> off
// (voice -> text, 3D look -> her art pack, art pack -> the placeholder). Two markers open at once: the newest is blamed
// (the work started last is the likeliest cause; if it was not, the next crash blames the other).
// The crisis screen is not a subsystem here: crisis help never steps down (R-022).
// The files hold subsystem names, levels, a build and counts: never the person's words, a path or a token.

/// How much of a subsystem may run, for the rest of this build.
public enum GuardLevel: Int, Codable, Sendable, Comparable, CaseIterable {
    case full = 0
    /// Her mind on the CPU; the subsystems with no reduced way never use it.
    case reduced = 1
    case off = 2

    public static func < (a: GuardLevel, b: GuardLevel) -> Bool { a.rawValue < b.rawValue }
}

public extension ShieldSubsystem {
    /// True where a slower, safer way exists between full and off (her mind's CPU).
    var hasReducedLevel: Bool { self == .mind }

    /// The rung after a crash at `level`.
    func stepDown(from level: GuardLevel) -> GuardLevel {
        switch level {
        case .full: hasReducedLevel ? .reduced : .off
        case .reduced, .off: .off
        }
    }

    /// One plain line for a subsystem that stepped down (nil at full).
    func stepDownNote(_ level: GuardLevel) -> String? {
        switch (self, level) {
        case (_, .full): nil
        case (.mind, .reduced):
            "Amika's mind stopped the app while using the graphics chip, so on this version it runs on the processor (slower replies)."
        case (.mind, _):
            "Amika's mind stopped the app on this version, so it is turned off until the next update. Lite Amika or your Mac answers, and crisis help always works."
        case (.voice, _):
            "Amika's voice stopped the app on this version, so she speaks with the built-in voice until the next update or Try again."
        case (.look3D, _):
            "Amika's 3D look stopped the app on this version, so she shows her art pack until the next update or Try again."
        case (.artPack, _):
            "Amika's art pack stopped the app on this version, so a soft glow stands in her place until the next update or Try again."
        case (let other, _):
            "\(other.title.prefix(1).uppercased() + other.title.dropFirst()) stopped the app on this version, so it is off until the next update or Try again."
        }
    }
}

public final class SubsystemGuard: @unchecked Sendable {
    struct Record: Codable, Equatable {
        var build: String
        var levels: [ShieldSubsystem: GuardLevel] = [:]
        /// Subsystems whose step-down line was already shown once.
        var announced: Set<ShieldSubsystem> = []
    }

    struct Open: Codable, Equatable {
        var subsystem: ShieldSubsystem
        var level: GuardLevel
        var count: Int
    }

    private struct Markers: Codable {
        var build: String
        /// Oldest first: the last one is the newest work.
        var open: [Open]
    }

    private let lock = NSLock()
    private let markerURL: URL
    private let recordURL: URL
    public let build: String
    private var record: Record
    private var open: [Open] = []
    /// The subsystem the last run ended inside, and the level it ran at (nil: it ended outside any of them).
    public let crashedIn: ShieldSubsystem?
    public let crashedAtLevel: GuardLevel?

    /// Reads the markers the last run left, steps the newest one's subsystem down, and removes them.
    /// `diedInFront`: the last run ended in front (RunLedger.diedInFront). A marker left by a run the system ended in
    /// the background (a swipe-away, a reclaim mid-reply, a Watch turn the system cut) steps nothing down, her mind
    /// included (D-56405, review-59): in the background her mind always runs on the CPU, so one iOS reclaim during a
    /// Watch turn would otherwise turn it off.
    public init(folder: URL, build: String, diedInFront: Bool = true) {
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        markerURL = folder.appendingPathComponent("subsystems-working.json")
        recordURL = folder.appendingPathComponent("subsystem-levels.json")
        self.build = build
        var record = (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
            ?? Record(build: build)
        if record.build != build { record = Record(build: build) }  // a new build: everything at full again
        var crashed: Open?
        if let data = try? Data(contentsOf: markerURL), let markers = try? JSONDecoder().decode(Markers.self, from: data) {
            if markers.build == build,
               diedInFront, let newest = markers.open.last(where: { $0.subsystem.stepsDown }) {
                crashed = newest
                let current = record.levels[newest.subsystem] ?? .full
                // Her mind steps one rung from where it stands (D-56401, review-59): a first crash on the CPU (the
                // simulator, a hot phone, a background turn) gives the CPU rung, not off; off after a crash on each or
                // two on the CPU. The others step from the level the work ran at.
                let from = newest.subsystem.hasReducedLevel ? current : max(current, newest.level)
                let next = newest.subsystem.stepDown(from: from)
                record.levels[newest.subsystem] = max(current, next)
                record.announced.remove(newest.subsystem)
            }
            try? fm.removeItem(at: markerURL)
        }
        crashedIn = crashed?.subsystem
        crashedAtLevel = crashed?.level
        self.record = record
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(record) { try? data.write(to: recordURL, options: .atomic) }
    }

    private func saveMarkers() {
        if open.isEmpty {
            try? FileManager.default.removeItem(at: markerURL)
        } else if let data = try? JSONEncoder().encode(Markers(build: build, open: open)) {
            try? data.write(to: markerURL, options: .atomic)
        }
    }

    /// How much of `subsystem` may run now.
    public func level(_ subsystem: ShieldSubsystem) -> GuardLevel {
        lock.withLock { record.levels[subsystem] ?? .full }
    }

    /// Whether `subsystem` may start at all.
    public func allows(_ subsystem: ShieldSubsystem) -> Bool { level(subsystem) != .off }

    /// Before risky work in `subsystem` at `level` (default: the level it may run at). Written before it returns: a
    /// crash in the work that follows leaves it behind.
    public func begin(_ subsystem: ShieldSubsystem, at level: GuardLevel? = nil) {
        lock.withLock {
            let at = level ?? (record.levels[subsystem] ?? .full)
            if let index = open.firstIndex(where: { $0.subsystem == subsystem && $0.level == at }) {
                var entry = open.remove(at: index)
                entry.count += 1
                open.append(entry)  // now the newest
            } else {
                open.append(Open(subsystem: subsystem, level: at, count: 1))
            }
            saveMarkers()
        }
    }

    /// After it returned or threw: no crash there. Ends the newest open work of `subsystem`.
    public func end(_ subsystem: ShieldSubsystem) {
        lock.withLock {
            guard let index = open.lastIndex(where: { $0.subsystem == subsystem }) else { return }
            open[index].count -= 1
            if open[index].count <= 0 { open.remove(at: index) }
            saveMarkers()
        }
    }

    /// The subsystem whose work began last and is still running (the hang watchdog's blame).
    public var newestOpen: ShieldSubsystem? { lock.withLock { open.last?.subsystem } }

    /// What stepped down on this build, in ShieldSubsystem's order.
    public var steppedDown: [(subsystem: ShieldSubsystem, level: GuardLevel)] {
        lock.withLock {
            ShieldSubsystem.allCases.compactMap { s in
                guard let level = record.levels[s], level != .full else { return nil }
                return (s, level)
            }
        }
    }

    /// The step-down lines not shown yet; each is returned once (then only Settings > Crashes and Hangs shows it).
    public func takeAnnouncements() -> [String] {
        lock.withLock {
            var lines: [String] = []
            for s in ShieldSubsystem.allCases {
                guard let level = record.levels[s], level != .full, !record.announced.contains(s),
                      let line = s.stepDownNote(level) else { continue }
                lines.append(line)
                record.announced.insert(s)
            }
            if !lines.isEmpty { save() }
            return lines
        }
    }

    /// The line for one subsystem (Settings > Crashes and Hangs), nil while it runs as usual.
    public func note(_ subsystem: ShieldSubsystem) -> String? { subsystem.stepDownNote(level(subsystem)) }

    /// "Try again": `subsystem` (or every one) back at full on this build. A crash in it again steps it down again.
    public func tryAgain(_ subsystem: ShieldSubsystem? = nil) {
        lock.withLock {
            if let subsystem {
                record.levels[subsystem] = nil
                record.announced.remove(subsystem)
            } else {
                record = Record(build: build)
            }
            save()
        }
    }

    /// UI tests: `subsystem` already stepped down to `level` on this build (its line taken as said), written into a
    /// fresh folder before the shield is made (Shared/AppCrashShield, `-AmikaUITestMindSteppedDown`).
    public static func seedStepDown(folder: URL, build: String, subsystem: ShieldSubsystem, level: GuardLevel) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let record = Record(build: build, levels: [subsystem: level], announced: [subsystem])
        if let data = try? JSONEncoder().encode(record) {
            try? data.write(to: folder.appendingPathComponent("subsystem-levels.json"), options: .atomic)
        }
    }

    /// A Lab reset: the record and any marker of this run.
    public func reset() {
        lock.withLock {
            record = Record(build: build)
            open = []
            try? FileManager.default.removeItem(at: recordURL)
            try? FileManager.default.removeItem(at: markerURL)
        }
    }
}
