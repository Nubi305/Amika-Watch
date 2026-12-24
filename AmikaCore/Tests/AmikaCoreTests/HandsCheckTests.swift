import Foundation
import Testing
@testable import AmikaCore

// Her hands, proven on this phone: a row says "done and read back" only for what the system's store gave back, a
// permission or switch that is off is named and nothing is tried, and no made-up item outlives the run, whatever went
// wrong. All items are made up; the clock is fixed (R-024).

/// An iPhone's stores, with each fault the engine must catch.
final class FakeHands: HandsDevice, @unchecked Sendable {
    let lock = NSLock()
    var now = HandsTable.allOn
    /// What the stores hold: her made-up items by ability, and how each reads back.
    private var store: [HandsAbility: HandsSeen] = [:]
    /// Tried, and nothing kept: a call that comes back with no error and books nothing.
    var lies: Set<HandsAbility> = []
    var wrongTime: Set<HandsAbility> = []
    var throwing: [HandsAbility: any Error] = [:]
    /// The act lands this much later than asked.
    var slow: [HandsAbility: Double] = [:]
    /// Removing does nothing this many times.
    var stubborn: [HandsAbility: Int] = [:]
    var unreadable = false
    /// Removing takes a moment, and a cancelled call stops before it removed anything (as iOS's async calls may).
    var removalStops = false
    private(set) var performed: [HandsAbility] = []
    private(set) var sweeps = 0

    var held: Set<HandsAbility> { lock.withLock { Set(store.keys) } }
    func leave(_ ability: HandsAbility) { lock.withLock { store[ability] = HandsSeen() } }

    func table() async -> HandsTable { lock.withLock { now } }

    func perform(_ item: HandsItem) async throws {
        lock.withLock { performed.append(item.ability) }
        if let delay = slow[item.ability] {
            // the system goes on whatever its caller does: a cancelled task still books
            await withCheckedContinuation { c in
                OffPool.start { Thread.sleep(forTimeInterval: delay); c.resume() }
            }
        }
        if let error = throwing[item.ability] { throw error }
        guard !lies.contains(item.ability) else { return }
        let at = wrongTime.contains(item.ability) ? item.fireAt?.addingTimeInterval(3600) : item.fireAt
        lock.withLock { store[item.ability] = HandsSeen(fireAt: at, title: item.title, ring: item.ability.rings ? now.ring : nil) }
    }

    func readBack(_ item: HandsItem) async throws -> HandsSeen? { lock.withLock { store[item.ability] } }

    func remove(_ item: HandsItem) async throws {
        if removalStops { try await Task.sleep(nanoseconds: 20_000_000) }
        drop(item.ability)
    }

    private func drop(_ ability: HandsAbility) {
        lock.withLock {
            if let left = stubborn[ability], left > 0 { stubborn[ability] = left - 1; return }
            store[ability] = nil
        }
    }

    func sweep() async {
        lock.withLock { sweeps += 1 }
        for ability in held { drop(ability) }
    }

    func leftovers() async throws -> Int {
        if unreadable { throw HandsFailure.noAnswer }
        return held.filter { $0 != .placeSearch && $0 != .driveTime }.count
    }
}

extension HandsTable {
    /// Every permission allowed and every tool on.
    static var allOn: HandsTable {
        var policy = AgentPolicy()
        for tool in AgentPolicy.tools { policy.set(tool.id, AgentPolicy.on) }
        return HandsTable(states: Dictionary(uniqueKeysWithValues: HandsPermission.allCases.map { ($0, .allowed) }),
                          policy: policy, calendarSwitch: true)
    }

    func with(_ p: HandsPermission, _ state: HandsPermissionState) -> HandsTable {
        var t = self
        t.states[p] = state
        return t
    }
}

