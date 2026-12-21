import Foundation
import Testing
@testable import AmikaCore

// everywhere (docs/briefs/everywhere.md): the rules her surfaces on the iPhone and the Watch follow. Every clock is
// fixed (New York); made-up lines and events only.

@Suite("everywhere step 1: her messages look like her")
struct HerMessageTests {
    @Test func herLinesAndRecapsAreHerMessagesTheirRemindersAreNot() {
        #expect(HerMessage.isHers(identifier: SpeaksFirstPlan.identifierPrefix + "morning-20261221"))
        #expect(HerMessage.isHers(identifier: SpeaksFirstPlan.identifierPrefix + "checkin-1"))
        #expect(HerMessage.isHers(identifier: RecapKind.identifierPrefix + "evening-1798000000"))
        #expect(!HerMessage.isHers(identifier: "amika-reminder-b1"))
        #expect(!HerMessage.isHers(identifier: AlertNotificationContent.identifierPrefix + "a1"))
        #expect(!HerMessage.isHers(identifier: "amika-hourly-9"))
    }

    @Test func oneThreadForEverythingSheSaysFirst() {
        #expect(HerMessage.threadIdentifier == SpeaksFirstPlan.threadIdentifier)
        #expect(HerMessage.conversationIdentifier == HerMessage.threadIdentifier)
    }

    @Test func theRecapsIdentifierUsesItsPrefix() {
        let at = Date(timeIntervalSince1970: 1_798_000_000)
        let item = ProactiveItem.recap(.evening, text: "A made-up recap.", at: at)
        #expect(item.id.hasPrefix(RecapKind.identifierPrefix))
        #expect(HerMessage.isHers(identifier: item.id))
    }

    @Test func herFaceComesFromThePackOrTheStandInAndPlainWithoutTheEntitlement() {
        #expect(HerMessage.style(entitled: true, packFace: true) == .communication(.pack))
        #expect(HerMessage.style(entitled: true, packFace: false) == .communication(.standIn))
        #expect(HerMessage.style(entitled: false, packFace: true) == .plain)
        #expect(HerMessage.style(entitled: false, packFace: false) == .plain)
    }

    @Test func replyingToHerGoesThroughTheTurnDoorAsATalk() {
        let route = NotificationRouter.route(category: NotificationCatalog.first, action: NotificationCatalog.answerHer,
                                             userInfo: [:], text: "  a made-up answer ")
        #expect(route == .talk(text: "a made-up answer"))
    }

    @Test func theSetupLinesSayWhatEachMissingPieceWouldAdd() {
        let none = EverywhereSetup.lines(appGroupShared: false, communicationEntitled: false)
        #expect(none == [EverywhereSetup.appGroupMissing, EverywhereSetup.communicationMissing])
        let both = EverywhereSetup.lines(appGroupShared: true, communicationEntitled: true)
        #expect(both == [EverywhereSetup.appGroupPresent, EverywhereSetup.communicationPresent])
        #expect(EverywhereSetup.lines(appGroupShared: nil, communicationEntitled: false) == [EverywhereSetup.communicationMissing])
        for line in none + both { #expect(!line.contains("group.") && !line.contains("TEAM")) }
    }

    @Test func theAppGroupLineFollowsTheDeviceDaysFlags() {
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: false, suffix: nil, container: nil, widgetSameGroup: nil)) == false)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: false, widgetSameGroup: true)) == false)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: true, widgetSameGroup: false)) == false)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: true, widgetSameGroup: nil)) == nil)
        #expect(EverywhereSetup.appGroupShared(DeviceAppGroup(configured: true, suffix: false, container: true, widgetSameGroup: true)) == true)
    }
}

@Suite("everywhere step 2: Lock Screen and StandBy follow her day")
struct SurfaceTimelineTests {
    let cal = newYork()
    let quiet = QuietHours()  // 23:00-07:00

    func snap(_ things: [SurfaceThing], care: Date? = nil, previews: Bool = false, reply: Bool = false) -> SurfaceSnapshot {
        SurfaceSnapshot(mood: .idle, things: things, careUntil: care, showPreviews: previews, replyWaiting: reply,
                        updatedAt: at(2026, 12, 21, 6))
    }
    func entry(_ date: Date, _ s: SurfaceSnapshot?) -> SurfaceEntry {
        SurfaceTimeline.entry(at: date, snapshot: s, quiet: quiet, calendar: cal, clock: .twelve)
    }
    var lunch: SurfaceThing { SurfaceThing(id: "e1", kind: .event, title: "Lunch with made-up Sam", at: at(2026, 12, 21, 12), ends: at(2026, 12, 21, 13)) }
    var pills: SurfaceThing { SurfaceThing(id: "r1", kind: .reminder, title: "made-up pills", at: at(2026, 12, 21, 15)) }

