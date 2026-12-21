import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

// routines step 1 (docs/briefs/routines.md): the model, its schedule, the book (draft, yes, Forget, pause, a late flag),
// the file in her private folder, Delete All and "Keep her memory". Every routine here is made up; no test reads the
// real date or hour (R-024): days are built from fixed components in a fixed zone.

private final class RoutineFolders: ProtectedFolders, @unchecked Sendable {
    func make(_ folder: URL, protection: DataProtection) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    func reprotect(_ folder: URL, protection: DataProtection) throws {}
    func opening(_ file: URL) throws {}
}

enum RoutineFixture {
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Chicago") ?? TimeZone(secondsFromGMT: -6 * 3600)!
        return c
    }

    /// 2027-03-01 is a Monday; `day` 0...6 runs Monday to Sunday, at `hour`:`minute` local.
    static func date(_ day: Int = 0, _ hour: Int = 6, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 3, day: 1 + day, hour: hour, minute: minute))!
    }

    /// "Weekdays I'm up at 7:15, shower, then run" as a routine.
    static func morning(turn: String? = "turn-1", confirmed: Bool = true) -> Routine {
        Routine(id: "r-morning", name: "Morning routine", days: Routines.weekdays,
                steps: [RoutineStep(id: "s1", label: "get up", hour: 7, minute: 15, duration: 10),
                        RoutineStep(id: "s2", label: "shower", duration: 15),
                        RoutineStep(id: "s3", label: "run", offset: 40, duration: 30)],
                source: .told, confirmed: confirmed, createdAt: date(), turnId: turn)
    }
}

@Suite("routines step 1: the model")
struct RoutineModelTests {
    let cal = RoutineFixture.cal

    @Test func stepsStartAtTheirTimeOffsetOrWhenTheOneBeforeEnds() {
        let r = RoutineFixture.morning()
        let plan = r.schedule(on: RoutineFixture.date(2), calendar: cal)  // Wednesday
        #expect(plan.map(\.step.label) == ["get up", "shower", "run"])
        let parts = plan.map { cal.dateComponents([.hour, .minute], from: $0.at) }
        #expect(parts.map(\.hour) == [7, 7, 8])
        #expect(parts.map(\.minute) == [15, 25, 5])  // 7:15 +10 = 7:25, then +40 after the shower began
    }

    @Test func noStepsOnADayItDoesNotRun() {
        #expect(RoutineFixture.morning().schedule(on: RoutineFixture.date(5), calendar: cal).isEmpty)  // Saturday
        #expect(RoutineFixture.morning().runs(on: RoutineFixture.date(4), calendar: cal))  // Friday
    }

    @Test func aFirstStepWithNoTimeHasNoSchedule() {
        let r = Routine(id: "x", name: "Routine", days: Routines.everyDay,
                        steps: [RoutineStep(id: "a", label: "stretch"), RoutineStep(id: "b", label: "tea", hour: 8)],
                        source: .told, createdAt: RoutineFixture.date())
        #expect(r.schedule(on: RoutineFixture.date(), calendar: cal).isEmpty)
        #expect(r.start! == (8, 0))
    }

    @Test func daysAreCleanedAndNamed() {
        #expect(Routine(id: "x", name: "n", days: [9, 0], steps: [], source: .told, createdAt: RoutineFixture.date()).days == Routines.everyDay)
        #expect(Routine(id: "x", name: "n", days: [6, 2, 2], steps: [], source: .told, createdAt: RoutineFixture.date()).days == [2, 6])
        #expect(Routines.daysText(Routines.weekdays) == "weekdays")
        #expect(Routines.daysText(Routines.weekend) == "weekends")
        #expect(Routines.daysText(Routines.everyDay) == "every day")
        #expect(Routines.daysText([3]) == "Tuesdays")
        #expect(Routines.daysText([2, 4, 6]) == "Mon, Wed and Fri")
        #expect(Routines.name(startHour: 7) == "Morning routine")
        #expect(Routines.name(startHour: 13) == "Afternoon routine")
        #expect(Routines.name(startHour: 21) == "Evening routine")
    }

    @Test func onlyAConfirmedUnpausedRoutineIsActive() {
        var r = RoutineFixture.morning(confirmed: false)
        #expect(!r.active)
        r.confirmed = true
        #expect(r.active)
        r.paused = true
        #expect(!r.active)
    }
}

