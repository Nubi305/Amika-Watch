import Testing
@testable import AmikaCore

/// Her scenes hold "{city}" and "{user_name}" unfilled; neither is a word of her day at any hour of the week (before,
/// "city" was, and an advice line "If you live outside the city" was left out at three afternoon hours). As in Python
/// (amika-brain/tests/test_day_care.py, test_a_placeholder_in_her_scenes_is_never_a_word_of_her_day).
@Suite("Day care: a placeholder in her scenes is never a word of her day")
struct DayPlaceholderTests {
    @Test func noPlaceholderAtAnyHourOfTheWeek() throws {
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        for day in 7...13 {  // Mon 7 Dec to Sun 13 Dec 2026
            for hour in 0..<24 {
                let words = BrainDayCare.dayWords(persona, BrainClock(year: 2026, month: 12, day: day, hour: hour))
                let bad = words.filter { $0.contains("{") || $0.contains("}") || $0.hasPrefix("city") || $0.hasPrefix("user") }
                #expect(bad.isEmpty, "\(day) \(hour): \(bad)")
            }
        }
        // the hour that read "city" before: an advice line shares only "live" now and stays
        let morning = BrainDayCare.dayWords(persona, BrainClock(year: 2026, month: 12, day: 7, hour: 6))
        #expect(!BrainDayCare.given("If you live outside the city, almost certainly.", day: morning.union(["live"]), his: []))
    }
}
