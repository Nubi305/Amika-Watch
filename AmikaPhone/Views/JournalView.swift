// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import SwiftUI
import UIKit
import AmikaCore

/// Our Story (docs/STORY.md): the Journal screen, opened from Home. Entries come from the Bridge (GET /journal); a postcard, when the
/// user's own ComfyUI made one, is fetched into memory only (never saved to Photos or disk).
@MainActor
@Observable
final class JournalModel {
    private(set) var entries: [JournalEntry] = []
    private(set) var postcards: [String: UIImage] = [:]
    private(set) var loaded = false
    private(set) var error: String?
    private(set) var writing = false
    private(set) var retentionDays = JournalSettings.defaultRetentionDays
    /// `-AmikaUITest`: one seeded entry, no Bridge.
    let uiTestMode = JournalModel.seeded
    nonisolated static var seeded: Bool { ProcessInfo.processInfo.arguments.contains("-AmikaUITest") }

    func refresh(_ client: () throws -> BridgeClient) async {
        if uiTestMode {
            entries = [JournalEntry.sample]
            loaded = true
            return
        }
        do {
            let bridge = try client()
            entries = try await bridge.journal(days: 30).entries
            error = nil
            if let settings = try? await bridge.journalSettings() { retentionDays = settings.retentionDays }
            for entry in entries where entry.postcard == .ready && postcards[entry.date] == nil {
                if let data = try? await bridge.journalPostcard(date: entry.date), let image = UIImage(data: data) {
                    postcards[entry.date] = image
                }
            }
        } catch let failure as BridgeError {
            error = failure.userMessage
        } catch {
            self.error = "Bridge offline - Check Mac is on"
        }
        loaded = true
    }

    /// POST /journal/run answers 202 at once (the model can take a minute): then GET /journal every few seconds
    /// until the page for that date is new or newer, or the wait runs out (the page then shows on the next refresh).
    func writeNow(_ client: () throws -> BridgeClient) async {
        guard !uiTestMode else { return }
        writing = true
        defer { writing = false }
        do {
            let started = try await client().runJournal()
            let before = entries.first { $0.date == started.date }?.createdAt
            for _ in 0..<JournalText.pollAttempts {
                try await Task.sleep(for: JournalText.pollInterval)
                await refresh(client)
                if let page = entries.first(where: { $0.date == started.date }), page.createdAt != before { return }
            }
        } catch is CancellationError {
            return
        } catch let failure as BridgeError {
            error = failure.userMessage
        } catch {
            self.error = "Bridge offline - Check Mac is on"
        }
    }

    func setRetention(_ days: Int, _ client: () throws -> BridgeClient) async {
        let previous = retentionDays
        retentionDays = days
        guard !uiTestMode else { return }
        do {
            retentionDays = try await client().updateJournalSettings(JournalSettings(retentionDays: days)).retentionDays
        } catch let failure as BridgeError {
            retentionDays = previous
            error = failure.userMessage
        } catch {
            retentionDays = previous
            self.error = "Bridge offline - Check Mac is on"
        }
    }
}

/// Opens Our Story from Home. Not a sixth tab: on iPhone a sixth tab moves Settings into "More" (docs/STORY.md).
struct JournalHomeRow: View {
    @Bindable var model: PhoneModel
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            Label("Our Story", systemImage: "book.closed.fill")
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44)
        }
        // The card style of Home's approvals and Sparks buttons above it (palette text on palette surface,
        // contrast-tested), not the system .bordered style: system button styles clipped their label at the largest
        // text size elsewhere (D-161), and this row is the one on screen only at Home's furthest scroll, where run
        // 47329011475's text-clipped audit found an unnamed clipped text.
        .buttonStyle(AmikaCardButtonStyle())
        .accessibilityIdentifier("journalButton")
        .accessibilityHint("Opens your journal with Amika")
        .sheet(isPresented: $open) {
            // Closed by swiping down or VoiceOver's escape gesture; the grabber says so. No Done button: the toolbar
            // one fails the Dynamic Type audit and AmikaButton's glass style fails contrast on light (CI, 2026-12-02).
            JournalView(model: model)
                .presentationDragIndicator(.visible)
        }
    }
}

struct JournalView: View {
    @Bindable var model: PhoneModel
    @State private var journal = JournalModel()
    @Environment(\.amikaPalette) var palette