@Suite("routines step 1: the book")
struct RoutineBookTests {
    @Test func aDraftIsKeptOnlyOnTheirYes() {
        var book = RoutineBook()
        book.propose(RoutineFixture.morning(turn: "told", confirmed: true))
        #expect(book.routines.isEmpty)
        #expect(book.draft?.confirmed == false)
        guard case .kept(let r) = book.confirm(turnId: "yes") else { Issue.record("not kept"); return }
        #expect(r.confirmed && r.turnId == "yes")
        #expect(book.routines.count == 1 && book.draft == nil)
        let again = book.confirm(turnId: "again")
        #expect(again == .nothing)
    }

    @Test func aNoDropsTheDraft() {
        var book = RoutineBook()
        book.propose(RoutineFixture.morning())
        book.dropDraft()
        #expect(book.draft == nil && book.routines.isEmpty)
    }

    @Test func tellingTheSameNameAgainReplacesIt() {
        var book = RoutineBook()
        book.propose(RoutineFixture.morning())
        _ = book.confirm(turnId: "a")
        var changed = RoutineFixture.morning()
        changed.id = "other"
        changed.days = Routines.everyDay
        book.propose(changed)
        _ = book.confirm(turnId: "b")
        #expect(book.routines.count == 1)
        #expect(book.routines[0].id == "r-morning" && book.routines[0].days == Routines.everyDay)
    }

    @Test func theBookHoldsAtMostTwelve() {
        var book = RoutineBook()
        for i in 0..<Routines.maxRoutines {
            var r = RoutineFixture.morning()
            (r.id, r.name) = ("r\(i)", "Routine \(i)")
            let kept = book.put(r)
            #expect(kept == .kept(r))
        }
        var extra = RoutineFixture.morning()
        (extra.id, extra.name) = ("extra", "Extra")
        book.propose(extra)
        let full = book.confirm(turnId: nil)
        #expect(full == .full)
        #expect(book.routines.count == Routines.maxRoutines)
    }

    @Test func forgetAndPause() {
        var book = RoutineBook()
        book.put(RoutineFixture.morning())
        book.pause("r-morning", true)
        #expect(book.routine("r-morning")?.paused == true)
        #expect(book.routine("r-morning")?.active == false)
        book.pause("r-morning", false)
        #expect(book.routine("r-morning")?.active == true)
        let first = book.remove("r-morning"), second = book.remove("r-morning")
        #expect(first && !second)
        #expect(book.routines.isEmpty)
    }

    @Test func aLateFlagDropsWhatItsTurnKeptAndItsDraft() {
        var book = RoutineBook()
        book.put(RoutineFixture.morning(turn: "flagged"))
        var other = RoutineFixture.morning(turn: "fine")
        (other.id, other.name) = ("r-evening", "Evening routine")
        book.put(other)
        var draft = RoutineFixture.morning(turn: "flagged")
        draft.name = "Draft"
        book.propose(draft)
        let gone = book.dropTurn("flagged")
        #expect(gone == ["r-morning"])
        #expect(book.routines.map(\.id) == ["r-evening"])
        #expect(book.draft == nil)
        let none = book.dropTurn("nobody")
        #expect(none.isEmpty)
    }
}

