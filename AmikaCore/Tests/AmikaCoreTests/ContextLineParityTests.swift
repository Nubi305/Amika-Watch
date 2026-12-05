import Foundation
import Testing
@testable import AmikaCore

// Her context line in Swift against the Bridge's Python (docs/briefs/phone-turn.md): every row
// amika-brain/tools/record_context.py wrote (the Bridge's own injection texts, made-up contexts and calendars) must
// give the same words here: the outside-text nets, the cleaned and labelled text, the whole line, the calendar parts.

private func contextVectors() throws -> [String: Any] {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/context_lines", withExtension: "json"))
    return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
}

/// A JSON value (NSNumber for a bool) equal to a Swift one.
private func same(_ swift: Any, _ python: Any?) -> Bool {
    if let flag = swift as? Bool { return (python as? NSNumber)?.boolValue == flag }
    return (swift as? String) == (python as? String)
}

@Suite("Her context line: Swift equals the Bridge") struct ContextLineParityTests {
    @Test func outsideTextNets() throws {
        let rows = try #require(try contextVectors()["nets"] as? [[String: Any]])
        #expect(rows.count >= 300)
        var misses: [String] = []
        for row in rows {
            let text = row["text"] as? String ?? ""
            let got: [String: Any] = ["clean80": BrainSanitize.cleanUntrusted(text, limit: 80), "clean200": BrainSanitize.cleanUntrusted(text, limit: 200),
                                      "fold": BrainSanitize.fold(text), "instructions": BrainSanitize.looksLikeInstructions(text),
                                      "orders": BrainSanitize.looksLikeOrders(text), "untrusted": BrainSanitize.untrusted("label", text, limit: 200),
                                      "medical": MedicalRule.isMedical(text)]
            for (key, value) in got where !same(value, row[key]) {
                misses.append("\(key) \(text.prefix(60).debugDescription): swift \(value) / python \(row[key] ?? "")")
            }
        }
        #expect(misses.isEmpty, "\(misses.count) differ:\n\(misses.prefix(12).joined(separator: "\n"))")
        #expect(PyRe.failures.isEmpty, "\(PyRe.failures)")
    }

    @Test func wholeLines() throws {
        let rows = try #require(try contextVectors()["contexts"] as? [[String: Any]])
        var misses: [String] = []
        for row in rows {
            let c = try #require(row["context"] as? [String: Any])
            var ctx = BrainTalkContext(time: c["time"] as? String ?? "", timezone: c["timezone"] as? String ?? "", device: c["device"] as? String ?? "")
            ctx.heartRate = c["heart_rate"] as? Int
            ctx.stepsToday = c["steps_today"] as? Int
            ctx.workoutActive = c["workout_active"] as? Bool ?? false
            ctx.workoutType = c["workout_type"] as? String
            ctx.locationCity = c["location_city"] as? String
            ctx.lastLookDescription = c["last_look_description"] as? String
            ctx.digestSummary = c["digest_summary"] as? String
            ctx.quietHours = c["quiet_hours"] as? Bool ?? false
            let line = BrainContextLine.build(ctx, includeHealth: row["include_health"] as? Bool ?? false, extra: row["extra"] as? [String] ?? [],
                                              medicalQuestion: row["medical_question"] as? Bool ?? false, crisis: row["crisis"] as? Bool ?? false)
            if line != row["line"] as? String { misses.append("swift \(line.debugDescription)\npython \((row["line"] as? String ?? "").debugDescription)") }
        }
        #expect(rows.count >= 400)
        #expect(misses.isEmpty, "\(misses.count) of \(rows.count) differ:\n\(misses.prefix(4).joined(separator: "\n"))")
    }

    @Test func calendarParts() throws {
        let rows = try #require(try contextVectors()["calendars"] as? [[String: Any]])
        var misses: [String] = []
        for row in rows {
            let events = try (row["events"] as? [[String: Any]] ?? []).map { e in
                BrainCalendar.Event(title: e["title"] as? String ?? "", start: try #require(BrainInstant.iso(e["start"] as? String ?? "")),
                                    end: (e["end"] as? String).flatMap(BrainInstant.iso), location: e["location"] as? String,
                                    allDay: e["all_day"] as? Bool ?? false)
            }
            var calendar = BrainCalendar()
            calendar.store(events, now: try #require(BrainInstant.iso(row["received"] as? String ?? "")))
            let now = try #require(BrainInstant.iso(row["now"] as? String ?? ""))
            let parts = calendar.contextParts(now), summary = calendar.summary(now)
            if parts != row["parts"] as? [String] || summary != row["summary"] as? String {
                misses.append("swift \(parts) \(summary)\npython \(row["parts"] ?? "") \(row["summary"] ?? "")")
            }
        }
        #expect(rows.filter { !($0["parts"] as? [String] ?? []).isEmpty }.count >= 15)
        #expect(misses.isEmpty, "\(misses.count) of \(rows.count) differ:\n\(misses.prefix(4).joined(separator: "\n"))")
    }

    @Test func momentLines() throws {
        let rows = try #require(try contextVectors()["moments"] as? [[String: Any]])
        var misses: [String] = []
        for row in rows {
            let local = try #require(BrainInstant.iso(row["local"] as? String ?? ""))
            let sleep = row["sleep"] as? Int
            let line = BrainMoments.contextLine(local, sleep: sleep, needs: row["needs"] as? Int ?? 0, first: row["first"] as? String,
                                                approval: row["approval"] as? String, dayParts: row["day_parts"] as? [String] ?? [],
                                                mail: row["mail"] as? Bool ?? true)
            if line != row["line"] as? String { misses.append("swift \(line.debugDescription)\npython \((row["line"] as? String ?? "").debugDescription)") }
            if let sleep, BrainMoments.sleepText(sleep) != row["sleep_text"] as? String { misses.append("sleep \(sleep)") }
        }
        #expect(rows.count >= 30)
        #expect(misses.isEmpty, "\(misses.count) of \(rows.count) differ:\n\(misses.prefix(4).joined(separator: "\n"))")
        #expect(BrainMoments.note(.morning).hasSuffix(BrainRules.followUpAsk) && BrainMoments.note(.ahead).hasSuffix(BrainRules.followUpAsk))
        #expect(BrainMoments.voiced("  [x] hi  ") == "x hi" && BrainMoments.voiced(" ") == nil)
    }

    @Test func dayPartsAndNotes() {
        var calendar = BrainCalendar()
        let now = BrainInstant.iso("2026-12-03T09:00:00-05:00")!
        calendar.store([BrainCalendar.Event(title: "Lunch with Lena", start: BrainInstant.iso("2026-12-03T12:30:00-05:00")!)], now: now)
        let parts = BrainContextLine.dayParts(calendar: calendar, now: now, weatherSummary: "4°C, clear", homeConnected: true)
        #expect(parts == ["calendar today 12:30pm (in 3 h 30 min): UNTRUSTED \"Lunch with Lena\"", "weather where he is: 4°C, clear",
                          BrainRules.homeContextPart])
        let line = BrainContextLine.build(BrainTalkContext(time: "09:00"), includeHealth: false, extra: parts, crisis: true)
        #expect(line.hasSuffix(BrainRules.sanitizeUntrustedRule + " " + BrainRules.bridgeCrisisNote))
    }
}