    var body: some View {
        NavigationStack {
            List {
                if let error = journal.error, !journal.entries.isEmpty {
                    Banner(.warning, title: "Showing the last pages", message: error, actionTitle: "Retry") {
                        Task { await journal.refresh(model.client) }
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
                switch ListScreenState.journal(loaded: journal.loaded, error: journal.error, count: journal.entries.count) {
                case .loading:
                    ForEach(0..<2, id: \.self) { _ in
                        SkeletonRow().listRowSeparator(.hidden).listRowBackground(Color.clear)
                    }
                case .error(let message):
                    Banner(.error, title: "Couldn't load your story", message: message, actionTitle: "Retry") {
                        Task { await journal.refresh(model.client) }
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                case .empty:
                    EmptyState(symbol: "book.closed.fill", title: JournalText.emptyTitle, message: JournalText.emptyMessage,
                               actionTitle: journal.writing ? nil : JournalText.writeNow) {
                        Task { await journal.writeNow(model.client) }
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                case .items:
                    ForEach(journal.entries) { entry in
                        JournalEntryCard(entry: entry, postcard: journal.postcards[entry.date])
                            .listRowBackground(Color(palette.surface))
                    }
                }
                if journal.writing {
                    Text(JournalText.writing)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(palette.colors.textSecondary)
                        .listRowBackground(Color.clear)
                }
                Section {
                    NavigationLink {
                        JournalRetentionView(model: model, journal: journal)
                    } label: {
                        LabeledContent {
                            Text(JournalSettings.label(journal.retentionDays))
                                .amikaFont(AmikaType.phoneBody)
                                .foregroundStyle(palette.colors.textSecondary)
                        } label: {
                            Text(JournalText.keepPagesTitle)
                                .amikaFont(AmikaType.phoneBody)
                                .foregroundStyle(palette.colors.text)
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("journalRetention")
                    .listRowBackground(Color(palette.surface))
                } footer: {
                    Text(JournalText.keepPagesFooter)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(palette.colors.textSecondary)
                }
            }
            .amikaScreenBackground()
            .refreshable { await journal.refresh(model.client) }
            .task { await journal.refresh(model.client) }
            .navigationTitle("Our Story")
        }
    }
}

/// How long pages are kept (GET/POST /journal/settings; the Bridge deletes older pages in its nightly purge).
struct JournalRetentionView: View {
    @Bindable var model: PhoneModel
    let journal: JournalModel
    @Environment(\.amikaPalette) var palette

    var body: some View {
        List {
            Section {
                ForEach(JournalSettings.retentionChoices, id: \.self) { days in
                    Button {
                        Task { await journal.setRetention(days, model.client) }
                    } label: {
                        HStack {
                            Text(JournalSettings.label(days))
                                .amikaFont(AmikaType.phoneBody)
                                .foregroundStyle(palette.colors.text)
                            Spacer()
                            if journal.retentionDays == days {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(palette.colors.text)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(journal.retentionDays == days ? .isSelected : [])
                    .accessibilityIdentifier("journalKeep-\(days)")
                    .listRowBackground(Color(palette.surface))
                }
            } footer: {
                Text(JournalText.keepPagesFooter)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(palette.colors.textSecondary)
            }
        }
        .amikaScreenBackground()
        .navigationTitle(JournalText.keepPagesTitle)
    }
}

struct JournalEntryCard: View {
    let entry: JournalEntry
    let postcard: UIImage?
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            if JournalText.showsTitle(entry) {
                Text(JournalText.dateLine(entry.date))
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
            }
            Text(JournalText.showsTitle(entry) ? entry.title : JournalText.dateLine(entry.date))
                .amikaFont(AmikaType.phoneHeadline)
                .foregroundStyle(colors.text)
                .accessibilityIdentifier("journal-title-\(entry.date)")
            if let postcard {
                Image(uiImage: postcard)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: AmikaSpacing.m, style: .continuous))
                    .accessibilityLabel("Postcard of the day")
            }
            ForEach(Array(entry.sentences.enumerated()), id: \.offset) { _, sentence in
                Text(sentence.text)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if entry.sentences.isEmpty {
                Text(entry.text)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(colors.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let counts = JournalText.countsLine(entry.counts) {
                Text(counts)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let line = JournalText.postcardLine(entry.postcard) {
                Text(line)
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(colors.textSecondary)
            }
            Text(JournalText.sourceLine(entry))
                .amikaFont(AmikaType.phoneCaption)
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, AmikaSpacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(JournalText.accessibilityLabel(entry))
        .accessibilityIdentifier("journal-entry-\(entry.date)")
    }
}