    @Test func morningGreetingFaceThenNextEventFaceThenQuietAtNight() {
        let s = snap([lunch])
        #expect(entry(at(2026, 12, 21, 7, 30), s).face == .morning)
        #expect(entry(at(2026, 12, 21, 10), s).face == .resting)
        #expect(entry(at(2026, 12, 21, 11, 40), s).face == .nextUp)
        #expect(entry(at(2026, 12, 21, 23, 30), s).face == .quiet)
        #expect(entry(at(2026, 12, 21, 23, 30), s).line == nil)
    }

    @Test func theNextThingShowsTheirWordsOnlyWithPreviewsOn() {
        let hidden = entry(at(2026, 12, 21, 10), snap([lunch]))
        #expect(hidden.line == "12pm · An event")
        #expect(!(hidden.line ?? "").contains("Sam") && !hidden.spoken.contains("Sam"))
        let shown = entry(at(2026, 12, 21, 10), snap([lunch], previews: true))
        #expect(shown.line == "12pm · Lunch with made-up Sam")
        #expect(shown.short == "Next 12pm")
    }

    @Test func doneIsOfferedOnADueReminderNeverOnAnEvent() {
        let s = snap([lunch, pills])
        #expect(entry(at(2026, 12, 21, 11, 45), s).doneId == nil)  // the event is next
        #expect(entry(at(2026, 12, 21, 14, 45), s).doneId == nil)  // next, not rung yet
        #expect(entry(at(2026, 12, 21, 14, 45), s).face == .nextUp)
        #expect(entry(at(2026, 12, 21, 15, 20), s).doneId == "r1")  // rung, still due
        #expect(entry(at(2026, 12, 21, 15, 31), s).line == nil)  // past its due window
        #expect(entry(at(2026, 12, 21, 15, 20), s.without("r1")).doneId == nil)
    }

    @Test func nothingIsShownInACareEpisode() {
        let s = snap([lunch, pills], care: at(2026, 12, 21, 14), previews: true, reply: true)
        for hour in [8, 11, 12, 13] {
            let e = entry(at(2026, 12, 21, hour, 50), s)
            #expect(e.line == nil && e.short == nil && e.doneId == nil && e.relevance == 0)
            #expect(e.face == .resting)
        }
        #expect(entry(at(2026, 12, 21, 15, 5), s).doneId == "r1")  // the window over, back as before
    }

    @Test func withoutTheAppGroupItIsTheStandInWithNothingOfTheirs() {
        let e = entry(at(2026, 12, 21, 11, 45), nil)
        #expect(e.standIn && e.line == nil && e.doneId == nil)
        #expect(entry(at(2026, 12, 21, 2), nil).face == .quiet)
    }

    @Test func theTimelineChangesAtEachMomentThatMatters() {
        let built = SurfaceTimeline.build(now: at(2026, 12, 21, 6), snapshot: snap([lunch, pills]), quiet: quiet,
                                          calendar: cal, clock: .twelve)
        let dates = Set(built.entries.map(\.date))
        for d in [at(2026, 12, 21, 7), at(2026, 12, 21, 9), at(2026, 12, 21, 11, 30), at(2026, 12, 21, 12),
                  at(2026, 12, 21, 13), at(2026, 12, 21, 14, 30), at(2026, 12, 21, 15), at(2026, 12, 21, 15, 30),
                  at(2026, 12, 21, 23)] {
            #expect(dates.contains(d), "missing \(d)")
        }
        #expect(built.entries.count <= SurfaceTimeline.maxEntries)
        #expect(built.entries.map(\.date) == built.entries.map(\.date).sorted())
        #expect(built.reloadAfter == at(2026, 12, 21, 7))
    }

    @Test func deleteAllLeavesNothingToDraw() {
        // Delete All sweeps every key of the group's domain (PetStore.clear and wipeThisPhone); after it, the surfaces
        // read no snapshot and draw the stand-in.
        let keys = [SurfaceSnapshot.key, SurfaceSnapshot.previewsKey, SurfaceDoneQueue.key]
        #expect(Set(DeleteAll.keysToRemove(from: keys)) == Set(keys))
        #expect(SurfaceSnapshot.decode(nil) == nil)
        let built = SurfaceTimeline.build(now: at(2026, 12, 21, 10), snapshot: nil, quiet: quiet, calendar: cal, clock: .twelve)
        #expect(built.entries.allSatisfy { $0.standIn && $0.line == nil })
    }

    @Test func theSnapshotRoundTripsWithoutHerWords() {
        let s = snap([lunch], previews: true)
        #expect(SurfaceSnapshot.decode(s.encoded()) == s)
        #expect(!String(decoding: s.encoded(), as: UTF8.self).contains("\"line\""))
    }

