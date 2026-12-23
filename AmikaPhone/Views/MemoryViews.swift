// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import AmikaCore

// "What she remembers" (docs/briefs/memory-see.md): every fact she holds about the person, grouped in plain words,
// with its day and the words it came from; Search; Fix; Forget for real (MemoryStoreForget.swift) with a 10-second
// Undo. The words, order and groups are AmikaCore's MemoryScreen (tested on Linux); this file lays them out.
// A flagged turn's words are never given to this screen (MemoryStore.entries leaves them out).

/// Her memory for the screen: the one store her turn uses (PhoneHerMind.memory), or the UI tests' seeded one.
@MainActor
enum PhoneMemoryAccess {
    static var uiTest: Bool { ProcessInfo.processInfo.arguments.contains("-AmikaUITest") }
    private static var seeded: MemoryStore?

    static func store() -> MemoryStore? {
        guard uiTest else { return PhoneHerMind.shared.memory() }
        if let seeded { return seeded }
        // A fresh made-up memory per launch (MemoryScreenSeed: 12 facts), in the app's own temporary folder.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-uitest-memory", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        guard let store = try? MemoryStore(path: folder.appendingPathComponent("memory.sqlite3")) else { return nil }
        if ProcessInfo.processInfo.arguments.contains("-AmikaSeedMemory") {
            try? MemoryScreenSeed.seed(store, now: Date().timeIntervalSince1970)
        }
        if ProcessInfo.processInfo.arguments.contains("-AmikaSeedPromise") {  // memory-time: one made-up promise of hers
            try? MemoryScreenSeed.seedPromise(store, now: Date().timeIntervalSince1970)
        }
        seeded = store
        return store
    }

    /// What she booked (PhoneHands' ledger, not rung yet) whose words mention the fact: it stays (D-434), the confirm
    /// says so. Read only; the UI tests' seeded memory has none.
    static func booked(mentioning plan: ForgetPlan) -> [HandsBooking] {
        guard !uiTest else { return [] }
        return PhoneHands.shared.ledger.pending(now: Date())
            .filter { plan.mentions([$0.text, $0.name ?? ""].joined(separator: " ")) }
    }

    /// After a Forget: a learn call still waiting on one of its turns goes too (its words are in the queue file).
    static func forgot(_ gone: MemoryForgotten) async {
        guard !uiTest else { return }
        if let learner = PhoneHerMind.shared.learner {
            await learner.forgot(turnIds: gone.turnIds)
        } else {
            LearnQueueFile(folder: PhoneMemoryFiles.folder()).drop(turnIds: gone.turnIds)
        }
    }
}

@MainActor
@Observable
final class MemoryScreenModel {
    private(set) var entries: [MemoryEntry] = []
    private(set) var limits: MemoryLimits?
    private(set) var promises: [MemoryPromise] = []
    private(set) var loaded = false
    /// Her memory could not be opened (before the first unlock since the phone started).
    private(set) var unavailable = false
    private(set) var undo = MemoryUndo()
    /// How many things the last Forget removed ("Removed 3.").
    private(set) var removed = 1
    /// A Fix just went: the list says the old words may still stand elsewhere (MemoryScreenText.afterFix).
    private(set) var fixedNote = false
    /// A Forget landed while this screen is open and was not undone: its "may still know it" sentence stays after the
    /// 10 s Undo closes, on an empty list too (the lead: nothing true may depend on a 10 s window).
    private(set) var forgotNote = false
    /// The last Forget's or Fix's first-group lines left unticked (the lead's structural ruling): counted under the
    /// list and opened from that row, so the count the screen gives is true for the default tap.
    private(set) var groupLeft: [String] = []
    var query = ""
    @ObservationIgnored private var expiry: Task<Void, Never>?

    private var now: Double { Date().timeIntervalSince1970 }
    var today: String { MemoryDay.from(timestamp: now, zone: .current).iso }
    var canUndo: Bool { undo.held != nil }
    var sections: [MemorySection] {
        MemoryScreen.sections(entries, today: today, query: query)
    }

    func refresh() {
        guard let store = PhoneMemoryAccess.store() else {
            unavailable = true
            loaded = true
            return
        }
        unavailable = false
        entries = (try? store.entries()) ?? []
        limits = try? store.limits()
        promises = ((try? store.promises()) ?? []).reversed()  // memory-time: newest first
        loaded = true
    }

    /// A Forget landed (MemoryForgetFlow, off the main actor): Undo holds it for 10 seconds.
    func forgotten(_ gone: MemoryForgotten?, left: [ForgetMaybe] = []) {
        fixedNote = false
        refresh()
        groupLeft = []
        guard let gone else { return }
        groupLeft = left.map { $0.text ?? MemoryScreenText.flaggedLine }
        forgotNote = true
        undo.hold(gone, now: now)
        removed = gone.removed
        // Chat, her history and the learn queue hear of it through the store (PhoneForget.listen).
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(MemoryScreenText.undoSeconds))
            guard !Task.isCancelled, let self else { return }
            self.undo.expire(now: self.now)
            PhoneForget.expire()
        }
    }

    func undoForget() {
        guard let store = PhoneMemoryAccess.store(), let gone = undo.take(now: now) else { return }
        expiry?.cancel()
        try? store.restore(gone)
        PhoneForget.undo(gone)
        forgotNote = false
        groupLeft = []
        refresh()
    }

    /// The screen went away: what Undo held is dropped for good.
    func fixedOne(left: [ForgetMaybe] = []) {
        fixedNote = true
        groupLeft = left.map { $0.text ?? MemoryScreenText.flaggedLine }
        refresh()
    }

    func leave() {
        fixedNote = false
        groupLeft = []
        expiry?.cancel()
        undo.expire(now: now, force: true)
        PhoneForget.expire()
    }
}

