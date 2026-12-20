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