    @Test func doneQueueKeepsEachIdOnceAndDrains() {
        var q = SurfaceDoneQueue()
        q.add("r1"); q.add("r1"); q.add("h2")
        #expect(q.drain() == ["r1", "h2"])
        #expect(q.ids.isEmpty)
    }

    @Test func theAppsSnapshotKeepsTheNextDaysEventsAndRemindersNotTimers() {
        let now = at(2026, 12, 21, 9)
        let events = [CalendarEvent(title: "made-up standup", start: at(2026, 12, 21, 10), end: at(2026, 12, 21, 10, 30)),
                      CalendarEvent(title: "made-up holiday", start: at(2026, 12, 21, 0), isAllDay: true),
                      CalendarEvent(title: "made-up past", start: at(2026, 12, 21, 7), end: at(2026, 12, 21, 8)),
                      CalendarEvent(title: "made-up far", start: at(2026, 12, 23, 10))]
        func t(_ d: Date) -> TimeInterval { d.timeIntervalSince1970 }
        let reminders = [HandsBooking(id: "r1", kind: .reminder, fireAt: t(at(2026, 12, 21, 8, 45)), text: "made-up call"),
                         HandsBooking(id: "r2", kind: .reminder, fireAt: t(at(2026, 12, 21, 8)), text: "made-up old"),
                         HandsBooking(id: "r3", kind: .reminder, fireAt: t(at(2026, 12, 21, 12)), text: "made-up done"),
                         HandsBooking(id: "t1", kind: .timer, fireAt: t(at(2026, 12, 21, 9, 10)), text: "pasta")]
        let s = SurfaceSnapshot.make(mood: .talking, events: events, reminders: reminders, done: ["r3"], careEpisode: false,
                                     showPreviews: false, replyWaiting: true, now: now)
        #expect(s.things.map(\.title) == ["made-up call", "made-up standup"])
        #expect(s.things.map(\.kind) == [.reminder, .event])
        #expect(s.mood == PetState.talking.lasting)
        #expect(s.careUntil == nil && s.replyWaiting)
    }

    @Test func inACareEpisodeTheAppsSnapshotKeepsNothing() {
        let now = at(2026, 12, 21, 9)
        let s = SurfaceSnapshot.make(mood: .happy, events: [CalendarEvent(title: "made-up", start: at(2026, 12, 21, 10))],
                                     reminders: [], done: [], careEpisode: true, showPreviews: true, replyWaiting: true, now: now)
        #expect(s.things.isEmpty && !s.showPreviews && !s.replyWaiting)
        #expect(s.careUntil == now.addingTimeInterval(SurfaceSnapshot.careHolds))
        #expect(SurfaceTimeline.entry(at: at(2026, 12, 21, 10), snapshot: s, quiet: quiet, calendar: cal, clock: .twelve).line == nil)
    }

    /// review-57 round 5: a refresh that only stamps a new time is the same snapshot (no write, no widget reload);
    /// any change they would see is not.
    @Test func aNewTimeStampAloneShowsTheSame() throws {
        func make(_ now: Date, title: String = "made-up", care: Bool = false) -> SurfaceSnapshot {
            SurfaceSnapshot.make(mood: .idle, events: [CalendarEvent(title: title, start: at(2026, 12, 21, 10))],
                                 reminders: [], done: [], careEpisode: care, showPreviews: false, replyWaiting: false, now: now)
        }
        let first = make(at(2026, 12, 21, 9)), later = make(at(2026, 12, 21, 9, 5))
        #expect(first.updatedAt != later.updatedAt && first.encoded() != later.encoded())
        #expect(first.showsTheSame(as: later))
        #expect(!first.showsTheSame(as: make(at(2026, 12, 21, 9, 5), title: "made-up two")))
        #expect(!first.showsTheSame(as: make(at(2026, 12, 21, 9, 5), care: true)))
        let store = try EverywhereFlagTests.source("Shared/SurfaceStore.swift")
        #expect(store.contains("stored.showsTheSame(as: snapshot)"), "the write guard compares the time stamp again")
        let showcase = try EverywhereFlagTests.source("Shared/SurfaceShowcase.swift")
        #expect(!showcase.contains(")!") && !showcase.contains("\")!"), "a force unwrap is back in the showcase")
    }

    @Test func standByBreathesAtNightOneEntryEachQuarterHour() {
        let built = SurfaceTimeline.build(now: at(2026, 12, 21, 22), snapshot: snap([]), quiet: quiet, calendar: cal,
                                          clock: .twelve, breathing: true)
        let night = built.entries.filter { $0.face == .quiet }
        #expect(night.count >= 4 * 8)  // 23:00-07:00 within the next 12 hours
        for (a, b) in zip(night, night.dropFirst()) where b.date.timeIntervalSince(a.date) == SurfaceTimeline.breathEvery {
            #expect(a.breathIn != b.breathIn)
        }
        let plain = SurfaceTimeline.build(now: at(2026, 12, 21, 22), snapshot: snap([]), quiet: quiet, calendar: cal, clock: .twelve)
        #expect(plain.entries.count < built.entries.count)
    }
}