/// One Forget confirm from one screen. The sheet is up at once with a progress row while the plan is worked out off
/// the main actor (MemoryPlanLoad: 1.2 s at 2,002 rows on Linux would freeze the screen); the tap runs off it too, on
/// the plan that was shown. The store checks that plan at the tap: changed since, nothing goes and the new plan is
/// shown, saying so (ask.changed).
@MainActor
@Observable
final class MemoryForgetFlow {
    var asking: MemoryForgetAsking?
    /// The tap is running: the sheet's buttons wait and it cannot be swiped away (the Undo must land).
    private(set) var tapping = false
    /// The last tap forgot it (or nothing was held any more): a fact's own screen goes once the sheet has.
    private(set) var forgot = false
    @ObservationIgnored private var task: Task<Void, Never>?

    func start(_ entry: MemoryEntry) {
        guard !tapping else { return }
        task?.cancel()
        forgot = false
        asking = MemoryForgetAsking(entry: entry)
        guard let store = PhoneMemoryAccess.store() else { asking = nil; return }
        let key = entry.key
        task = MemoryPlanLoad.start({ try? store.forgetPlan(key: key) }) { [weak self] plan in
            guard let self, self.asking?.id == key, self.asking?.ask == nil else { return }
            guard let plan else { self.asking = nil; return }
            self.asking?.ask = MemoryForgetAsk(entry: entry, plan: plan, booked: PhoneMemoryAccess.booked(mentioning: plan))
        }
    }

    func tap(_ ask: MemoryForgetAsk, also: Set<String>, model: MemoryScreenModel) {
        guard !tapping, let store = PhoneMemoryAccess.store() else { return }
        tapping = true
        let entry = ask.entry, shown = ask.plan, listed = ask.plan.listed(also), left = ask.plan.groupLeft(listed)
        task = MemoryPlanLoad.start({ try? store.forget(key: entry.key, shown: shown, also: listed) }) { [weak self] outcome in
            guard let self else { return }
            self.tapping = false
            switch outcome {
            case .changed(let now?)?:
                self.asking = MemoryForgetAsking(entry: entry, ask: MemoryForgetAsk(
                    entry: entry, plan: now, booked: PhoneMemoryAccess.booked(mentioning: now), changed: true))
                model.refresh()
            case .forgotten(let gone)?:
                self.forgot = true
                self.asking = nil
                model.forgotten(gone, left: left)
            default:
                self.forgot = true
                self.asking = nil
                model.forgotten(nil)
            }
        }
    }

    /// Keep it: a plan still being worked out is dropped; a tap already running is never cut off.
    func keep() {
        guard !tapping else { return }
        task?.cancel()
        task = nil
        asking = nil
    }

    func handled() { forgot = false }
}

/// A Forget confirm on its way (ask nil: the progress row) or shown.
struct MemoryForgetAsking: Identifiable {
    let entry: MemoryEntry
    var ask: MemoryForgetAsk?
    var id: String { entry.key }
}

/// The sheet for a MemoryForgetFlow: the progress row, then the confirm.
struct MemoryForgetFlowSheet: View {
    let flow: MemoryForgetFlow
    let asking: MemoryForgetAsking
    let model: MemoryScreenModel

    var body: some View {
        // the flow's own value: the plan arrives into the sheet already up (same id, so it is not presented again)
        let current = flow.asking?.id == asking.id ? flow.asking ?? asking : asking
        Group {
            if let ask = current.ask {
                MemoryForgetSheet(ask: ask, busy: flow.tapping) { also in
                    flow.tap(ask, also: also, model: model)
                } keep: { flow.keep() }
                .id(ask.shown)  // a new plan starts with nothing ticked
            } else {
                MemoryPlanPreparing(title: MemoryScreenText.forgetSheetTitle, keepLabel: MemoryScreenText.forgetSheetKeep,
                                    id: "memoryForgetPreparing") { flow.keep() }
            }
        }
        .interactiveDismissDisabled(flow.tapping)
    }
}

