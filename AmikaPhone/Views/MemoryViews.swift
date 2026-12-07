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
        seeded = store
        return store
    }

    /// The confirm for a Forget of `entry` (MemoryForgetSheet), worked out before anything is deleted.
    static func ask(_ entry: MemoryEntry) -> MemoryForgetAsk? {
        guard let plan = try? store()?.forgetPlan(key: entry.key) else { return nil }
        return MemoryForgetAsk(entry: entry, plan: plan, booked: booked(mentioning: plan))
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
    private(set) var loaded = false
    /// Her memory could not be opened (before the first unlock since the phone started).
    private(set) var unavailable = false
    private(set) var undo = MemoryUndo()
    /// How many things the last Forget removed ("Removed 3.").
    private(set) var removed = 1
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
        loaded = true
    }

    /// The confirm's tap: forgets only what `ask` showed. When that changed since (a learn call landed, a second
    /// Forget, Delete All), nothing goes and the new confirm comes back to show (nil: nothing to ask any more).
    @discardableResult
    func forget(_ ask: MemoryForgetAsk, also: Set<String> = []) -> MemoryForgetAsk? {
        guard let store = PhoneMemoryAccess.store(),
              let outcome = try? store.forget(key: ask.entry.key, shown: ask.plan, also: ask.plan.listed(also)) else { return nil }
        guard case .forgotten(let gone) = outcome else {
            refresh()
            return PhoneMemoryAccess.ask(ask.entry)
        }
        undo.hold(gone, now: now)
        removed = gone.removed
        refresh()
        // Chat, her history and the learn queue hear of it through the store (PhoneForget.listen).
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(MemoryScreenText.undoSeconds))
            guard !Task.isCancelled, let self else { return }
            self.undo.expire(now: self.now)
            PhoneForget.expire()
        }
        return nil
    }

    /// The confirm, worked out before anything is deleted (MemoryStore.forgetPlan): every line and fact the tap
    /// removes, and what stays that mentions it, booked reminders, alarms and timers among them (D-434: never cancelled).
    func ask(_ entry: MemoryEntry) -> MemoryForgetAsk? { PhoneMemoryAccess.ask(entry) }

    func undoForget() {
        guard let store = PhoneMemoryAccess.store(), let gone = undo.take(now: now) else { return }
        expiry?.cancel()
        try? store.restore(gone)
        PhoneForget.undo(gone)
        refresh()
    }

    /// The Fix confirm, worked out before anything changes (MemoryStore.fixPlan): the other things she remembers
    /// that state the old words and the lines that say them, which go (MS-2). nil: nothing to fix.
    func fixAsk(_ entry: MemoryEntry, to text: String) -> MemoryFixAsk? {
        guard let store = PhoneMemoryAccess.store(), let plan = try? store.fixPlan(key: entry.key, text: text) else { return nil }
        return MemoryFixAsk(entry: entry, plan: plan)
    }

    /// The Fix's tap: changes only what `ask` showed. When that changed since, nothing changes and the new confirm
    /// comes back (`.again`); `.done` once fixed, `.gone` when nothing is held under it any more.
    enum FixTap { case done, again(MemoryFixAsk), gone }
    func fix(_ ask: MemoryFixAsk, also: Set<String> = []) -> FixTap {
        let listed = also.intersection(ask.plan.maybe.map(\.id))
        guard let store = PhoneMemoryAccess.store(),
              let outcome = try? store.fix(key: ask.entry.key, text: ask.plan.text, shown: ask.plan, also: listed) else { return .gone }
        refresh()
        switch outcome {
        case .fixed: return .done
        case .changed(let now?): return .again(MemoryFixAsk(entry: ask.entry, plan: now))
        case .changed(nil): return .gone
        }
    }

    /// The screen went away: what Undo held is dropped for good.
    func leave() {
        expiry?.cancel()
        undo.expire(now: now, force: true)
        PhoneForget.expire()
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
    @State private var asking: MemoryForgetAsk?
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
                    Text(MemoryScreenText.undoNote)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(colors.textSecondary)
                        .accessibilityIdentifier("memoryUndoNote")
                }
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
                                Button(MemoryScreenText.forget, role: .destructive) { asking = memory.ask(entry) }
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
        .task { memory.refresh() }
        .onDisappear { memory.leave() }
        .sheet(item: $asking) { ask in
            MemoryForgetSheet(ask: ask) { also in
                asking = memory.forget(ask, also: also)
            } keep: { asking = nil }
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
    @State private var asking: MemoryForgetAsk?
    @State private var forgetting = false
    @State private var fixing: MemoryFixAsk?
    @State private var fixed = false
    @Environment(\.dismiss) private var dismiss

    private func fixTap(_ ask: MemoryFixAsk, also: Set<String> = []) {
        switch memory.fix(ask, also: also) {
        case .done, .gone:
            if fixing == nil { dismiss() } else { fixed = true; fixing = nil }
        case .again(let now):
            fixing = now
        }
    }
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        List {
            Section {
                MemoryFactRow(entry: entry, group: group)
                    .listRowBackground(Color(palette.surface))
            }
            Section {
                TextField(MemoryScreenText.fixTitle, text: $text, axis: .vertical)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("memoryFixField")
                    .listRowBackground(Color(palette.surface))
                Button(MemoryScreenText.fixSave) {
                    // one tap when it changes only this fact; asked first when it changes more (MS-2)
                    guard let ask = memory.fixAsk(entry, to: text) else { return }
                    if ask.plan.reachesBeyond { fixing = ask } else { fixTap(ask) }
                }
                .buttonStyle(AmikaCardButtonStyle())
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text == entry.text)
                .accessibilityIdentifier("memoryFixSave")
                .listRowBackground(Color.clear)
            } header: {
                Text(MemoryScreenText.fix)
                    .amikaFont(AmikaType.phoneHeadline)
                    .foregroundStyle(colors.text)
            } footer: {
                Text(MemoryScreenText.fixFooter)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
            }
            Section {
                Button(role: .destructive) {
                    asking = memory.ask(entry)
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
        .onAppear { text = entry.text }
        // the fact's screen goes once the sheet has (two dismissals at once can leave one undone)
        .sheet(item: $asking, onDismiss: {
            guard forgetting else { return }
            forgetting = false
            dismiss()
        }) { ask in
            MemoryForgetSheet(ask: ask) { also in
                // what changed since the sheet comes back in a new sheet; forgotten, the fact's screen goes
                if let again = memory.forget(ask, also: also) { asking = again } else { forgetting = true; asking = nil }
            } keep: { asking = nil }
        }
        .sheet(item: $fixing, onDismiss: {
            guard fixed else { return }
            fixed = false
            dismiss()
        }) { ask in
            MemoryFixSheet(ask: ask) { also in fixTap(ask, also: also) } keep: { fixing = nil }
        }
    }
}

/// One Fix that changes more than the fact, asked (MS-2): the new words, and every other thing she remembers and
/// every line that states the old ones, each list opened from its row before the tap.
struct MemoryFixAsk: Identifiable {
    let entry: MemoryEntry
    let plan: FixPlan
    var id: String { entry.key + "\u{1F}" + plan.text }
}

struct MemoryFixSheet: View {
    let ask: MemoryFixAsk
    let change: (Set<String>) -> Void
    let keep: () -> Void
    @State private var ticked: Set<String> = []
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        let plan = ask.plan
        NavigationStack {
            List {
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
                MemoryMaybeList(title: MemoryScreenText.fixMaybeTitle, rows: plan.maybe, ticked: $ticked, id: "memoryFixMaybe")
                Section {
                    Button { change(ticked) } label: {
                        Text(MemoryScreenText.fixSheetGo)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier("memoryFixConfirm")
                    .listRowBackground(Color(palette.surface))
                    Button(action: keep) {
                        Text(MemoryScreenText.fixSheetKeep)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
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
    var id: String { entry.key }
}

struct MemoryForgetSheet: View {
    let ask: MemoryForgetAsk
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
                MemoryMaybeList(title: MemoryScreenText.maybeTitle, rows: plan.maybe, ticked: $ticked, id: "memoryForgetMaybe")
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
                        Text(MemoryScreenText.forgetSheetGo)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(Color(palette.danger))
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier("memoryForgetConfirm")
                    .listRowBackground(Color(palette.surface))
                    // in the list, not the toolbar: the toolbar's button measured clipped (run 47731640158)
                    Button(action: keep) {
                        Text(MemoryScreenText.forgetSheetKeep)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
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
    @State private var all = false
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        if !rows.isEmpty {
            let shown = all ? rows : Array(rows.prefix(MemoryStore.nearShown))
            Section {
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

    func forget(_ entry: MemoryEntry, in card: MemoryLearnedCard) {
        if let ask = PhoneMemoryAccess.ask(entry), ask.plan.reachesBeyond {
            asking = (ask, card)
            return
        }
        forgetNow(entry, in: card)
    }

    func confirmAsked(_ also: Set<String> = []) {
        guard let asked = asking, let store = PhoneMemoryAccess.store() else { asking = nil; return }
        switch (try? store.forget(key: asked.ask.entry.key, shown: asked.ask.plan, also: asked.ask.plan.listed(also))) {
        case .forgotten?:
            asking = nil
            answered(asked.ask.entry, in: asked.card)
        case .changed(_?)?:
            // what it removes changed since the sheet: shown again, nothing removed
            asking = PhoneMemoryAccess.ask(asked.ask.entry).map { ($0, asked.card) }
        default:
            asking = nil
            answered(asked.ask.entry, in: asked.card)
        }
    }

    func keepAsked() { asking = nil }

    private func forgetNow(_ entry: MemoryEntry, in card: MemoryLearnedCard) {
        // Chat, her history and the learn queue hear of it through the store (PhoneForget.listen). One tap: only the
        // fact and the words it was just said in (forget(_:in:) asked first otherwise); checked again at the tap.
        var plan = PhoneMemoryAccess.ask(entry)?.plan
        for _ in 0..<2 {
            guard let shown = plan, let store = PhoneMemoryAccess.store(),
                  let outcome = try? store.forget(key: entry.key, shown: shown) else { break }
            switch outcome {
            case .forgotten, .changed(nil):
                break
            case .changed(let now?):
                if now.reachesBeyond {
                    asking = (MemoryForgetAsk(entry: entry, plan: now, booked: PhoneMemoryAccess.booked(mentioning: now)), card)
                    return
                }
                plan = now
                continue
            }
            break
        }
        answered(entry, in: card)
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
        .sheet(isPresented: Binding(get: { learned.asking != nil }, set: { if !$0 { learned.keepAsked() } })) {
            if let ask = learned.asking?.ask {
                MemoryForgetSheet(ask: ask) { also in learned.confirmAsked(also) } keep: { learned.keepAsked() }
            }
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
                            .accessibilityLabel("\(MemoryLearnedCard.forget): \(entry.text)")
                            .accessibilityIdentifier("learnedForget")
                    }
                }
            }
        }
        .padding(AmikaSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(palette.surface), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityIdentifier("learnedCard")
    }
}