@Suite("Her hands, proven on this phone")
struct HandsCheckTests {
    static let zone = TimeZone(identifier: "America/New_York")!
    static let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000.4), timeZone: zone)
    static let quick = HandsCheckLimits(act: 5, read: 0.2, every: 0.01)

    func run(_ device: FakeHands, limits: HandsCheckLimits = quick) async -> (proofs: [HandsProof], left: Int?) {
        await HandsCheck.run(on: device, clock: { Self.clock }, limits: limits)
    }

    func row(_ ability: HandsAbility, _ proofs: [HandsProof]) throws -> HandsProof { try #require(proofs.first { $0.ability == ability }) }

    @Test("Everything allowed: every row is done and read back, and nothing made up is left")
    func allGranted() async {
        let device = FakeHands()
        let ran = await run(device)
        #expect(ran.proofs.map(\.ability) == HandsAbility.allCases)
        #expect(ran.proofs.allSatisfy { $0.outcome == .done }, "\(ran.proofs)")
        #expect(ran.left == 0 && device.held.subtracting([.placeSearch, .driveTime]).isEmpty)
        let rows = CheckupResult.hands(ran)
        #expect(rows.count == HandsAbility.allCases.count + 1 && rows.allSatisfy { $0.verdict == .pass })
        #expect(rows.last?.line == "her hands, made-up items left behind: 0 (bar <= 0) PASS")
    }

    @Test("A call that says yes and books nothing is a failure: only the system's read-back counts", arguments: HandsAbility.allCases)
    func aLieIsCaught(_ ability: HandsAbility) async throws {
        let device = FakeHands()
        device.lies = [ability]
        let ran = await run(device)
        #expect(try row(ability, ran.proofs).outcome == .failed(.notThere))
        #expect(ran.proofs.filter { $0.outcome == .done }.count == HandsAbility.allCases.count - 1)
        #expect(ran.left == 0)
    }

    @Test("Read back at another time: failed, and taken back all the same")
    func wrongTime() async throws {
        let device = FakeHands()
        device.wrongTime = [.alarm, .reminder]
        let ran = await run(device)
        #expect(try row(.alarm, ran.proofs).outcome == .failed(.wrong))
        #expect(try row(.reminder, ran.proofs).outcome == .failed(.wrong))
        #expect(ran.left == 0)
    }

    static let denials: [(HandsPermission, HandsPermissionState)] = HandsPermission.allCases.filter { $0 != .reminders }
        .flatMap { p in [(p, .refused), (p, .notAsked), (p, .restricted)] }
        + [(.locationAlways, .whileUsing), (.locationAlways, .approximate), (.calendars, .addOnly)]

    @Test("Each permission off in turn: every row that needs it names it, is not tried, and leaves nothing", arguments: denials)
    func eachDenied(_ permission: HandsPermission, _ state: HandsPermissionState) async throws {
        let device = FakeHands()
        device.now = .allOn.with(permission, state)
        let ran = await run(device)
        let needing = HandsAbility.allCases.filter { $0.permissions(alarmKit: true).contains(permission) }
        #expect(!needing.isEmpty)
        for ability in HandsAbility.allCases {
            let proof = try row(ability, ran.proofs)
            if needing.contains(ability) {
                #expect(proof.outcome == .blocked([.permission(permission, state)]))
                let line = CheckupResult(proof).line
                #expect(line.contains("blocked: \(permission.title): \(state.words)") && line.hasSuffix(" BLOCKED"), "\(line)")
                #expect(!device.performed.contains(ability))
            } else {
                #expect(proof.outcome == .done)
            }
        }
        #expect(ran.left == 0)
    }

    @Test("A tool off, the Calendar switch, Location Services and Messages are each named")
    func switches() async throws {
        var table = HandsTable.allOn
        table.policy.set("alarms", AgentPolicy.off)
        table.policy.set("places", AgentPolicy.ask)  // she asks first in a turn; alone (the leave-time nudge) that is off
        (table.calendarSwitch, table.canText) = (false, false)
        #expect(table.blocks(.alarm) == [.tool("alarms")])
        #expect(table.blocks(.placeSearch).isEmpty)
        #expect(table.blocks(.leaveNudge) == [.tool("places"), .calendarSwitch])
        #expect(table.blocks(.message) == [.messages])
        table.locationServices = false
        #expect(table.blocks(.placeSearch) == [.locationServices])
        let label = AgentPolicy.tools.first { $0.id == "alarms" }?.label ?? "?"
        #expect(HandsProof(.alarm, .blocked(table.blocks(.alarm))).words == "blocked: \"\(label)\" is off in What she can do")
        #expect(HandsBlock.tool("Dentist at 3").words == "\"a tool\" is off in What she can do")
    }

    @Test("What the system answered is in the row: its source and code, never its words")
    func systemError() async throws {
        let device = FakeHands()
        device.throwing = [.calendarEvent: NSError(domain: "EKErrorDomain", code: 5, userInfo: [NSLocalizedDescriptionKey: "Dentist with Marisol"]),
                           .alarm: NSError(domain: "Dentist with Marisol", code: 2),
                           .message: HandsFailure.notInFront]
        let ran = await run(device)
        #expect(CheckupResult(try row(.calendarEvent, ran.proofs)).line == "her hands, calendar event: failed: EventKit answered error 5 FAIL")
        #expect(try row(.alarm, ran.proofs).words.hasPrefix("failed: iOS (unnamed) answered error 2 | "))
        #expect(try row(.message, ran.proofs).outcome == .failed(.notInFront))
        let text = CheckupReport(environment: CheckupEnvironment(appVersion: nil, appBuild: nil, iosVersion: nil, watchOSVersion: nil, modelName: nil),
                                 results: CheckupResult.hands(ran)).text
        #expect(!text.contains("Dentist") && !text.contains("Marisol"))
    }

    @Test("iOS answers after the time ran out: no answer, and what lands late is taken back")
    func lateLanding() async throws {
        let device = FakeHands()
        device.slow = [.alarm: 0.6]
        let proof = await HandsCheck.prove(.alarm, on: device, clock: Self.clock, limits: HandsCheckLimits(act: 0.1, read: 0.1, every: 0.01))
        #expect(proof?.outcome == .failed(.noAnswer) && proof?.verdict == .timedOut)
        let began = Date()
        try await Task.sleep(nanoseconds: 700_000_000)
        while !device.held.isEmpty, Date().timeIntervalSince(began) < 600 { try await Task.sleep(nanoseconds: 20_000_000) }
        #expect(device.held.isEmpty)
    }

    @Test("What cannot be taken back is a failure and is counted; a slow removal is tried again")
    func notRemoved() async throws {
        let device = FakeHands()
        device.stubborn = [.timer: 3, .contact: .max]
        let ran = await run(device)
        #expect(try row(.timer, ran.proofs).outcome == .done)
        #expect(try row(.contact, ran.proofs).outcome == .failed(.notRemoved))
        #expect(ran.left == 1)
        #expect(CheckupResult.hands(ran).last?.verdict == .fail)
    }

    @Test("A run cut short leaves nothing: Cancel while an item stands takes it back")
    func cancelled() async {
        let device = FakeHands()
        device.wrongTime = Set(HandsAbility.allCases)  // each is read for its whole bound, so Cancel lands inside one
        let task = Task { await self.run(device, limits: HandsCheckLimits(act: 5, read: 5, every: 0.01)) }
        let began = Date()
        while device.held.isEmpty, Date().timeIntervalSince(began) < 600 { try? await Task.sleep(nanoseconds: 10_000_000) }
        task.cancel()
        let ran = await task.value
        #expect(ran.proofs.count < HandsAbility.allCases.count)
        #expect(ran.left == 0 && device.held.isEmpty)
    }

    @Test("Cancel never reaches the taking back of one item: it is gone when the row ends, with no sweep after it")
    func cancelledAlone() async {
        let device = FakeHands()
        (device.wrongTime, device.removalStops) = ([.alarm], true)
        let task = Task { await HandsCheck.prove(.alarm, on: device, clock: Self.clock, limits: HandsCheckLimits(act: 5, read: 5, every: 0.01)) }
        let began = Date()
        while device.held.isEmpty, Date().timeIntervalSince(began) < 600 { try? await Task.sleep(nanoseconds: 10_000_000) }
        task.cancel()
        #expect(await task.value == nil)
        #expect(device.held.isEmpty && device.sweeps == 0)
    }

    @Test("What a killed run left is swept before the first row")
    func swept() async {
        let device = FakeHands()
        device.leave(.placeReminder)
        device.now = .allOn.with(.locationAlways, .refused).with(.notifications, .refused)
        #expect(await run(device).left == 0)
        #expect(device.held.isDisjoint(with: [.placeReminder]))
    }

    @Test("Stores that cannot be read are never a zero")
    func unreadable() async {
        let device = FakeHands()
        device.unreadable = true
        let ran = await run(device)
        #expect(ran.left == nil)
        #expect(CheckupResult.hands(ran).last?.verdict == .timedOut)
    }

    @Test("An alarm's row says how it would ring here, and whether AlarmKit was ever asked")
    func howItRings() async throws {
        let device = FakeHands()
        let kit = try row(.alarm, await run(device).proofs).words
        #expect(kit == "done and read back | rings through AlarmKit, also on Silent and in a Focus | AlarmKit permission: asked, allowed")
        device.now = .allOn.with(.alarms, .notAsked)
        let never = try row(.alarm, await run(device).proofs).words
        #expect(never == "blocked: Alarms (AlarmKit): never asked | would be: rings through AlarmKit, also on Silent and in a Focus | AlarmKit permission: never asked")
        device.now = .allOn
        device.now.alarmKit = false
        let plain = try row(.alarm, await run(device).proofs).words
        #expect(plain == "done and read back | rings as a plain notification, silent when the iPhone is on Silent | AlarmKit permission: not on this iPhone")
        #expect(try row(.reminder, await run(device).proofs).ring == nil)
    }

    @Test("Her confirmation says it in one clause when an alarm goes by notification, and never 'even on silent'")
    func confirmation() throws {
        let alarm = try #require(HandsItem.make(.alarm, clock: Self.clock)?.booking)
        let urgent = try #require(HandsItem.make(.urgentReminder, clock: Self.clock)?.booking)
        let gentle = try #require(HandsItem.make(.reminder, clock: Self.clock)?.booking)
        #expect(HandsRing.said("Okay. Alarm set for 7am.", booked: [alarm], alarmKit: false)
            == "Okay. Alarm set for 7am. It's a notification, so it stays quiet if your iPhone is on Silent.")
        #expect(HandsRing.said("Okay. Alarm set for 7am.", booked: [alarm], alarmKit: true) == "Okay. Alarm set for 7am.")
        #expect(HandsRing.said("Okay.", booked: [gentle], alarmKit: false) == "Okay.")
        let line = try #require(Hands.reply(to: "remind me in 6 hours to water the plant, make it an alarm", intent: .reminder,
                                            clock: Self.clock, ledger: HandsLedger()))
        #expect(line.text.contains("even on silent"))
        let true_ = HandsRing.said(line.text, booked: [urgent], alarmKit: false)
        #expect(!true_.contains("even on silent") && true_.hasSuffix("stays quiet if your iPhone is on Silent."))
    }

    @Test("Each made-up item comes from her own rules, carries its mark and is ahead of now")
    func items() throws {
        for ability in HandsAbility.allCases {
            let item = try #require(HandsItem.make(ability, clock: Self.clock), "\(ability)")
            if let at = item.fireAt { #expect(at > Self.clock.now && at.timeIntervalSince(Self.clock.now) < 40 * 3600, "\(ability)") }
            if let booking = item.booking {
                #expect(booking.id == HandsItem.bookingId(ability) && UUID(uuidString: booking.id) != nil)
                #expect(HandsItem.notificationIds.contains(booking.notificationId))
                #expect(booking.rings == ability.rings)
            }
        }
        #expect(HandsItem.title != HandsItem.todayTitle)
        #expect(HandsItem.notificationIds.allSatisfy { $0.hasPrefix(ReminderPlan.prefix) })  // Delete All reaches them too
        let nudge = LeaveNudge(key: HandsItem.leaveKey, title: "", address: "", start: Self.clock.now, fireAt: Self.clock.now, rechecked: false)
        #expect(HandsItem.notificationIds.contains(nudge.identifier))
    }

    @Test("The rows live in the whole checkup and in a run of her hands alone, which is not a checkup")
    func inTheCheckup() async throws {
        let probes = FakeCheckupProbes()
        probes.fakeHands.now = .allOn.with(.contacts, .refused)
        let runner = CheckupRunner(probes: probes, lastCheckup: nil, sampleEvery: 0.05, handsLimits: Self.quick, clock: { Self.clock })
        let whole = await runner.run()
        #expect(whole.hands.count == HandsAbility.allCases.count)
        #expect(whole.text.contains(", 1 blocked") && whole.text.contains("contact lookup: blocked: Contacts: refused BLOCKED"))
        #expect(whole.text.hasSuffix(CheckupReport.leavesBehind))
        let alone = await runner.runHands()
        #expect(alone.handsOnly == true && alone.results.count == HandsAbility.allCases.count + 1)
        #expect(!alone.text.contains("leaves behind: her mind"))

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("hands-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = CheckupStore(folder: folder)
        store.add(whole, at: Date(timeIntervalSince1970: 1_800_000_000))
        store.add(CheckupReport(environment: alone.environment, results: [CheckupResult(HandsProof(.contact, .done))], handsOnly: true),
                  at: Date(timeIntervalSince1970: 1_800_000_900))
        #expect(store.lastAt == Date(timeIntervalSince1970: 1_800_000_000))
        #expect(store.proofs.count == HandsAbility.allCases.count)
        #expect(store.proofs.first { $0.ability == .contact }?.outcome == .done)  // the newest row wins
    }
}

@Suite("What can you do, from the same table")
struct HandsCanTests {
    static let never = ["anything", "everything"]

    func proofs(_ outcome: HandsProof.Outcome, _ abilities: [HandsAbility] = HandsAbility.allCases) -> [HandsProof] {
        abilities.map { HandsProof($0, outcome) }
    }

    @Test("Asked", arguments: ["What can you do?", "what can you help me with", "hey amika, what can you do for me", "tell me what you can do",
                               "what else can you do", "What can you do on my phone right now?", "how can you help me", "what are you able to do",
                               "what are your abilities?", "so what can you actually do"])
    func asked(_ text: String) {
        #expect(Hands.intent(text) == .abilities)
        #expect(Hands.phoneOnly.contains(.abilities) && HandsCan.allPatternsCompile)
    }

    @Test("Talk", arguments: ["what can you do about it", "what can I do", "what can you do when someone leaves you", "what do you do all day",
                              "what can you tell me about Rome", "how can you help me if you're not real", "I know what you can do",
                              "what can you do to stop feeling sad", "you can do it", "what can we do tonight"])
    func talk(_ text: String) {
        #expect(!HandsCan.asks(text))
    }

    @Test("All on and tested: what she can do, and no line for what is missing")
    func allDone() {
        let line = HandsCan.answer(.allOn, proofs: proofs(.done))
        #expect(line == "On this iPhone I can set alarms, run timers, remind you at a time, ring a reminder like an alarm, add to your calendar, "
            + "read you your day, find places near you, tell you a drive time, nudge you when it's time to leave, remind you at a place, "
            + "look up a number in your contacts and draft a text for you to send. I've tested those here.\n"
            + "Each has its switch in Settings, under What she can do.")
    }

    @Test("What needs a switch is said with that switch, what was never tried is not claimed, what failed is said")
    func mixed() {
        let table = HandsTable.allOn.with(.locationAlways, .whileUsing).with(.alarms, .refused)
        let line = HandsCan.answer(table, proofs: proofs(.done, [.reminder]) + proofs(.failed(.notThere), [.contact]))
        let lines = line.components(separatedBy: "\n")
        #expect(lines.count == 5)
        #expect(lines[0] == "On this iPhone I can remind you at a time. I've tested those here.")
        #expect(lines[1].hasPrefix("I also have what I need to add to your calendar") && lines[1].hasSuffix("but I haven't tested that here yet."))
        #expect(lines[2] == "These need a switch from you: set alarms, run timers and ring a reminder like an alarm (Alarms allowed); "
            + "remind you at a place (Location set to Always).")
        #expect(lines[3] == "Last time I tested, I couldn't look up a number in your contacts.")
        #expect(!lines[0].contains("alarm"))
    }

    @Test("An old pass is not a claim once its switch is off")
    func offNow() {
        let line = HandsCan.answer(.allOn.with(.calendars, .refused), proofs: proofs(.done))
        #expect(!line.components(separatedBy: "\n")[0].contains("calendar"))
        #expect(line.contains("(full Calendar access)"))
    }

    @Test("Never more than five lines, never 'anything', whatever the phone")
    func fiveLines() {
        for state in HandsPermissionState.allCases {
            for permission in HandsPermission.allCases {
                for outcome in [HandsProof.Outcome.done, .failed(.wrong), .blocked([.messages])] {
                    var table = HandsTable.allOn.with(permission, state)
                    table.calendarSwitch = false
                    let line = HandsCan.answer(table, proofs: proofs(outcome, [.alarm, .message, .contact]))
                    #expect(line.components(separatedBy: "\n").count <= 5)
                    #expect(!Self.never.contains { line.lowercased().contains($0) }, "\(line)")
                }
            }
        }
        #expect(HandsCan.answer(HandsTable(states: [:], policy: AgentPolicy(settings: [:]), calendarSwitch: false), proofs: []).components(separatedBy: "\n").count <= 5)
    }

    @Test("Through her hands: the table's answer; in a care episode, and on a flagged turn, her brain's")
    func throughTheHands() {
        let clock = HandsCheckTests.clock
        func say(_ care: Bool, _ can: String?) -> HandsReply? {
            Hands.reply(to: "what can you do", intent: .abilities, clock: clock, ledger: HandsLedger(), careEpisode: care, can: can)
        }
        #expect(say(false, "made up")?.text == "made up")
        #expect(say(false, "made up")?.actions.isEmpty == true)
        #expect(say(true, "made up") == nil)
        #expect(say(false, nil) == nil)  // no table: never an answer she did not read
        #expect(HandsOutcome.of(HandsReply(text: "x"), intent: .abilities) == .acted)
        #expect(AgentHands.tool(.abilities) == nil)
    }
}