/// The sheet's first moment: a progress row while the plan is worked out, and the way out.
struct MemoryPlanPreparing: View {
    let title: String
    let keepLabel: String
    let id: String
    let keep: () -> Void
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        NavigationStack {
            List {
                Section {
                    HStack(spacing: AmikaSpacing.m) {
                        ProgressView()
                        Text(MemoryScreenText.preparing)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier(id)
                    .listRowBackground(Color(palette.surface))
                    Button(action: keep) {
                        Text(keepLabel)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier(id + "Keep")
                    .listRowBackground(Color(palette.surface))
                }
            }
            .amikaScreenBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

/// One Fix from a fact's screen. Save works the plan out off the main actor (the Save row shows progress); when the
/// Fix changes only this fact it is done in the same step, otherwise the confirm comes up first (MS-2). The tap runs
/// off the main actor too, on the plan shown; changed since, nothing changes and the new plan is shown, saying so.
@MainActor
@Observable
final class MemoryFixFlow {
    var fixing: MemoryFixAsk?
    private(set) var working = false
    /// Fixed (or nothing held under it any more) with no sheet up: the fact's screen goes now.
    private(set) var leaveNow = false
    /// Fixed from the sheet: the fact's screen goes once the sheet has (two dismissals at once can leave one undone).
    private(set) var leaveAfterSheet = false

    private enum Step: Sendable { case nothing, ask(FixPlan, changed: Bool), done, flagged(CareNotice?), unfinished }
    /// The Fable re-audit, item 2: the screen did not answer in time, so nothing was saved; said under the Fix.
    private(set) var couldNotFinish: String?

    nonisolated private static func apply(_ store: MemoryStore, key: String, plan: FixPlan, also: Set<String>) -> Step {
        switch try? store.fix(key: key, text: plan.text, shown: plan, also: also) {
        case .fixed?: return .done
        case .changed(let now?)?: return .ask(now, changed: true)
        case .flagged?: return .flagged(CrisisBackstop.care(forUserText: plan.text))  // crisis-late: nothing saved
        default: return .done
        }
    }

    func save(_ entry: MemoryEntry, to text: String, model: MemoryScreenModel) {
        guard !working, let store = PhoneMemoryAccess.store() else { return }
        working = true
        let key = entry.key
        // crisis-late (audit hole 11): the turn's full screen reads their typed words before the Fix (the store's
        // backstop is the phrase screen only); flagged, nothing is saved and the card shows
        Task { @MainActor [weak self] in
            // the Fable re-audit, item 2: bounded (LateFlag.verdictBound); no reading in time saves nothing
            if let screen = await PhoneIntentDoor.model?.boundedScreen(text) {
                switch screen {
                case .unfinished:
                    self?.landed(.unfinished, entry: entry, model: model)
                    return
                case .read(let care?) where care.showsCard:
                    self?.landed(.flagged(care), entry: entry, model: model)
                    return
                case .read:
                    break
                }
            }
            self?.fixNow(store, key: key, text: text, entry: entry, model: model)
        }
    }

    private func fixNow(_ store: MemoryStore, key: String, text: String, entry: MemoryEntry, model: MemoryScreenModel) {
        MemoryPlanLoad.start({ () -> Step in
            guard let plan = try? store.fixPlan(key: key, text: text) else { return .nothing }
            if plan.reachesBeyond { return .ask(plan, changed: false) }
            return MemoryFixFlow.apply(store, key: key, plan: plan, also: [])
        }) { [weak self] step in
            self?.landed(step, entry: entry, model: model)
        }
    }

    func tap(_ ask: MemoryFixAsk, also: Set<String>, model: MemoryScreenModel) {
        guard !working, let store = PhoneMemoryAccess.store() else { return }
        working = true
        let key = ask.entry.key, plan = ask.plan, entry = ask.entry
        let listed = also.intersection(plan.maybe.map(\.id))
        let left = plan.groupLeft(listed)
        MemoryPlanLoad.start({ MemoryFixFlow.apply(store, key: key, plan: plan, also: listed) }) { [weak self] step in
            self?.landed(step, entry: entry, model: model, left: left)
        }
    }

    private func landed(_ step: Step, entry: MemoryEntry, model: MemoryScreenModel, left: [ForgetMaybe] = []) {
        working = false
        couldNotFinish = nil
        switch step {
        case .nothing:
            return
        case .unfinished:
            fixing = nil
            couldNotFinish = LateFlag.couldNotFinish
        case .ask(let plan, let changed):
            if changed { model.refresh() }
            fixing = MemoryFixAsk(entry: entry, plan: plan, changed: changed)
        case .done:
            model.fixedOne(left: left)
            if fixing == nil { leaveNow = true } else { leaveAfterSheet = true; fixing = nil }
        case .flagged(let care):
            // crisis-late (audit hole 11): their words were not saved; her care follows as after a flagged turn
            fixing = nil
            SpeaksFirstPhone.turnRead(.flagged, care: care)
            PhoneNeedsYou.shared.flagged("memory-fix-" + UUID().uuidString)
            if let care, let settings = PhoneIntentDoor.model?.settings, let card = CrisisCard.forReply(care, settings: settings) {
                AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
            }
        }
    }

    func keep() {
        guard !working else { return }
        fixing = nil
    }
}

/// Opens the memory screen from Home, under Our Story.
struct MemoryHomeRow: View {
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            Label(MemoryScreenText.homeRow, systemImage: "brain.head.profile")
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44)
        }
        .buttonStyle(AmikaCardButtonStyle())
        .accessibilityIdentifier("memoryButton")
        .accessibilityHint(MemoryScreenText.homeHint)
        .sheet(isPresented: $open) {
            NavigationStack { MemoryView() }
                .presentationDragIndicator(.visible)
        }
    }
}

/// Settings > Privacy & Data: the same screen, pushed.
struct MemorySettingsSection: View {
    @Environment(\.amikaPalette) var palette

