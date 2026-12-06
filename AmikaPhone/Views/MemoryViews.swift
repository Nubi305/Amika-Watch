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

    func forget(_ entry: MemoryEntry) {
        guard let store = PhoneMemoryAccess.store(), let gone = try? store.forget(key: entry.key) else { return }
        undo.hold(gone, now: now)
        refresh()
        // Chat, her history and the learn queue hear of it through the store (PhoneForget.listen).
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(MemoryScreenText.undoSeconds))
            guard !Task.isCancelled, let self else { return }
            self.undo.expire(now: self.now)
            PhoneForget.expire()
        }
    }

    /// The confirm's words, counted before anything is deleted (the lines of talk beyond the fact's own turns).
    func forgetMessage(_ entry: MemoryEntry) -> String {
        let mentions = (try? PhoneMemoryAccess.store()?.forgetPreview(key: entry.key)) ?? 0
        return MemoryScreenText.forgetMessage(mentions: mentions)
    }

    func undoForget() {
        guard let store = PhoneMemoryAccess.store(), let gone = undo.take(now: now) else { return }
        expiry?.cancel()
        try? store.restore(gone)
        PhoneForget.undo(gone)
        refresh()
    }

    @discardableResult
    func fix(_ entry: MemoryEntry, to text: String) -> Bool {
        guard let store = PhoneMemoryAccess.store(), (try? store.fix(key: entry.key, text: text)) == true else { return false }
        refresh()
        return true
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
    @State private var confirming: MemoryEntry?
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
                        Text(MemoryScreenText.forgotten)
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
                                Button(MemoryScreenText.forget, role: .destructive) { confirming = entry }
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
        .confirmationDialog(MemoryScreenText.forgetTitle, isPresented: Binding(get: { confirming != nil },
                                                                               set: { if !$0 { confirming = nil } }),
                            titleVisibility: .visible, presenting: confirming) { entry in
            Button(MemoryScreenText.forget, role: .destructive) { memory.forget(entry) }
                .accessibilityIdentifier("memoryForgetConfirm")
        } message: { entry in
            Text(memory.forgetMessage(entry))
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
    @State private var confirming = false
    @Environment(\.dismiss) private var dismiss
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
                    if memory.fix(entry, to: text) { dismiss() }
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
                    confirming = true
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
        .confirmationDialog(MemoryScreenText.forgetTitle, isPresented: $confirming, titleVisibility: .visible) {
            Button(MemoryScreenText.forget, role: .destructive) {
                memory.forget(entry)
                dismiss()
            }
            .accessibilityIdentifier("memoryForgetConfirm")
        } message: {
            Text(memory.forgetMessage(entry))
        }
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

    private init() {
        // UI tests: a learn call that kept two made-up facts (`-AmikaSeedLearnedCard`).
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-AmikaUITest"), args.contains("-AmikaSeedLearnedCard"), let store = PhoneMemoryAccess.store() {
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
        cards.removeAll { $0.turnId == card.turnId }
        cards = Array((cards + [card]).suffix(Self.shown))
    }

    func keep(_ entry: MemoryEntry, in card: MemoryLearnedCard) { answered(entry, in: card) }

    func forget(_ entry: MemoryEntry, in card: MemoryLearnedCard) {
        if let store = PhoneMemoryAccess.store(), let gone = try? store.forget(key: entry.key) {
            Task { await PhoneMemoryAccess.forgot(gone) }
        }
        answered(entry, in: card)
    }

    private func answered(_ entry: MemoryEntry, in card: MemoryLearnedCard) {
        guard let i = cards.firstIndex(where: { $0.turnId == card.turnId }) else { return }
        cards[i].answered(entry.key)
        if cards[i].entries.isEmpty { cards.remove(at: i) }
    }

    /// Delete All: no card is left.
    func clear() { cards = [] }
}

/// The cards, under the conversation.
struct MemoryLearnedCardsView: View {
    @State private var learned = MemoryLearnedCards.shared

    var body: some View {
        ForEach(learned.cards) { card in
            MemoryLearnedCardView(card: card, learned: learned)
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