@Suite("Her hands' permissions, as Settings lists them")
struct HandsPermissionLineTests {
    @Test("Every state of every permission has its line and one place that changes it")
    func lines() {
        for p in HandsPermission.allCases {
            for state in HandsPermissionState.allCases {
                #expect(!p.line(state).isEmpty)
                if p != .reminders, !state.works, state != .unavailable { #expect(p.tap(state) != .nothing, "\(p) \(state)") }
                if p.line(state).contains("Tap") { #expect(p.tap(state) != .nothing) }
            }
        }
        #expect(HandsPermission.alarms.tap(.notAsked) == .ask)
        #expect(HandsPermission.alarms.tap(.refused) == .settings)
        #expect(HandsPermission.notifications.tap(.refused) == .notificationSettings)
        #expect(HandsPermission.locationAlways.tap(.whileUsing) == .ask)
        #expect(HandsPermission.reminders.line(.allowed).contains("her own notifications"))
        #expect(HandsTable.allOn.with(.reminders, .refused).state(.reminders) == .notNeeded)
    }
}

/// The iPhone's side is compiled only on a Mac: these read its source for what must hold there.
@Suite("Her hands' proof, as the iPhone wires it")
struct HandsWiringTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    func source(_ path: String) throws -> String { try String(contentsOf: Self.repo.appendingPathComponent(path), encoding: .utf8) }

    @Test("Rows come from the system's stores, never her ledger or her log; nothing there asks for a permission in a run")
    func onlyTheSystem() throws {
        let device = try source("AmikaPhone/Services/PhoneHandsDevice.swift")
        #expect(!device.contains("ledger") && !device.contains("DidLog") && !device.contains(".did"))
        #expect(device.contains("PhoneHands.shared.system(booking)"))
        #expect(!device.contains("equestAuthorization") && !device.contains("requestAccess"))
        #expect(device.contains("pendingNotificationRequests()") && device.contains("store.events(matching: predicate)"))
        // `system` books and nothing more; her list is written by `book` alone
        let hands = try source("AmikaPhone/Services/PhoneHands.swift")
        let system = try #require(hands.components(separatedBy: "func system(_ booking: HandsBooking) async -> Booked {").last?
            .components(separatedBy: "\n    }\n").first)
        #expect(!system.contains("ledger") && !system.contains("save()"))
        #expect(system.contains("alarms.allowed ? .refused : .notAllowed"))
    }