    var body: some View {
        Section {
            NavigationLink {
                MemoryView()
            } label: {
                Text(MemoryScreenText.title)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(palette.colors.text)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("memorySettingsRow")
        }
    }
}

struct MemoryView: View {
    @State private var memory = MemoryScreenModel()
    @State private var forget = MemoryForgetFlow()
    /// Round 3: the dates she keeps (birthdays, our first day).
    @State private var dates: [DateToRemember] = []
    /// Round 3: what she will bring up later (her own notes), each with Forget.
    @State private var notes: [HerNote] = []
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        List {
            if memory.loaded && !memory.entries.isEmpty {
                MemorySearchField(text: $memory.query)
                    .listRowBackground(Color(palette.surface))
            }
            if memory.canUndo {
                Section {
                    HStack(spacing: AmikaSpacing.m) {
                        Text(MemoryScreenText.removed(memory.removed))
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button(MemoryScreenText.undo) { memory.undoForget() }
                            .buttonStyle(AmikaCardButtonStyle())
                            .accessibilityIdentifier("memoryUndo")
                    }
                    .frame(minHeight: 44)
                    .listRowBackground(Color(palette.surface))
                } footer: {
                    VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                        Text(MemoryScreenText.undoNote)
                            .accessibilityIdentifier("memoryUndoNote")
                        // what is true after a Forget: she may still know it from other things said (the lead, round 4)
                        Text(MemoryScreenText.afterForget)
                            .accessibilityIdentifier("memoryAfterForget")
                    }
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            if memory.forgotNote && !memory.canUndo {
                Text(MemoryScreenText.afterForget)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("memoryAfterForgetStays")
                    .listRowBackground(Color.clear)
            }
            if memory.fixedNote {
                Text(MemoryScreenText.afterFix)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityIdentifier("memoryAfterFix")
                    .listRowBackground(Color(palette.surface))
            }
            if let title = MemoryScreenText.groupLeft(memory.groupLeft.count) {
                MemoryForgetList(title: title, rows: memory.groupLeft, id: "memoryGroupLeft")
            }
            if let limits = memory.limits, let line = MemoryScreenText.limitsLine(limits) {
                Text(line)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("memoryLimits")
                    .listRowBackground(Color.clear)
            }
            if memory.loaded && !memory.entries.isEmpty {
                Text(MemoryScreenText.otherWords)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("memoryOtherWords")
                    .listRowBackground(Color.clear)
                Text(MemoryScreenText.exportNote)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("memoryExportNote")
                    .listRowBackground(Color.clear)
            }
            // errands step 2: their lists (facts of kind `list`), apart from her memories of them.
            MemoryListsSection()
            // round 3: birthdays and our dates, each with Forget
            MemoryDatesSection(dates: $dates)
            MemoryNotesSection(notes: $notes)
            // ways-in step 1: her reminders, each with a screen Siri can see ("remind me about this").
            MemoryRemindersSection()
            // memory-time: what she said she would do, and what became of it
            if !memory.promises.isEmpty {
                Section {
                    ForEach(memory.promises, id: \.self) { promise in
                        let day = Date(timeIntervalSince1970: promise.saidAt).formatted(date: .abbreviated, time: .omitted)
                        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                            Text(promise.text)
                                .amikaFont(AmikaType.phoneBody)
                                .foregroundStyle(colors.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(MemoryWhyText.promiseState(promise) + " \u{00B7} " + day)
                                .amikaFont(AmikaType.phoneCaption)
                                .foregroundStyle(colors.textSecondary)
                        }
                        .padding(.vertical, AmikaSpacing.xs)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(MemoryWhyText.promiseLabel(promise, day: day))
                        .listRowBackground(Color(palette.surface))
                    }
                } header: {
                    Text(MemoryWhyText.promisesTitle)
                        .amikaFont(AmikaType.phoneHeadline)
                        .foregroundStyle(colors.text)
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    Text(MemoryWhyText.promisesFooter)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(colors.textSecondary)
                }
                .accessibilityIdentifier("memoryPromises")
            }
            if !memory.loaded {
                ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear)
            } else if memory.unavailable || memory.entries.isEmpty {
                EmptyState(symbol: "brain.head.profile", title: MemoryScreenText.emptyTitle, message: MemoryScreenText.emptyMessage)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("memoryEmpty")
            } else if memory.sections.isEmpty {
                Text(MemoryScreenText.noMatch(memory.query))
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.textSecondary)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(memory.sections) { section in
                    Section {
                        ForEach(section.entries) { entry in
                            NavigationLink {
                                MemoryFactView(memory: memory, entry: entry, group: section.group)
                            } label: {
                                MemoryFactRow(entry: entry, group: section.group)
                            }
                            .accessibilityIdentifier("memoryFact")
                            .listRowBackground(Color(palette.surface))
                            .swipeActions(edge: .trailing) {
                                Button(MemoryScreenText.forget, role: .destructive) { forget.start(entry) }
                            }
                        }
                    } header: {
                        Text(MemoryScreenText.groupTitle(section.group))
                            .amikaFont(AmikaType.phoneHeadline)
                            .foregroundStyle(colors.text)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle(MemoryScreenText.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            memory.refresh()
            notes = PhoneHerNotes.shown()
            dates = await PhoneBirthdays.shown()
        }
        .onDisappear { memory.leave() }
        .sheet(item: $forget.asking, onDismiss: { forget.handled() }) { asking in
            MemoryForgetFlowSheet(flow: forget, asking: asking, model: memory)
        }
    }
}

/// One fact: its words, its group and day, and the words it came from when they are kept.
struct MemoryFactRow: View {
    let entry: MemoryEntry
    let group: MemoryEntry.Group
    @Environment(\.amikaPalette) var palette

    var date: String { Date(timeIntervalSince1970: entry.at).formatted(date: .abbreviated, time: .omitted) }

    var body: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            Text(entry.text)
                .amikaFont(AmikaType.phoneBody)
                .foregroundStyle(colors.text)
                .fixedSize(horizontal: false, vertical: true)
            if let said = entry.said {
                Text(MemoryScreenText.saidLine(said))
                    .amikaFont(AmikaType.phoneCallout)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if group == .workedOut {
                Text(MemoryScreenText.workedOutLine)
                    .amikaFont(AmikaType.phoneCallout)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(date)
                .amikaFont(AmikaType.phoneCaption)
                .foregroundStyle(colors.textSecondary)
        }
        .padding(.vertical, AmikaSpacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(MemoryScreenText.accessibilityLabel(entry, group: group, date: date))
    }
}

/// A fact on its own: Fix its words, or Forget it (one confirm; the list then offers Undo for 10 seconds).
struct MemoryFactView: View {
    let memory: MemoryScreenModel
    let entry: MemoryEntry
    let group: MemoryEntry.Group
    @State private var text = ""
    @State private var why: [String] = []
    @State private var forget = MemoryForgetFlow()
    @State private var fix = MemoryFixFlow()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        List {
            Section {
                MemoryFactRow(entry: entry, group: group)
                    .listRowBackground(Color(palette.surface))
            }
            // memory-max step 6: a person's page: what else mentions them, the latest first
            let others = MemoryScreen.about(entry, in: memory.entries)
            if !others.isEmpty {
                Section {
                    ForEach(others) { other in
                        NavigationLink {
                            MemoryFactView(memory: memory, entry: other, group: other.group(today: memory.today))
                        } label: {
                            MemoryFactRow(entry: other, group: other.group(today: memory.today))
                        }
                        .accessibilityIdentifier("memoryAboutPerson")
                        .listRowBackground(Color(palette.surface))
                    }
                } header: {
                    Text(MemoryScreenText.aboutTitle(entry.person ?? ""))
                        .amikaFont(AmikaType.phoneHeadline)
                        .foregroundStyle(colors.text)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            // memory-time: when it became true, how often she used it, how sure she is, what it said before
            if !why.isEmpty {
                Section {
                    ForEach(why, id: \.self) { line in
                        Text(line)
                            .amikaFont(AmikaType.phoneCallout)
                            .foregroundStyle(colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .listRowBackground(Color(palette.surface))
                    }
                } header: {
                    Text(MemoryWhyText.title)
                        .amikaFont(AmikaType.phoneHeadline)
                        .foregroundStyle(colors.text)
                        .accessibilityAddTraits(.isHeader)
                }
                .accessibilityIdentifier("memoryWhy")
            }
            Section {
                TextField(MemoryScreenText.fixTitle, text: $text, axis: .vertical)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("memoryFixField")
                    .listRowBackground(Color(palette.surface))
                Button {
                    // one tap when it changes only this fact; asked first when it changes more (MS-2)
                    fix.save(entry, to: text, model: memory)
                } label: {
                    HStack(spacing: AmikaSpacing.s) {
                        if fix.working { ProgressView() }
                        Text(MemoryScreenText.fixSave)
                    }
                }
                .buttonStyle(AmikaCardButtonStyle())
                .disabled(fix.working || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text == entry.text)
                .accessibilityIdentifier("memoryFixSave")
                .listRowBackground(Color.clear)
            } header: {
                Text(MemoryScreenText.fix)
                    .amikaFont(AmikaType.phoneHeadline)
                    .foregroundStyle(colors.text)
            } footer: {
                Text(fix.couldNotFinish ?? MemoryScreenText.fixFooter)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
            }
            Section {
                Button(role: .destructive) {
                    forget.start(entry)
                } label: {
                    Text(MemoryScreenText.forget)
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(Color(palette.danger))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("memoryForget")
                .listRowBackground(Color(palette.surface))
            }
        }
        .amikaScreenBackground()
        .navigationTitle(MemoryScreenText.groupTitle(group))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            text = entry.text
            if let found = try? PhoneMemoryAccess.store()?.why(key: entry.key) {
                why = MemoryWhyText.lines(found) { Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .omitted) }
            }
        }
        // the fact's screen goes once the sheet has (two dismissals at once can leave one undone)
        .sheet(item: $forget.asking, onDismiss: {
            // what changed since the sheet comes back in it; forgotten, the fact's screen goes once the sheet has
            guard forget.forgot else { return }
            forget.handled()
            dismiss()
        }) { asking in
            MemoryForgetFlowSheet(flow: forget, asking: asking, model: memory)
        }
        .sheet(item: $fix.fixing, onDismiss: {
            guard fix.leaveAfterSheet else { return }
            dismiss()
        }) { ask in
            MemoryFixSheet(ask: ask, busy: fix.working) { also in fix.tap(ask, also: also, model: memory) } keep: { fix.keep() }
                .id(ask.shown)
                .interactiveDismissDisabled(fix.working)
        }
        .onChange(of: fix.leaveNow) { _, leave in
            if leave { dismiss() }
        }
    }
}

/// One Fix that changes more than the fact, asked (MS-2): the new words, and every other thing she remembers and
/// every line that states the old ones, each list opened from its row before the tap.
struct MemoryFixAsk: Identifiable {
    let entry: MemoryEntry
    let plan: FixPlan
    /// The store changed since the last confirm: this is the new plan, and the sheet says so.
    var changed = false
    var shown = UUID()
    var id: String { entry.key + "\u{1F}" + plan.text }
}

struct MemoryFixSheet: View {
    let ask: MemoryFixAsk
    /// The tap is running off the main actor: the buttons wait.
    var busy = false
    let change: (Set<String>) -> Void
    let keep: () -> Void
    @State private var ticked: Set<String> = []
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        let plan = ask.plan
        NavigationStack {
            List {
                if ask.changed {
                    MemoryChangedSince(text: MemoryScreenText.fixChangedSince, id: "memoryFixChanged")
                }
                Section {
                    Text(plan.text)
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(Color(palette.surface))
                } footer: {
                    Text(MemoryScreenText.fixFooter)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)  // the audit: clipped otherwise (run 47731640158)
                }
                if let title = MemoryScreenText.fixFacts(plan.facts.count) {
                    MemoryForgetList(title: title, rows: plan.facts, id: "memoryFixFacts")
                }
                if let title = MemoryScreenText.fixLines(plan.lines.filter { !$0.own }.count) {
                    MemoryForgetList(title: title, rows: plan.lines.filter { !$0.own }.map { $0.text ?? MemoryScreenText.flaggedLine },
                                     id: "memoryFixLines")
                }
                MemoryMaybeList(title: MemoryScreenText.fixSaysGroupTitle, rows: plan.saysGroup, ticked: $ticked,
                                id: "memoryFixGroup", group: true)
                MemoryMaybeList(title: MemoryScreenText.fixMaybeTitle, rows: Array(plan.maybe.dropFirst(plan.saysGroup.count)),
                                ticked: $ticked, id: "memoryFixMaybe")
                Section {
                    Button { change(ticked) } label: {
                        HStack(spacing: AmikaSpacing.s) {
                            Text(MemoryScreenText.fixSheetGo)
                                .amikaFont(AmikaType.phoneBody)
                                .foregroundStyle(colors.text)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            if busy { ProgressView() }
                        }
                    }
                    .disabled(busy)
                    .accessibilityIdentifier("memoryFixConfirm")
                    .listRowBackground(Color(palette.surface))
                    Button(action: keep) {
                        Text(MemoryScreenText.fixSheetKeep)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .disabled(busy)
                    .accessibilityIdentifier("memoryFixKeep")
                    .listRowBackground(Color(palette.surface))
                } footer: {
                    MemoryOtherWords()
                }
            }
            .amikaScreenBackground()
            .navigationTitle(MemoryScreenText.fixSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

/// One Forget, asked: the fact, and everything else the tap removes, each list opened from its row before the tap
/// (the lead, memory-see 21:45: one tap never deletes a line or fact the person could not have read first).
struct MemoryForgetAsk: Identifiable {
    let entry: MemoryEntry
    let plan: ForgetPlan
    let booked: [HandsBooking]
    /// The store changed since the last confirm: this is the new plan, and the sheet says so.
    var changed = false
    var shown = UUID()
    var id: String { entry.key }
}

struct MemoryForgetSheet: View {
    let ask: MemoryForgetAsk
    /// The tap is running off the main actor: the buttons wait.
    var busy = false
    let forget: (Set<String>) -> Void
    let keep: () -> Void
    @State private var ticked: Set<String> = []
    @Environment(\.amikaPalette) var palette

    private func count(_ kind: HandsBooking.Kind) -> Int { ask.booked.filter { $0.kind == kind }.count }

    var body: some View {
        let colors = palette.colors
        let plan = ask.plan
        NavigationStack {
            List {
                if ask.changed {
                    MemoryChangedSince(text: MemoryScreenText.changedSince, id: "memoryForgetChanged")
                }
                Section {
                    Text(ask.entry.text)
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(Color(palette.surface))
                } footer: {
                    Text(MemoryScreenText.forgetMessage)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)  // the audit: clipped otherwise (run 47731640158)
                }
                if let title = MemoryScreenText.lines(plan.lines.count) {
                    MemoryForgetList(title: title, rows: plan.lines.map { $0.text ?? MemoryScreenText.flaggedLine },
                                     id: "memoryForgetLines")
                }
                if let title = MemoryScreenText.goingFacts(plan.facts.count) {
                    MemoryForgetList(title: title, rows: plan.facts, id: "memoryForgetFacts")
                }
                // the first group (the lead's structural ruling): shown first, unticked, one control ticks it all
                MemoryMaybeList(title: MemoryScreenText.saysGroupTitle, rows: plan.saysGroup, ticked: $ticked,
                                id: "memoryForgetGroup", group: true)
                MemoryMaybeList(title: MemoryScreenText.maybeTitle, rows: Array(plan.maybe.dropFirst(plan.saysGroup.count)),
                                ticked: $ticked, id: "memoryForgetMaybe")
                // what names it and stays, not already under the second heading
                let maybeTexts = Set(plan.maybe.compactMap(\.text))
                let staying = plan.staying.filter { !maybeTexts.contains($0) }
                if let title = MemoryScreenText.staying(staying.count, name: plan.name) {
                    MemoryForgetList(title: title, rows: staying, id: "memoryForgetStaying")
                }
                if let title = MemoryScreenText.booked(reminders: count(.reminder), alarms: count(.alarm), timers: count(.timer)) {
                    MemoryForgetList(title: title, rows: ask.booked.map(\.text), id: "memoryForgetBooked")
                }
                Section {
                    Text(MemoryScreenText.going(plan.going(ticked: plan.listed(ticked).count)))
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 44, alignment: .leading)
                        .accessibilityIdentifier("memoryForgetGoing")
                        .listRowBackground(Color(palette.surface))
                    Button(role: .destructive) { forget(ticked) } label: {
                        HStack(spacing: AmikaSpacing.s) {
                            Text(MemoryScreenText.forgetSheetGo)
                                .amikaFont(AmikaType.phoneBody)
                                .foregroundStyle(Color(palette.danger))
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            if busy { ProgressView() }
                        }
                    }
                    .disabled(busy)
                    .accessibilityIdentifier("memoryForgetConfirm")
                    .listRowBackground(Color(palette.surface))
                    // in the list, not the toolbar: the toolbar's button measured clipped (run 47731640158)
                    Button(action: keep) {
                        Text(MemoryScreenText.forgetSheetKeep)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .disabled(busy)
                    .accessibilityIdentifier("memoryForgetKeep")
                    .listRowBackground(Color(palette.surface))
                } footer: {
                    MemoryOtherWords()
                }
            }
            .amikaScreenBackground()
            .navigationTitle(MemoryScreenText.forgetSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

/// The confirm came back because what she remembers changed since it was shown: nothing went, and this is the new plan.
struct MemoryChangedSince: View {
    let text: String
    let id: String
    @Environment(\.amikaPalette) var palette

    var body: some View {
        Section {
            Text(text)
                .amikaFont(AmikaType.phoneBody)
                .foregroundStyle(palette.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44, alignment: .leading)
                .accessibilityIdentifier(id)
                .listRowBackground(Color(palette.surface))
        }
    }
}

/// One row of the confirm that opens to what it counts.
struct MemoryForgetList: View {
    let title: String
    let rows: [String]
    let id: String
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        Section {
            DisclosureGroup {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Text(row)
                        .amikaFont(AmikaType.phoneCallout)
                        .foregroundStyle(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } label: {
                Text(title)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier(id)
            .listRowBackground(Color(palette.surface))
        }
    }
}

/// The second heading (round 3, "the code proposes, the person disposes"): rows that may say it, nearest first, each
/// staying unless ticked. The nearest `MemoryStore.nearShown` show; a "Show N more" row opens the rest.
struct MemoryMaybeList: View {
    let title: String
    let rows: [ForgetMaybe]
    @Binding var ticked: Set<String>
    let id: String
    /// The first group: every row shows (it is the first screen), with one control that ticks or unticks them all.
    var group = false
    @State private var all = false
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        if !rows.isEmpty {
            let shown = all || group ? rows : Array(rows.prefix(MemoryStore.nearShown))
            Section {
                if group {
                    let ids = Set(rows.map(\.id))
                    let allOn = ids.isSubset(of: ticked)
                    Button {
                        if allOn { ticked.subtract(ids) } else { ticked.formUnion(ids) }
                    } label: {
                        Text(allOn ? MemoryScreenText.saysGroupUntickAll : MemoryScreenText.saysGroupTickAll)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(id + "TickAll")
                    .listRowBackground(Color(palette.surface))
                }
                ForEach(shown) { row in
                    let on = ticked.contains(row.id)
                    Button {
                        if on { ticked.remove(row.id) } else { ticked.insert(row.id) }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: AmikaSpacing.m) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(on ? Color(palette.danger) : colors.textSecondary)
                                .accessibilityHidden(true)
                            Text(row.text ?? MemoryScreenText.flaggedLine)
                                .amikaFont(AmikaType.phoneCallout)
                                .foregroundStyle(colors.text)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(MemoryScreenText.maybeLabel(row.text, ticked: on))
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                    .accessibilityIdentifier(id + "Row")
                    .listRowBackground(Color(palette.surface))
                }
                if rows.count > shown.count {
                    Button { all = true } label: {
                        Text(MemoryScreenText.showMore(rows.count - shown.count))
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier(id + "More")
                    .listRowBackground(Color(palette.surface))
                }
            } header: {
                Text(title)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(id)
            } footer: {
                Text(MemoryScreenText.maybeFooter)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// What Forget cannot promise, said under the tap (MemoryScreenText.otherWords).
struct MemoryOtherWords: View {
    @Environment(\.amikaPalette) var palette

    var body: some View {
        Text(MemoryScreenText.otherWords)
            .amikaFont(AmikaType.phoneCaption)
            .foregroundStyle(palette.colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)  // the audit: clipped otherwise (run 47731640158)
            .accessibilityIdentifier("memoryOtherWordsSheet")
    }
}

/// The screen's search: a text field in the list, as Chat's (ChatSearchField): the system search bar's placeholder
/// measured "Contrast nearly passed" in dark mode (CI run 47040633621).
struct MemorySearchField: View {
    @Binding var text: String
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        HStack(alignment: .firstTextBaseline, spacing: AmikaSpacing.xs) {
            Image(systemName: "magnifyingglass").foregroundStyle(colors.textSecondary).accessibilityHidden(true)
            TextField(MemoryScreenText.searchPrompt, text: $text,
                      prompt: Text(MemoryScreenText.searchPrompt).foregroundStyle(colors.textSecondary), axis: .vertical)
                .lineLimit(1...3).textInputAutocapitalization(.never).autocorrectionDisabled()
                .foregroundStyle(colors.text)
                .accessibilityLabel(MemoryScreenText.searchPrompt)
                .accessibilityIdentifier("memorySearch")
        }
        .amikaFont(AmikaType.phoneBody)
        .frame(minHeight: 44)
    }
}

// MARK: "She learned"

/// The "She learned" cards (MemoryLearnedCard): told by her learner after a learn call whose turn kept something,
/// shown quietly in Chat. No answer means keep. Never a notification, never a sound.
@MainActor
@Observable
final class MemoryLearnedCards {
    static let shared = MemoryLearnedCards()
    private(set) var cards: [MemoryLearnedCard] = []
    /// At most this many cards wait; an older one unanswered is kept (no answer means keep).
    static let shown = 3

    private init() { seedForUITest() }

    /// UI tests: a learn call that kept two made-up facts (`-AmikaSeedLearnedCard`). Once per launch, from the first
    /// use and again when the cards are shown (the first use can come before her memory can be opened).
    private var seeded = false
    func seedForUITest() {
        let args = ProcessInfo.processInfo.arguments
        guard !seeded, cards.isEmpty else { return }
        if args.contains("-AmikaUITest"), args.contains("-AmikaSeedLearnedCard"), let store = PhoneMemoryAccess.store() {
            seeded = true
            let said = "We spent all of Saturday sanding the canoe. My knees ache from all that kneeling."
            let now = Date().timeIntervalSince1970
            try? store.addTurn(turnId: "seed-card", userText: said, replyText: "Sounds tiring.", replyRaw: "Sounds tiring.", at: now)
            _ = try? store.learnInferred([.string("He is restoring an old canoe."), .string("His knees ache from kneeling.")],
                                         at: now, said: said, turnId: "seed-card")
            if let kept = try? store.keptBy(turnId: "seed-card"), !kept.isEmpty {
                cards = [MemoryLearnedCard(turnId: "seed-card", entries: kept)]
            }
        }
    }

    func add(_ card: MemoryLearnedCard) {
        if backIds.contains(card.turnId) { return }
        cards.removeAll { $0.turnId == card.turnId }
        cards = Array((cards + [card]).suffix(Self.shown))
    }

    func keep(_ entry: MemoryEntry, in card: MemoryLearnedCard) { answered(entry, in: card) }

    /// Forget on the card is one tap when it takes only the fact and the words it was just said in; when it would
    /// take more (another line that says it, a fact from the same words), the confirm sheet shows that first.
    private(set) var asking: (ask: MemoryForgetAsk, card: MemoryLearnedCard)?

    /// Facts whose Forget is being worked out or done off the main actor (MemoryPlanLoad): their buttons wait.
    private(set) var busy: Set<String> = []
    /// The sheet's tap is running: its buttons wait and it cannot be swiped away.
    var tapping: Bool { asking.map { busy.contains($0.ask.entry.key) } ?? false }

    /// What a card's Forget comes to, worked out off the main actor.
    private enum Step: Sendable { case gone([String: String]), ask(ForgetPlan, changed: Bool) }

    /// What the lines still shown say now that a fact went ([:]: her memory could not be read, they stay as they are).
    nonisolated private static func gone(_ store: MemoryStore, _ shown: [MemoryEntry]) -> Step {
        .gone((try? store.stillLearned(shown)) ?? [:])
    }

    /// One tap: only the fact and the words it was just said in; checked again at the tap. Changed since to a plan
    /// that takes more: nothing goes and the confirm shows it.
    nonisolated private static func oneTap(_ store: MemoryStore, key: String, plan first: ForgetPlan, shown: [MemoryEntry]) -> Step {
        var plan = first
        for _ in 0..<2 {
            switch try? store.forget(key: key, shown: plan) {
            case .changed(let now?)?:
                if now.reachesBeyond { return .ask(now, changed: true) }
                plan = now
            default:
                return gone(store, shown)
            }
        }
        return gone(store, shown)
    }

    func forget(_ entry: MemoryEntry, in card: MemoryLearnedCard) {
        guard !busy.contains(entry.key), let store = PhoneMemoryAccess.store() else { return }
        busy.insert(entry.key)
        let key = entry.key, shown = cards.flatMap(\.entries)
        MemoryPlanLoad.start({ () -> Step in
            guard let plan = try? store.forgetPlan(key: key) else { return MemoryLearnedCards.gone(store, shown) }
            if plan.reachesBeyond { return .ask(plan, changed: false) }
            return MemoryLearnedCards.oneTap(store, key: key, plan: plan, shown: shown)
        }) { [weak self] step in
            self?.landed(step, entry: entry, card: card)
        }
    }

    func confirmAsked(_ also: Set<String> = []) {
        guard let asked = asking, !busy.contains(asked.ask.entry.key), let store = PhoneMemoryAccess.store() else { return }
        let entry = asked.ask.entry, shown = asked.ask.plan, listed = asked.ask.plan.listed(also), card = asked.card
        let up = cards.flatMap(\.entries)
        busy.insert(entry.key)
        MemoryPlanLoad.start({ () -> Step in
            switch try? store.forget(key: entry.key, shown: shown, also: listed) {
            case .changed(let now?)?: return .ask(now, changed: true)  // shown again, nothing removed
            default: return MemoryLearnedCards.gone(store, up)
            }
        }) { [weak self] step in
            self?.landed(step, entry: entry, card: card)
        }
    }

    private func landed(_ step: Step, entry: MemoryEntry, card: MemoryLearnedCard) {
        busy.remove(entry.key)
        // a crisis verdict or Delete All took the card while the work ran: nothing more to show
        guard cards.contains(where: { $0.turnId == card.turnId }) else {
            if asking?.ask.entry.key == entry.key { asking = nil }
            return
        }
        switch step {
        case .gone(let lines):
            if asking?.ask.entry.key == entry.key { asking = nil }
            answered(entry, in: card)
            for i in cards.indices { cards[i].now(lines) }
            cards.removeAll { $0.entries.isEmpty }
        case .ask(let plan, let changed):
            asking = (MemoryForgetAsk(entry: entry, plan: plan, booked: PhoneMemoryAccess.booked(mentioning: plan),
                                      changed: changed), card)
        }
    }

    func keepAsked() {
        guard !tapping else { return }
        asking = nil
    }

    private func answered(_ entry: MemoryEntry, in card: MemoryLearnedCard) {
        guard let i = cards.firstIndex(where: { $0.turnId == card.turnId }) else { return }
        cards[i].answered(entry.key)
        if cards[i].entries.isEmpty { cards.remove(at: i) }
    }

    /// Delete All: no card is left.
    func clear() { cards = []; asking = nil }

    /// A crisis verdict took these turns back (BrainLearner.setOnTakenBack): their cards go, a sheet asked from one
    /// with them, and a card added late for one of them is never shown (MS-4).
    func takenBack(_ turnIds: [String]) {
        let ids = Set(turnIds)
        backIds = Array((backIds + turnIds).suffix(32))
        cards.removeAll { ids.contains($0.turnId) }
        if let asked = asking, ids.contains(asked.card.turnId) { asking = nil }
    }
    private var backIds: [String] = []
}

/// The cards, under the conversation.
struct MemoryLearnedCardsView: View {
    @State private var learned = MemoryLearnedCards.shared

    var body: some View {
        // one sheet for all the cards (a modifier on ForEach would give each card its own)
        VStack(spacing: AmikaSpacing.s) {
            ForEach(learned.cards) { card in
                MemoryLearnedCardView(card: card, learned: learned)
            }
        }
        .onAppear { learned.seedForUITest() }
        // `item:` keeps the ask on the sheet while it slides away; an `if let` inside went blank (swiftui-pro round 3).
        // Its id is the memory's key, so a new plan for the same memory stays on the same sheet (`.id(ask.shown)`).
        .sheet(item: Binding(get: { learned.asking?.ask }, set: { if $0 == nil { learned.keepAsked() } })) { ask in
            MemoryForgetSheet(ask: ask, busy: learned.tapping) { also in learned.confirmAsked(also) } keep: { learned.keepAsked() }
                .id(ask.shown)
                .interactiveDismissDisabled(learned.tapping)
        }
    }
}

struct MemoryLearnedCardView: View {
    let card: MemoryLearnedCard
    let learned: MemoryLearnedCards
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            Text(MemoryLearnedCard.title)
                .amikaFont(AmikaType.phoneCaption)
                .foregroundStyle(colors.textSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(card.entries) { entry in
                VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                    Text(MemoryLearnedCard.line(entry))
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(MemoryLearnedCard.accessibilityLabel(entry))
                        .accessibilityIdentifier("learnedFact")
                    if let mark = MemoryLearnedCard.mark(entry) {
                        Text(mark)
                            .amikaFont(AmikaType.phoneCaption)
                            .foregroundStyle(colors.textSecondary)
                            .accessibilityHidden(true)
                    }
                    HStack(spacing: AmikaSpacing.s) {
                        Button(MemoryLearnedCard.keep) { learned.keep(entry, in: card) }
                            .buttonStyle(AmikaCardButtonStyle())
                            .accessibilityLabel("\(MemoryLearnedCard.keep): \(entry.text)")
                            .accessibilityIdentifier("learnedKeep")
                        Button(MemoryLearnedCard.forget) { learned.forget(entry, in: card) }
                            .buttonStyle(AmikaCardButtonStyle())
                            .disabled(learned.busy.contains(entry.key))
                            .accessibilityLabel("\(MemoryLearnedCard.forget): \(entry.text)")
                            .accessibilityIdentifier("learnedForget")
                    }
                }
            }
        }
        .padding(AmikaSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(palette.surface), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        // a containing element of its own: an identifier on a plain stack goes down to every element in it and
        // replaces theirs ("learnedFact", "learnedForget" were never found: F-memory-2304)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("learnedCard")
    }
}
