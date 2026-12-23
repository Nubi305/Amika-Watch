// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// her-morning step 1: tomorrow's pack on the iPhone (AmikaCore TomorrowPack builds and judges it, tested there). The
// nightly pass makes it and writes her pending morning line again from it, with no app open; the morning line and the
// day's first turn read it, or have it built live when it is missing or stale. One private file: any flag, Forget,
// import or Delete All removes it, and one being built meanwhile is not kept.
// Not measured on a device: iOS running the pass, the calendar read in the background.
import Foundation
import AmikaCore

@MainActor
enum PhoneTomorrow {
    /// The routines worker's store, once it is on the lead.
    static var routines: (any DayRoutineSource)?
    private static let talksKey = "amika.tomorrow.talks"
    /// Moved by every clear: a pack begun before it is not kept.
    private static var epoch = 0

    private static var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = .current
        return c
    }

    private static var pack: TomorrowPack? {
        get { PhonePrivateFiles.file(PrivateFiles.tomorrow).read().flatMap { try? JSONDecoder().decode(TomorrowPack.self, from: $0) } }
        set { PhonePrivateFiles.write(PrivateFiles.tomorrow, newValue.flatMap { try? JSONEncoder().encode($0) }) }
    }

    private static var talks: TomorrowTalks {
        get { UserDefaults.standard.data(forKey: talksKey).flatMap { try? JSONDecoder().decode(TomorrowTalks.self, from: $0) } ?? TomorrowTalks() }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: talksKey) }
    }

    /// The turn door's tell: every turn of theirs, whichever path answers it.
    static func talked(_ turnId: String, at date: Date) {
        var t = talks
        t.talked(turnId, at: date)
        if t != talks { talks = t }
    }

    /// What is sore for them, read from her memory now (off main); no memory open here: unreadable, never "nothing".
    static func sore() async -> CareSubjects {
        let store = PhoneHerMind.shared.memory()
        return await Task.detached { store.map(CareSubjects.read) ?? .unreadable }.value
    }

    static func clear() {
        epoch += 1
        PhonePrivateFiles.file(PrivateFiles.tomorrow).remove()
        PhoneLockVisit.drop()  // step 4: made from it
    }

    private static func inCare(_ now: Date) -> Bool { SpeaksFirstPhone.book.careEpisode(turn: nil, at: now) }

    private static func booked(_ b: HandsBooking) -> Bool { PhoneHands.shared.ledger.items.contains { $0.id == b.id && $0.fireAt == b.fireAt } }

    /// The nightly pass: the coming day's pack, then her pending morning line written again from it.
    static func night(now: Date = Date()) async {
        BedtimePhone.plan()  // the Watch's wind-down needs a word for each night
        guard let settings = PhoneIntentDoor.model?.settings else { return }
        guard await build(day: Tomorrow.day(for: now, calendar: calendar), settings: settings, weather: true, now: now) != nil else { return }
        await SpeaksFirstPhone.refreshMornings(settings: settings, now: now, olderThan: 0)
        await PhoneLockVisit.refresh(settings: settings, now: now)
    }

    /// Reads the day and keeps the pack. nil in a care episode, while Delete All runs, or when it was cleared meanwhile.
    private static func build(day: Date, settings: AmikaSettings, weather: Bool, now: Date) async -> TomorrowPack? {
        guard !PhoneIntentDoor.deleting, !inCare(now) else { return nil }
        let began = epoch
        let cal = calendar
        let facts = await PhoneMorningDay.facts(ring: day, settings: settings, weather: weather)
        // Read here, before the check below: the dates' read is async since crash-hunt moved it off the main thread
        // (Compile 51230834307: called without await inside the initializer, the iPhone app did not build).
        let dates = PhoneBirthdays.on ? await PhoneBirthdays.shown(now: now) : []
        guard began == epoch, !PhoneIntentDoor.deleting, !inCare(now) else { return nil }
        var sources = TomorrowSources(events: facts.events, reminders: facts.reminders, weather: facts.weather,
                                      routines: routines?.routines(on: day, calendar: cal),
                                      dates: dates,
                                      flaggedTurns: PhoneHands.shared.flaggedTurns)
        sources.careWithoutMemory = .unreadable
        let read = sources
        let store = PhoneHerMind.shared.memory(), earlier = pack
        let made = await Task.detached {  // off main: it reads her memory
            Tomorrow.build(read, store: store, day: day, now: now, calendar: cal, careEpisode: false, earlier: earlier)
        }.value
        guard began == epoch, !PhoneIntentDoor.deleting, !inCare(now) else { return nil }
        pack = made
        return made
    }

    /// The facts of the morning that rings at `ring`, and when they were read: the ready pack, else read now.
    static func morning(ring: Date, settings: AmikaSettings, now: Date = Date()) async -> (facts: MorningDayFacts, readAt: Date) {
        let day = calendar.startOfDay(for: ring)
        var found = pack
        if found?.ready(for: day, now: now, calendar: calendar, maxAge: MorningFresh.refreshAfter, talkedAt: talks.last(except: nil)) != true {
            found = await build(day: day, settings: settings, weather: true, now: now)
        }
        guard let found else { return (MorningDayFacts(), now) }
        let policy = PhoneSoul.policy()
        return (found.morning(calendarOn: PhoneMorningDay.calendarOn(settings), remindersOn: policy.gate("reminders") == .run,
                              weatherOn: settings.weatherContext && policy.gate("weather") == .run, booked: booked), found.madeAt)
    }

    /// The day's first turn: what today holds, for her context line; [] on any other turn or in a care episode.
    static func firstTurn(_ turnId: String, words: String, settings: AmikaSettings, now: Date = Date()) async -> [String] {
        let talks = talks
        guard !inCare(now), talks.first(turnId, now: now, calendar: calendar) else { return [] }
        let day = calendar.startOfDay(for: now)
        var found = pack
        if found?.ready(for: day, now: now, calendar: calendar, maxAge: TomorrowPack.firstTurnAge, talkedAt: talks.last(except: turnId)) != true {
            // no network, and a bound: her answer never waits for the pack (one that comes later is kept)
            found = await Deadline.value(within: TomorrowPack.firstTurnWait) { await build(day: day, settings: settings, weather: false, now: now) }
        }
        guard let found else { return [] }
        return Tomorrow.contextParts(found, words: words, now: now, calendar: calendar, calendarOn: PhoneMorningDay.calendarOn(settings),
                                     remindersOn: PhoneSoul.policy().gate("reminders") == .run, booked: booked)
    }
}