@Suite("everywhere step 3: one Live Activity while she does something for them")
struct HerActivityTests {
    let now = at(2026, 12, 21, 10)

    @Test func theMostPressingThingShowsOneAtATime() {
        let doings = [HerDoing(kind: .mindDownload, progress: 0.42), HerDoing(kind: .timer, endsAt: at(2026, 12, 21, 10, 5)),
                      HerDoing(kind: .thinking, turnId: "t1")]
        guard case .start(let c) = HerActivityPlan.next(active: nil, doings: doings, countdownLive: false, flaggedTurns: [], now: now)
        else { Issue.record("no start"); return }
        #expect(c.kind == .thinking && c.face == .thinking && c.turnId == "t1")
        let after = HerActivityPlan.next(active: c, doings: Array(doings.prefix(2)), countdownLive: false, flaggedTurns: [], now: now)
        #expect(after == .update(HerActivityContent(HerDoing(kind: .timer, endsAt: at(2026, 12, 21, 10, 5)))))
    }

    @Test func itEndsOnItsOwnWhenTheThingEnds() {
        let timer = HerDoing(kind: .timer, endsAt: at(2026, 12, 21, 10, 5))
        let c = HerActivityContent(timer)
        #expect(HerActivityPlan.next(active: c, doings: [timer], countdownLive: false, flaggedTurns: [], now: at(2026, 12, 21, 10, 4)) == .nothing)
        #expect(HerActivityPlan.next(active: c, doings: [timer], countdownLive: false, flaggedTurns: [], now: at(2026, 12, 21, 10, 5))
                == .end(immediately: false))
        #expect(HerActivityPlan.next(active: c, doings: [], countdownLive: false, flaggedTurns: [], now: now) == .end(immediately: false))
        #expect(HerActivityPlan.next(active: nil, doings: [], countdownLive: false, flaggedTurns: [], now: now) == .nothing)
    }

    @Test func aLateFlagEndsTheActivityThatTurnStartedAtOnce() {
        let thinking = HerDoing(kind: .thinking, turnId: "t9")
        let c = HerActivityContent(thinking)
        // The flag comes after the turn's activity started (late): it ends at once, even while the turn still runs.
        #expect(HerActivityPlan.next(active: c, doings: [thinking], countdownLive: false, flaggedTurns: ["t9"], now: now)
                == .end(immediately: true))
        // And that turn never starts one again; another thing of theirs still may.
        #expect(HerActivityPlan.next(active: nil, doings: [thinking], countdownLive: false, flaggedTurns: ["t9"], now: now) == .nothing)
        let download = HerDoing(kind: .mindDownload, progress: 0.5)
        #expect(HerActivityPlan.next(active: nil, doings: [thinking, download], countdownLive: false, flaggedTurns: ["t9"], now: now)
                == .start(HerActivityContent(download)))
        // A flag on another turn leaves this one as it is.
        #expect(HerActivityPlan.next(active: c, doings: [thinking], countdownLive: false, flaggedTurns: ["t1"], now: now) == .nothing)
    }

    @Test func aFirmRemindersCountdownWinsAndHersEnds() {
        let c = HerActivityContent(HerDoing(kind: .mindDownload, progress: 0.1))
        #expect(HerActivityPlan.next(active: c, doings: [HerDoing(kind: .mindDownload, progress: 0.2)], countdownLive: true,
                                     flaggedTurns: [], now: now) == .end(immediately: false))
        #expect(HerActivityPlan.next(active: nil, doings: [HerDoing(kind: .timer, endsAt: at(2026, 12, 21, 11))], countdownLive: true,
                                     flaggedTurns: [], now: now) == .nothing)
    }

    @Test func theOrderIsTheDeclaredOneWithNoLookup() {
        #expect(HerDoingKind.allCases.map(\.rank) == Array(0..<HerDoingKind.allCases.count))
        #expect(HerDoingKind.allCases.sorted() == HerDoingKind.allCases)
        #expect(HerDoingKind.thinking < .needsYou && !(HerDoingKind.timer < .timer))
    }

    @Test func itsLinesCarryNoWordsOfTheirs() {
        #expect(HerActivityContent(HerDoing(kind: .mindDownload, progress: 0.426)).line == "Her mind: 42%")
        #expect(HerActivityContent(HerDoing(kind: .mindDownload, progress: 1.7)).progress == 1)
        #expect(HerActivityContent(HerDoing(kind: .working, count: 1)).line == "1 job running")
        #expect(HerActivityContent(HerDoing(kind: .working, count: 3)).line == "3 jobs running")
        #expect(HerActivityContent(HerDoing(kind: .needsYou, count: 2)).line == "2 wait for you")
        for kind in HerDoingKind.allCases {
            let line = HerActivityContent(HerDoing(kind: kind, progress: 0.5, count: 2)).line
            #expect(line.count <= 24, "\(kind): \(line)")
        }
    }
}