@Suite("routines step 1: the file, Delete All and Keep her memory", .serialized)
struct RoutineStoreTests {
    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("routines-\(UUID().uuidString)", isDirectory: true)
    }

    @Test func theBookRoundTripsThroughItsPrivateFile() {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = RoutineStore(folder: folder)
        #expect(store.load() == RoutineBook())
        var book = RoutineBook()
        book.put(RoutineFixture.morning())
        book.propose(RoutineFixture.morning(turn: "draft"))
        store.save(book, files: RoutineFolders())
        #expect(store.load() == book)
        #expect(store.file.url.lastPathComponent == "routines.json")
        #expect(store.file.url.deletingLastPathComponent() == folder)
    }

    @Test func aFileThisBuildCannotReadIsAnEmptyBook() throws {
        let folder = Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = RoutineStore(folder: folder)
        store.file.write(Data("not json".utf8), files: RoutineFolders())
        #expect(store.load() == RoutineBook())
    }

    /// Delete All removes the private folder whole (PhonePrivateFiles.deleteAll); the map of its files names this one.
    @Test func deleteAllsMapNamesTheFile() {
        #expect(PrivateFiles.all.contains(PrivateFiles.routines))
        #expect(Set(PrivateFiles.all).count == PrivateFiles.all.count)
        #expect(PrivateFile.protection == HerMemoryFiles.protection)
    }

    @Test func keepHerMemoryCarriesTheBookAndAnImportHandsItBack() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let mine = try MeaningKeepMemoryTests.store(home, "mine")
        defer { mine.close() }
        try mine.learn(key: "made-up:pet", kind: "said", text: "They keep a made-up tortoise.", at: MemoryStoreTests.monday)
        var book = RoutineBook()
        book.put(RoutineFixture.morning())
        let data = try JSONEncoder().encode(book)
        let sealed = try mine.exportMemory(passphrase: MeaningKeepMemoryTests.phrase, sealer: MeaningKeepMemoryTests.sealer,
                                           iterations: MeaningKeepMemoryTests.quick, files: [PrivateFiles.routines: data])
        // her live memory holds no copy: the file rides in the export only
        let live = try mine.takeKeptFiles()
        #expect(live.isEmpty)
        let fresh = try MeaningKeepMemoryTests.store(home, "fresh")
        defer { fresh.close() }
        try fresh.importMemory(sealed, passphrase: MeaningKeepMemoryTests.phrase, sealer: MeaningKeepMemoryTests.sealer)
        let back = try fresh.takeKeptFiles()
        #expect(back.keys.sorted() == [PrivateFiles.routines])
        #expect(try JSONDecoder().decode(RoutineBook.self, from: back[PrivateFiles.routines] ?? Data()) == book)
        let twice = try fresh.takeKeptFiles()
        #expect(twice.isEmpty)  // taken once, then gone from her memory
    }

    @Test func anExportWithoutFilesCarriesNoneAndAnOldRowDoesNotLeak() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let mine = try MeaningKeepMemoryTests.store(home, "mine")
        defer { mine.close() }
        try mine.learn(key: "made-up:pet", kind: "said", text: "They keep a made-up tortoise.", at: MemoryStoreTests.monday)
        let db = try MemoryDB(path: mine.path.path)
        try db.query("INSERT INTO meta (name, value) VALUES ('kept_file:routines.json', 'e30=')")
        try db.query("INSERT INTO meta (name, value) VALUES ('keptXfile:other', 'x')")  // not a kept file: _ is literal
        db.close()
        let sealed = try mine.exportMemory(passphrase: MeaningKeepMemoryTests.phrase, sealer: MeaningKeepMemoryTests.sealer,
                                           iterations: MeaningKeepMemoryTests.quick)
        let fresh = try MeaningKeepMemoryTests.store(home, "fresh")
        defer { fresh.close() }
        try fresh.importMemory(sealed, passphrase: MeaningKeepMemoryTests.phrase, sealer: MeaningKeepMemoryTests.sealer)
        let none = try fresh.takeKeptFiles()
        #expect(none.isEmpty)
    }
}

@Suite("routines step 7: the memory screen's edit")
struct RoutineEditTests {
    @Test func anEditIsCleanedBeforeItIsKept() {
        var r = RoutineFixture.morning()
        r.name = "   "
        r.days = []
        r.steps[1].label = "  "
        r.steps[2].label = "  a long run by the river  "
        r.steps[2].hour = 31
        r.alarm = RoutineAlarm(hour: 7, minute: 15, turnId: "t")
        r.steps[0].hour = 6
        let out = RoutineEdit.cleaned(r)
        #expect(out.name == "Morning routine")
        #expect(out.days == Routines.everyDay)
        #expect(out.steps.map(\.label) == ["get up", "a long run by the river"])
        #expect(out.steps[1].hour == nil)
        #expect(out.alarm?.hour == 7)  // the approved alarm keeps its time
    }

    @Test func oneStepIsAlwaysKept() {
        var r = RoutineFixture.morning()
        for i in r.steps.indices { r.steps[i].label = "" }
        #expect(RoutineEdit.cleaned(r).steps.count == 1)
    }
}