    @Test("A UI test's made-up states are read only under a UI test's own argument")
    func seam() throws {
        let device = try source("AmikaPhone/Services/PhoneHandsDevice.swift")
        #expect(device.contains(#"return all.contains { $0.hasPrefix("-AmikaUITest") } ? all : []"#))
        #expect(device.components(separatedBy: "ProcessInfo.processInfo").count == 2)
    }

    @Test("The made-up event stays out of her day, a killed run is swept at launch, and every line of hers says how it rings")
    func around() throws {
        #expect(try source("AmikaPhone/Services/DayContextRelay.swift").contains("guard !PhoneHandsDevice.testing else { return }"))
        #expect(try source("AmikaPhone/AmikaPhoneApp.swift").contains("PhoneHandsDevice.sweepKilledRun()"))
        #expect(try source("AmikaPhone/Services/PhonePlaceReminders.swift").contains("guard id != HandsItem.placeId else { return }"))
        let hands = try source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("filed.text = Self.ringsAs(filed.text, reply)"))
        #expect(hands.contains("?? Self.ringsAs(reply.text, reply)"))
        #expect(hands.contains("HandsCan.answer(await PhoneHandsDevice.current(), proofs: PhoneCheckupFiles.store.proofs)"))
    }

    @Test("Settings lists every permission from the same table, and the checkup's screen says first what it adds")
    func screens() throws {
        let soul = try source("AmikaPhone/Views/SoulViews.swift")
        #expect(soul.contains("ForEach(HandsPermission.allCases)") && soul.contains("table?.line(permission)"))
        #expect(soul.contains("openNotificationSettingsURLString"))
        let checkup = try source("AmikaPhone/Views/CheckupViews.swift")
        let before = try #require(checkup.range(of: "She adds a made-up alarm")), run = try #require(checkup.range(of: "Button(\"Test Her Hands\")"))
        #expect(before.lowerBound < run.lowerBound)
    }

    @Test("What Compile 51562499848 found: an answer iOS still calls never asked, a way to no place, Settings at its top")
    func onTheSimulator() throws {
        #expect(try source("AmikaPhone/Services/PhoneCalendarAccess.swift").contains("guard now == .notDetermined, let answer = told.answer else { return now }"))
        // every other file goes by it: none reads EventKit's own status, or asks past the place that keeps the answer
        for name in ["DayContextRelay", "PhoneCalendarWrite", "PhonePermissions", "PhoneHandsDevice"] {
            let text = try source("AmikaPhone/Services/\(name).swift")
            #expect(text.contains("PhoneCalendarAccess.status"), "\(name)")
            #expect(!text.contains("EKEventStore.authorizationStatus"), "\(name)")
            #expect(text.components(separatedBy: "requestFullAccessToEvents").count
                == text.components(separatedBy: "PhoneCalendarAccess.heard(try? await store.requestFullAccessToEvents())").count, "\(name)")
        }
        #expect(try source("AmikaPhone/Services/PhonePlaces.swift").contains("found = try await nearest(.pointOfInterest, in: around(HandsPlaces.nearMeters))"))
        for (permission, state) in [(HandsPermission.contacts, HandsPermissionState.refused), (.locationAlways, .whileUsing), (.locationAlways, .approximate)] {
            #expect(permission.line(state).contains("Apps, Amika"), "\(permission) \(state): the way there, for when iOS opens Settings at its top")
        }
    }

    @Test("Location Services off is the one thing named, in the row and in Settings")
    func services() {
        var table = HandsTable.allOn.with(.location, .refused).with(.locationAlways, .refused)
        table.locationServices = false
        #expect(table.blocks(.placeReminder) == [.locationServices] && table.blocks(.driveTime) == [.locationServices])
        #expect(table.line(.location).hasPrefix("Location Services is off"))
        #expect(table.line(.contacts) == "Allowed.")
    }
}