@Suite("everywhere step 4: her face, greeting and quick replies on the Watch")
struct EverywhereWatchTests {
    let cal = newYork()
    let quiet = QuietHours()  // 23:00-07:00

    func snap(care: Date? = nil, previews: Bool = false) -> SurfaceSnapshot {
        SurfaceSnapshot(mood: .idle,
                        things: [SurfaceThing(id: "e1", kind: .event, title: "Lunch with made-up Sam", at: at(2026, 12, 21, 12),
                                              ends: at(2026, 12, 21, 13))],
                        careUntil: care, showPreviews: previews, replyWaiting: false, updatedAt: at(2026, 12, 21, 6))
    }

    @Test func theSurfacePushRoundTripsAndTheNewestWins() throws {
        let push = SurfacePush(id: "p1", timestamp: 100, snapshot: snap(previews: true), alwaysOn: false)
        let wire = WCMessage.surfacePush(push).dictionary()
        #expect(wire["type"] as? String == "surface_push")
        guard case .surfacePush(let back)? = WCMessage(dictionary: wire) else { Issue.record("not a surface_push"); return }
        #expect(back.id == "p1" && back.timestamp == 100 && back.alwaysOn == false)
        #expect(back.snapshot?.things.first?.title == "Lunch with made-up Sam" && back.snapshot?.showPreviews == true)
        #expect(WCMessage.surfacePush(push).fitsInSendMessage())
        // nil: forget it (Delete All, or nothing to show); the switch defaults on when an older phone leaves it out
        let cleared = SurfacePush(id: "p2", timestamp: 101, snapshot: nil, alwaysOn: true)
        guard case .surfacePush(let none)? = WCMessage(dictionary: WCMessage.surfacePush(cleared).dictionary()) else {
            Issue.record("cleared push lost"); return
        }
        #expect(none.snapshot == nil && none.alwaysOn)
        #expect(SurfacePush(["id": "p3", "timestamp": 1.0])?.alwaysOn == SurfaceAlwaysOn.defaultOn)
        // broken: a snapshot that does not decode is dropped, not read as "forget it"
        #expect(WCMessage(dictionary: ["type": "surface_push", "id": "x", "timestamp": 1.0, "snapshot": Data("junk".utf8)]) == nil)
        #expect(WCMessage(dictionary: ["type": "surface_push", "id": "x"]) == nil)
        // newest wins; one from before the Watch's last Delete All is dropped
        #expect(push.isAccepted(storedAt: 99, wipedAt: nil))
        #expect(!push.isAccepted(storedAt: 101, wipedAt: nil))
        #expect(!push.isAccepted(storedAt: 0, wipedAt: 150))
    }

