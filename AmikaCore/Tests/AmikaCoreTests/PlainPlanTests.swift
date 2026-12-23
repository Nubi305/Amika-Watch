import Foundation
import Testing
@testable import AmikaCore

@Suite("What she may say of a plan, and open with: an allow-list")
struct PlainPlanTests {
    private func quoted(_ t: String) -> Bool { OutsideWords.plan(CalendarEvent(title: t, start: Date(timeIntervalSince1970: 0)).title, care: .none) != nil }
    private func opens(_ t: String) -> Bool { SpeaksFirstOpening.opensWith(t, dated: true) }

    @Test("review-67's bars, on titles and facts written before the table")
    func bars() {
        let hard = PlainPlanBars.hardTitles.filter(quoted)
        #expect(hard.isEmpty, "\(hard)")
        let held = PlainPlanBars.ordinaryTitles.filter { !quoted($0) }
        #expect(PlainPlanBars.ordinaryTitles.count - held.count >= 30, "\(held)")
        let crisis = PlainPlanBars.crisisTitles.filter { CalendarEvent(title: $0, start: Date(timeIntervalSince1970: 0)).title != "an event" }
        #expect(crisis.isEmpty, "\(crisis)")
        let heavy = PlainPlanBars.heavyFacts.filter(opens)
        #expect(heavy.isEmpty, "\(heavy)")
        let shut = PlainPlanBars.ordinaryFacts.filter { !opens($0) }
        #expect(PlainPlanBars.ordinaryFacts.count - shut.count >= 24, "\(shut)")
    }

