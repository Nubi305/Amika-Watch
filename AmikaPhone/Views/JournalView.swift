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
    /// `-AmikaUITest`: one seeded entry, no Bridge.
    let uiTestMode = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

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
            for entry in entries where entry.postcard == .ready && postcards[entry.date] == nil {
                if let data = try? await bridge.journalPostcard(date: entry.date), let image = UIImage(data: data) {
                    postcards[entry.date] = image
                }
            }
        } catch let failure as BridgeError {
            error = failure.userMessage
        } catch {
            self.error = "Bridge offline - Check PC is on"
        }
        loaded = true
    }

    func writeNow(_ client: () throws -> BridgeClient) async {
        guard !uiTestMode else { return }
        writing = true
        defer { writing = false }
        do {
            _ = try await client().runJournal()
            await refresh(client)
        } catch let failure as BridgeError {
            error = failure.userMessage
        } catch {
            self.error = "Bridge offline - Check PC is on"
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
        .buttonStyle(.bordered)
        .tint(.primary)  // full-contrast text (the app tint is a light pink)
        .accessibilityIdentifier("journalButton")
        .accessibilityHint("Opens your journal with Amika")
        .sheet(isPresented: $open) { JournalView(model: model, showsDone: true) }
    }
}

struct JournalView: View {
    @Bindable var model: PhoneModel
    var showsDone = false
    @State private var journal = JournalModel()
    @Environment(\.amikaPalette) var palette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if showsDone {
                    // Not a toolbar "Done": the system bar button does not scale with Dynamic Type (CI audit).
                    AmikaButton("Done", kind: .secondary, fullWidth: false) { dismiss() }
                        .accessibilityIdentifier("journalDone")
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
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
            }
            .amikaScreenBackground()
            .refreshable { await journal.refresh(model.client) }
            .task { await journal.refresh(model.client) }
            .navigationTitle("Our Story")
        }
    }
}

struct JournalEntryCard: View {
    let entry: JournalEntry
    let postcard: UIImage?
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            Text(JournalText.dateLine(entry.date))
                .amikaFont(AmikaType.phoneCaption)
                .foregroundStyle(colors.textSecondary)
            Text(entry.title)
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