    @Test func theWristRaiseGreetsOncePerWakeByTheHourAndWhatsNext() {
        var greeting = WristGreeting()
        let morning = at(2026, 12, 21, 11, 40)
        #expect(greeting.greet(wake: "w1", snapshot: snap(), quiet: quiet, now: morning, calendar: cal, clock: .twelve)
                == "Good morning · 12pm · An event")
        // the same wake: nothing again
        #expect(greeting.greet(wake: "w1", snapshot: snap(), quiet: quiet, now: morning, calendar: cal, clock: .twelve) == nil)
        // previews on: their title
        #expect(greeting.greet(wake: "w2", snapshot: snap(previews: true), quiet: quiet, now: morning, calendar: cal, clock: .twelve)
                == "Good morning · 12pm · Lunch with made-up Sam")
        // later, nothing next: only the hello
        #expect(greeting.greet(wake: "w3", snapshot: snap(), quiet: quiet, now: at(2026, 12, 21, 18), calendar: cal, clock: .twelve)
                == "Good evening")
        // no snapshot (no App Group, nothing from the phone yet): the hello and nothing of their day
        #expect(greeting.greet(wake: "w4", snapshot: nil, quiet: quiet, now: at(2026, 12, 21, 14), calendar: cal, clock: .twelve)
                == "Good afternoon")
        // quiet hours: nothing
        #expect(greeting.greet(wake: "w5", snapshot: snap(), quiet: quiet, now: at(2026, 12, 21, 23, 30), calendar: cal, clock: .twelve) == nil)
        #expect(WristGreeting.hello(hour: 3) == "Hi")
    }

    @Test func inACareEpisodeTheWatchRaisesNothing() {
        var greeting = WristGreeting()
        let now = at(2026, 12, 21, 11, 40)
        // the phone's hold, in its snapshot
        #expect(greeting.greet(wake: "w1", snapshot: snap(care: at(2026, 12, 28, 11)), quiet: quiet, now: now, calendar: cal,
                               clock: .twelve) == nil)
        // the Watch's own reading, when the phone's snapshot is late
        #expect(greeting.greet(wake: "w2", snapshot: snap(), quiet: quiet, now: now, calendar: cal, clock: .twelve, careHere: true) == nil)
        // and its face: no next thing, no relevance in the Smart Stack
        let entry = SurfaceTimeline.entry(at: now, snapshot: snap(care: at(2026, 12, 28, 11), previews: true), quiet: quiet,
                                          calendar: cal, clock: .twelve)
        #expect(entry.line == nil && entry.short == nil && entry.relevance == 0)
        #expect(SurfaceAlwaysOn.show(on: true, entry: entry) == .face(.idle, next: nil))
    }

    @Test func theAlwaysOnSwitchIsTheirs() {
        let now = at(2026, 12, 21, 11, 40)
        let entry = SurfaceTimeline.entry(at: now, snapshot: snap(previews: true), quiet: quiet, calendar: cal, clock: .twelve)
        // on: dimmed face and the short next thing, never their words
        #expect(SurfaceAlwaysOn.show(on: true, entry: entry) == .face(.waitingForYou, next: "Next 12pm"))
        #expect(SurfaceAlwaysOn.show(on: false, entry: entry) == .nameOnly)
        let standIn = SurfaceTimeline.entry(at: now, snapshot: nil, quiet: quiet, calendar: cal, clock: .twelve)
        #expect(SurfaceAlwaysOn.show(on: true, entry: standIn) == .nameOnly)
        #expect(SurfaceAlwaysOn.defaultOn)
    }

    @Test func theSmartStackRaisesHerWhenSomethingIsNearOrWaits() {
        let pills = SurfaceThing(id: "r1", kind: .reminder, title: "made-up pills", at: at(2026, 12, 21, 15))
        let habit = SurfaceThing(id: "h1", kind: .habit, title: "made-up walk", at: at(2026, 12, 21, 17))
        let s = SurfaceSnapshot(mood: .idle, things: [pills, habit], replyWaiting: false, updatedAt: at(2026, 12, 21, 6))
        func relevance(_ d: Date, _ s: SurfaceSnapshot) -> Double {
            SurfaceTimeline.entry(at: d, snapshot: s, quiet: quiet, calendar: cal, clock: .twelve).relevance
        }
        #expect(relevance(at(2026, 12, 21, 14, 35), s) == 1)  // a reminder within 30 min
        #expect(relevance(at(2026, 12, 21, 15, 10), s) == 1)  // due, not done
        #expect(relevance(at(2026, 12, 21, 16, 40), s) == 1)  // a habit check-in near
        #expect(relevance(at(2026, 12, 21, 10), s) < 0.5)
        var waiting = s
        waiting.replyWaiting = true
        #expect(relevance(at(2026, 12, 21, 10), waiting) == 0.8)  // a reply waiting
    }

    @Test func theQuickRepliesAreYesLaterDone() {
        #expect(WatchQuickReply.allCases.map(\.title) == ["Yes", "Later", "Done"])
        #expect(WatchQuickReply.offered(for: .reminder) == [.done, .later])
        #expect(WatchQuickReply.offered(for: .habit) == [.done, .later])
        #expect(WatchQuickReply.offered(for: nil) == [.yes, .later])
        for reply in WatchQuickReply.allCases { #expect(WatchQuickReply(identifier: reply.identifier) == reply) }
        #expect(WatchQuickReply(identifier: "amika.first.reply") == nil)
        #expect(WatchQuickReply.category != WatchQuickReply.reminderCategory && WatchQuickReply.laterBy == 3600)
    }

    @Test func deleteAllClearsTheWatchCopies() {
        let gone = Set(DeleteAll.keysToRemove(from: [SurfaceSnapshot.key, SurfaceAlwaysOn.key, SurfaceAlwaysOn.pushedAtKey, "unrelated.key"]))
        #expect(gone.contains(SurfaceSnapshot.key) && gone.contains(SurfaceAlwaysOn.pushedAtKey))
    }
}

@Suite("everywhere step 5: her Home body is never frozen, and spends fewer frames when only her breath moves")
struct AlivePaceTests {
    let awake = AliveConditions()

    @Test func stillSheDrawsAtTwentyMovingAtSixty() {
        #expect(AlivePace.bodyInterval(state: .idle, speaking: false, conditions: awake, moving: false) == 1.0 / 20)
        #expect(AlivePace.bodyInterval(state: .idle, speaking: false, conditions: awake, moving: true) == 1.0 / 60)
        #expect(AlivePace.bodyInterval(state: .idle, speaking: true, conditions: awake, moving: false) == 1.0 / 60)
        #expect(AlivePace.bodyInterval(state: .talking, speaking: false, conditions: awake, moving: false) == 1.0 / 60)
        #expect(AlivePace.framesPerSecond(AlivePace.stillInterval) == 20)
    }