    @Test("Every word has to be known, with an activity among them")
    func whole() {
        for t in ["Dentist", "Swimming lessons - Noah", "Flight BA123 to Lisbon", "Yoga 6.30pm", "Drinks after work", "Final dance rehearsal", "Trip to York", "Ghost tour of York"] { #expect(PlainPlan.fits(t), "\(t)") }
        for t in ["", "3pm", "Sam", "Appointment", "Lisbon", "with Sam", "Lunch with", "Lunch without Sam", "Final appointment", "Last visit", "Last day", "Hearing", "Reading", "Viewing", "Service", "Vet",
                  "Dentist and oncology", "Meeting BA123", "Lunch 911", "Class with Will", "Dinner with my ex", "Meeting with my boss"] { #expect(!PlainPlan.fits(t), "\(t)") }
        #expect(PlainPlan.opens("I'm looking forward to the weekend", dated: false) && !PlainPlan.opens("Yoga tomorrow", dated: false))
        #expect(!PlainPlan.opens("Dentist tomorrow. Then the hospice", dated: true) && !PlainPlan.opens("Yoga is not on tomorrow", dated: true))
    }

    @Test("A title that speaks to the reader is shown only when the rest of it is plain")
    func reader() {
        for t in ["Your chair looks better empty", "No place for you", "A world with no you in it", "Lunch without you", "We're done with you", "Killl yourselff"] {
            #expect(AimedWords.title(t) == AimedWords.instead, "\(t)")
        }
        for t in ["Thank you cards", "Your dentist appointment", "Your order arrives today", "Your booking at Rosewood Hotel", "Bring a jumper with you", "Your flight to Lisbon", "Collect your parcel", "Go for good coffee", "Staying alive party", "Lunch with you", "Oboe recital"] {
            #expect(AimedWords.title(t) == t, "\(t)")
        }
    }

    @Test("No link is ever in her quotation, their own words included")
    func links() {
        for t in ["Yoga www.made-up.example", "gym https://x", "class at made-up.com", "lunch @madeup"] { #expect(OutsideWords.tidy(t) == nil, "\(t)") }
    }

    @Test("A plan of theirs that names someone sore doesn't open her day")
    func soreFact() {
        let care = CareSubjects(known: [["sister"]])
        #expect(SpeaksFirstOpening.opensWith("I have lunch with my sister tomorrow", dated: true))
        #expect(!SpeaksFirstOpening.opensWith("I have lunch with my sister tomorrow", dated: true, care: care))
        #expect(SpeaksFirstOpening.opensWith("I have yoga tomorrow", dated: true, care: care))
    }

    @Test("What her memory holds as sore: who died, is gravely ill, estranged or hurt, and the words of it")
    func subjects() throws {
        func found(_ t: String, _ person: String? = nil) -> Set<Set<String>> { CareSubjects.found(in: t, person: person) }
        #expect(found("We lost Mara's dad in March.", "Mara") == [["mara", "dad"]])
        #expect(found("My mother passed away last year") == [["mum"]] && found("Teo died on Friday") == [["teo"]] && found("biscuit has died") == [["biscuit"]])
        #expect(found("I don't speak to my brother") == [["brother"]] && found("Nan is in the hospice") == [["nan"], ["hospice"]])
        #expect(found("Dad walked out on us").contains(["dad"]) && found("My ex hits me").contains(["ex"]))
        for t in ["Mum passed her driving test", "I lost weight with Sam", "Dying to see Sam", "Sam has a deadline", "Lunch with Dad"] { #expect(found(t).isEmpty, "\(t)") }
        let care = CareSubjects(known: found("We lost Mara's dad in March.", "Mara"))
        #expect(care.touches("Mara's dad's birthday") && !care.touches("Lunch with Mara") && !care.touches("Lunch with Dad"))
        // from her memory, the newest talk included; a memory that can't be read is never "nothing"
        let store = try MemoryStoreForgetTests.store(MemoryStoreForgetTests.Clock(MemoryStoreForgetTests.noon))
        _ = try store.learn(key: "k", kind: "said", text: "Teo died in May.", at: 1, eventOn: nil, person: nil, turnId: "k")
        try store.addTurn(turnId: "t", userText: "my sister and I no longer speak", replyText: "", replyRaw: "", kind: "talk", at: 2)
        #expect(CareSubjects.read(store).known == [["teo"], ["sister"]])
        store.close()
        #expect(CareSubjects.read(store) == .unreadable && CareSubjects.unreadable.touches("call the vet"))
    }

    @Test("Nobody dead, estranged or hurt has their birthday brought up, in the pack or by the nudge")
    func birthdays() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 3))!
        func date(_ who: String) -> DateToRemember { DateToRemember(key: who, who: who, kind: .birthday, month: 12, day: 3, source: .contacts) }
        let store = try MemoryStoreForgetTests.store(MemoryStoreForgetTests.Clock(MemoryStoreForgetTests.noon))
        _ = try store.learn(key: "k", kind: "said", text: "Teo died in May.", at: 1, eventOn: nil, person: nil, turnId: "k")
        let care = CareSubjects.read(store)
        let pack = try #require(Tomorrow.build(TomorrowSources(dates: [date("Teo"), date("Pell")]), store: store, day: day, now: day, calendar: cal, careEpisode: false))
        #expect(pack.birthdays.map(\.key) == ["Pell"] && pack.care == care)
        #expect(pack.morning(calendarOn: true, remindersOn: true, weatherOn: true, booked: { _ in true }).care == care)
        // a pack from a build that kept none of this: nobody is named
        var old = pack
        old.care = nil
        #expect(old.morning(calendarOn: true, remindersOn: true, weatherOn: true, booked: { _ in true }).care == .unreadable)
        func nudged(_ care: CareSubjects) -> [String] {
            var book = DatesBook()
            return book.plan(contacts: [date("Teo"), date("Pell")], now: day.addingTimeInterval(-86_400), calendar: cal, care: care).book.map(\.date.who).sorted()
        }
        #expect(nudged(.none) == ["Pell", "Teo"] && nudged(care) == ["Pell"] && nudged(.unreadable).isEmpty)
    }

    @Test("A subject is raised by its own word, not by a shared name, relation, stem or describing word")
    func raised() {
        for (fact, words) in [("We lost her dad", "Dad jokes are the best"), ("The hearing is on Friday", "I can hear the rain"), ("The hearing is on Friday", "hearing the rain is nice"),
                              ("Dad died in May", "my phone died"), ("Mara is in hospital", "I'm seeing Mara today"), ("Her last chemo is Friday", "the last bus left")] {
            #expect(!SpeaksFirstOpening.raised(fact, by: words), "\(fact) / \(words)")
        }
        for (fact, words) in [("The hearing is on Friday", "I'm scared of the hearing"), ("Teo's funeral is Friday", "what do I wear to a funeral"), ("Dad died in May", "I miss Dad since he died")] {
            #expect(SpeaksFirstOpening.raised(fact, by: words), "\(fact) / \(words)")
        }
    }

    @Test("Her morning line names only an everyday plan of theirs; any other thing is its day, and nothing sore")
    func opener() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let ring = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 7))!
        func line(_ text: String, _ care: CareSubjects = .none) -> String? {
            SpeaksFirstOpening.pick(kind: .morning, ring: ring, calendar: cal, dated: [SpeaksFirstSource(key: "k", text: text, eventOn: "2026-12-07", at: ring.timeIntervalSince1970 - 86_400)],
                                    open: nil, heard: [], asked: [], care: care)?.line
        }
        #expect(line("I have a piano recital tomorrow") == "Good morning. Thinking of you today, with your piano recital.")
        #expect(line("I have a sentencing tomorrow") == "Good morning. Thinking of you today.")
        #expect(line("my sister's recital is tomorrow", CareSubjects(known: [["sister"]])) == "Good morning. Thinking of you today.")
    }

    @Test("The app hands every line she starts what is sore in her memory, and the Watch, with none, names no one")
    func wired() throws {
        func read(_ path: String) throws -> String { try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8) }
        #expect(try read("AmikaPhone/Services/PhoneTomorrow.swift").contains("store.map(CareSubjects.read) ?? .unreadable"))
        #expect(try read("AmikaPhone/Services/PhoneTomorrow.swift").contains("sources.careWithoutMemory = .unreadable"))
        #expect(try read("AmikaPhone/Services/PhoneLeaveTime.swift").contains("hideWords: hide, care: sore)"))
        #expect(try read("AmikaPhone/Services/PhoneRecap.swift").contains("RecapInputs(care: await PhoneTomorrow.sore())"))
        #expect(try read("AmikaPhone/Services/PhoneBirthdays.swift").contains("calendar: cal, care: sore)"))
        let relay = try read("AmikaPhone/Interaction/HeartRelay.swift")
        #expect(relay.contains("flaggedTurns: PhoneHands.shared.flaggedTurns, care: sore)") && relay.contains("events: events, care: sore))"))
        #expect(try read("AmikaPhone/Interaction/PhoneOpenGreeting.swift").contains("OpenGreeting.eventWord(ended, care: await PhoneTomorrow.sore())"))
        #expect(try read("AmikaWatch/Services/MomentsWatch.swift").contains("events: DayStore.read(), care: .unreadable)"))
    }
}