    @Test func awakeSheIsNeverFrozen() {
        for state in PetState.allCases where state != .sleeping {
            #expect(AlivePace.bodyInterval(state: state, speaking: false, conditions: awake, moving: false) != nil, "\(state)")
        }
    }

    @Test func thePausesTheBodyHadStay() {
        // Always On, asleep: no frames; Reduce Motion and Low Power: as before.
        #expect(AlivePace.bodyInterval(state: .idle, speaking: false, conditions: AliveConditions(luminanceReduced: true), moving: true) == nil)
        #expect(AlivePace.bodyInterval(state: .sleeping, speaking: false, conditions: awake, moving: false) == nil)
        #expect(AlivePace.bodyInterval(state: .idle, speaking: false, conditions: AliveConditions(reduceMotion: true), moving: false)
                == AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions(reduceMotion: true)))
        #expect(AlivePace.bodyInterval(state: .idle, speaking: false, conditions: AliveConditions(lowPower: true), moving: false)
                == AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions(lowPower: true)))
    }

    @Test func aGestureOrAnEmotionChangeCountsAsMoving() {
        let start = 1_000_000.0
        var director = AliveDirector(start: start)
        // settled idle, a few seconds in: only breath, sway and blinks (or an idle fidget she chose)
        let idle = director.frame(at: start + 3, state: .idle, speech: nil, conditions: awake)
        #expect(AlivePace.moving(idle) == (idle.body.fidget != nil || idle.body.clip != nil || idle.fromState != nil))
        // an emotion change cross-fades: moving
        let changing = director.frame(at: start + 3.05, state: .happy, speech: nil, conditions: awake)
        #expect(changing.fromState == nil || AlivePace.moving(changing))
        var talking = idle
        talking.state = .talking
        #expect(AlivePace.moving(talking))
    }
}

/// review-57's three MUSTs: a flag, in time or late (D-67002's one path), reaches every surface at once.
@Suite("everywhere review-57: a flag, late or not, reaches the widgets, the Live Activity and the Watch at once")
struct EverywhereFlagTests {
    let now = at(2026, 12, 21, 10)

    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static func source(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "func \(function)("))
        let rest = source[start.lowerBound...]
        let end = rest.dropFirst().range(of: "\n    }\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    // M1: the widgets and the Watch face are written again on every reading of the screen and after a late flag's undo.

    @Test func everyReadingOfTheirWordsWritesTheSurfacesAgain() throws {
        let relay = try Self.source("AmikaPhone/Interaction/HeartRelay.swift")
        for function in ["turnRead", "screened"] {
            let body = try Self.body(of: function, in: relay)
            #expect(body.contains("PhoneSurfaces.refresh()"), "\(function) leaves the widgets and the Watch face as they were")
        }
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let late = try Self.body(of: "flaggedLate", in: model)
        let undo = try #require(late.range(of: "PhoneHands.shared.undo(turn: id)"))
        let refresh = try #require(late.range(of: "await PhoneSurfaces.refresh()"), "a late flag's undo leaves the surfaces")
        #expect(undo.upperBound <= refresh.lowerBound, "the surfaces are written after the undo, without what it took back")
    }

    @Test func aCareEpisodeEmptiesTheSnapshotTheRefreshWrites() {
        let reminder = HandsBooking(id: "r1", kind: .reminder, fireAt: at(2026, 12, 21, 15).timeIntervalSince1970,
                                    text: "Lunch with made-up Sam")
        let calm = SurfaceSnapshot.make(mood: .idle, events: [], reminders: [reminder], done: [], careEpisode: false,
                                        showPreviews: true, replyWaiting: false, now: now)
        let care = SurfaceSnapshot.make(mood: .idle, events: [], reminders: [reminder], done: [], careEpisode: true,
                                        showPreviews: true, replyWaiting: false, now: now)
        #expect(!calm.things.isEmpty)
        #expect(care.things.isEmpty)
    }

    // M2: a timer or a place watch carries the turn that booked it, so a late flag on that turn ends it at once.

    @Test func aTimerBookedByALateFlaggedTurnEndsAtOnce() {
        let ring = at(2026, 12, 21, 10, 20).timeIntervalSince1970
        let doing = HerActivitySources.timer([(fireAt: ring, turnId: "t7")], now: now)
        #expect(doing?.turnId == "t7")
        let shown = HerActivityContent(doing!)
        // The undo took the timer back (no doings left) and flagged its turn first: no lingering countdown.
        #expect(HerActivityPlan.next(active: shown, doings: [], countdownLive: false, flaggedTurns: ["t7"], now: now)
                == .end(immediately: true))
        // The soonest live timer is the one shown; rung ones are left out.
        let two = HerActivitySources.timer([(fireAt: ring, turnId: "t7"), (fireAt: at(2026, 12, 21, 10, 5).timeIntervalSince1970, turnId: "t8"),
                                            (fireAt: at(2026, 12, 21, 9).timeIntervalSince1970, turnId: "t0")], now: now)
        #expect(two?.turnId == "t8" && two?.endsAt == at(2026, 12, 21, 10, 5))
        #expect(HerActivitySources.timer([(fireAt: at(2026, 12, 21, 9).timeIntervalSince1970, turnId: "t0")], now: now) == nil)
    }

    @Test func aPlaceWatchOfOneTurnCarriesItAndALateFlagEndsItAtOnce() {
        let one = HerActivitySources.placeArmed(turnIds: ["t3"])
        #expect(one?.turnId == "t3")
        #expect(HerActivityPlan.next(active: HerActivityContent(one!), doings: [], countdownLive: false, flaggedTurns: ["t3"], now: now)
                == .end(immediately: true))
        #expect(HerActivitySources.placeArmed(turnIds: ["t3", "t3"])?.turnId == "t3")
        // Watches of two turns: the activity is no one turn's; a flag on one takes that watch back and the other stays.
        #expect(HerActivitySources.placeArmed(turnIds: ["t3", "t4"]) == HerDoing(kind: .placeArmed))
        #expect(HerActivitySources.placeArmed(turnIds: []) == nil)
    }

    @Test func theAppReadsItsSourcesThroughThemAndKnowsTheLateFlags() throws {
        let activity = try Self.source("AmikaPhone/Services/PhoneHerActivity.swift")
        let sources = try Self.body(of: "sourcesChanged", in: activity)
        #expect(sources.contains("HerActivitySources.timer("))
        #expect(sources.contains("HerActivitySources.placeArmed("))
        let move = try Self.body(of: "move", in: activity)
        #expect(move.contains("PhoneHands.shared.flaggedTurns"), "the plan does not hear of a late flag's turns")
    }

    // M3 and SHOULD 1: the Watch's care is a late flag's too; while it is here no greeting covers Home and the dimmed
    // screen keeps Home (its helplines) in place of her face.

    @Test func whileCareIsHereTheDimmedWatchKeepsHome() {
        #expect(SurfaceAlwaysOn.coversHome(dimmed: true, care: false))
        #expect(!SurfaceAlwaysOn.coversHome(dimmed: true, care: true))
        #expect(!SurfaceAlwaysOn.coversHome(dimmed: false, care: false))
    }

    @Test func theWatchReadsCareFromALateFlagToo() throws {
        let app = try Self.source("AmikaWatch/AmikaWatchApp.swift")
        let line = try #require(app.split(separator: "\n").first { $0.contains(".watchEverywhere(careHere:") })
        #expect(line.contains("model.careHere"), "the greeting and the dimmed screen miss a late flag's care")
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("var homeCare: CareNotice? { lastCare ?? lateCare ?? IdeaStore.shared.care }"))
        #expect(model.contains("var careHere: Bool { homeCare != nil || ErrandStore.shared.careNotice != nil }"))
        let everywhere = try Self.source("AmikaWatch/Services/WatchEverywhere.swift")
        #expect(everywhere.contains("SurfaceAlwaysOn.coversHome(dimmed: dimmed, care: careHere())"))
    }

    /// review-57 round 5: whatever a crisis card on the Watch reads is care for the greeting and the dimmed screen.
    /// Every `CrisisCard.forReply(<source>,` in the view model names a source careHere (or homeCare under it) reads.
    @Test func everyCrisisCardSourceIsCareForTheWrist() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let lines = model.split(separator: "\n").map(String.init)
        let careHere = try #require(lines.first { $0.contains("var careHere: Bool {") })
        let homeCare = try #require(lines.first { $0.contains("var homeCare: CareNotice? {") })
        let covered = careHere + homeCare
        let sources = lines.compactMap { line -> String? in
            guard let r = line.range(of: "CrisisCard.forReply(") else { return nil }
            let rest = line[r.upperBound...]
            return rest.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
        }
        #expect(sources.count >= 2, "the view model's crisis cards were not found")
        for source in sources {
            let parts = source.components(separatedBy: "??").map { $0.trimmingCharacters(in: .whitespaces) }
            for part in parts {
                #expect(covered.contains(part), "\(part) shows a crisis card but is not care for the wrist")
            }
        }
        for part in ["lastCare", "lateCare", "IdeaStore.shared.care", "ErrandStore.shared.careNotice"] {
            #expect(covered.contains(part), "\(part) is missing from careHere")
        }
    }
}
