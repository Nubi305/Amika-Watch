// "Keep her memory" (docs/briefs/phone-memory.md): Settings > Privacy > Export her memory / Bring her memory from a
// file, Setup's row on a fresh install (SetupViews.swift, SetupSheet.memory), and "Open in Amika" on an .amikamemory
// file from Files or the share sheet (Info.plist's exported type; AppNavigator.openFile). The file, its passphrase and
// what it holds: AmikaCore MemoryExport.swift and AmikaSeal; the words: KeepMemoryWords. Nothing here sends the file
// anywhere: he picks where it goes.
import AmikaCore
import AmikaSeal
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// The app's own type (Info.plist UTExportedTypeDeclarations, the same identifier in every Amika install, so the
    /// free install and a TestFlight one side by side both open it).
    static let amikaMemory = UTType(exportedAs: "app.amika.memory", conformingTo: .data)
}

/// The sealed file, for the system's save sheet.
struct AmikaMemoryFile: FileDocument {
    static var readableContentTypes: [UTType] { [.amikaMemory] }
    var data: Data
    init(data: Data) { self.data = data }

    /// A picked or opened file's bytes, unless it is larger than any memory file (MemoryExport.largestFile): that
    /// one is not read at all.
    static func read(_ url: URL) -> Data? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= MemoryExport.largestFile else { return nil }
        return try? Data(contentsOf: url)
    }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Her memory for an export or an import: the one her mind has open, or, before her mind is made (a fresh install
/// whose model is still downloading), the memory folder opened for this one call and closed after it.
@MainActor
enum PhoneMemoryKeeper {
    nonisolated static let sealer = CryptoMemorySealer()

    static func store() throws -> (store: MemoryStore, owned: Bool) {
        if let open = PhoneHerMind.shared.openStore { return (open, false) }
        return (try HerMemoryFiles.open(folder: PhoneMemoryFiles.folder(), files: PhoneProtectedFolders()), true)
    }

    /// Runs `body` off the main thread (his passphrase's key takes about a second) on her memory.
    static func run<T: Sendable>(_ body: @escaping @Sendable (MemoryStore) throws -> T) async throws -> T {
        let opened = try Self.store()
        return try await Task.detached(priority: .userInitiated) {
            defer { if opened.owned { opened.store.close() } }
            return try body(opened.store)
        }.value
    }

    /// His file opened with his passphrase (the slow part, before anything of hers stops), then her memory replaced
    /// with it: her mind lets go of hers first and is made again from the imported rows after (PhoneHerMind.letGo),
    /// so she answers from the file without a restart. A memory that holds something needs `replacing`.
    static func bring(_ file: Data, passphrase: String, replacing: Bool) async throws -> (turns: Int, facts: Int) {
        let memory = try await Task.detached(priority: .userInitiated) {
            try MemoryExport.open(file, passphrase: passphrase, sealer: PhoneMemoryKeeper.sealer)
        }.value
        if let blocked = try await run({ try $0.importBlocked(replacing: replacing) }) { throw blocked }
        await PhoneHerMind.shared.letGo()
        defer { PhoneHerMind.shared.takeBack() }
        return try await run { try $0.importMemory(opened: memory, replacing: replacing) }
    }

    /// Setup's row: only while her memory here is empty (KeepMemoryWords.showsInSetup); not while it is shut.
    static func showsInSetup() async -> Bool {
        guard let held = try? await run({ try $0.counts() }) else { return false }
        return KeepMemoryWords.showsInSetup(turns: held.turns, facts: held.facts)
    }
}

/// Setup's row, styled as its other rows: shown only while her memory here is empty; its button opens
/// SetupSheet.memory (SetupCard's one sheet).
struct KeepMemorySetupRow: View {
    @State private var shown = false
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        Group {
            if shown {
                VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                    Label {
                        Text(KeepMemoryWords.setupTitle)
                            .amikaFont(AmikaType.phoneHeadline)
                            .foregroundStyle(palette.colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "minus.circle").foregroundStyle(palette.colors.text).accessibilityHidden(true)
                    }
                    .accessibilityAddTraits(.isHeader)
                    Text(KeepMemoryWords.setupDetail)
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(palette.colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("setupLine-memory")
                    CardSecondaryButton(title: "Choose the file…") { PhoneSetup.shared.sheet = .memory }
                        .accessibilityIdentifier("setupAction-memory")
                }
            }
        }
        .task(id: PhoneSetup.shared.sheet) { shown = await PhoneMemoryKeeper.showsInSetup() }
    }
}

/// Settings > Privacy: export and import, above Delete All.
struct KeepMemorySection: View {
    let model: PhoneModel
    @State private var exporting = false
    @State private var importing = false
    @State private var line: String?

    var body: some View {
        Section {
            Button(KeepMemoryWords.exportTitle) { line = nil; exporting = true }
                .accessibilityIdentifier("keepMemoryExport")
            Button(KeepMemoryWords.importTitle) { line = nil; importing = true }
                .accessibilityIdentifier("keepMemoryImport")
            if let line {
                Text(line).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("keepMemoryLine")
            }
        } footer: {
            Text(KeepMemoryWords.sectionFooter).foregroundStyle(.amikaText)
        }
        .sheet(isPresented: $exporting) { KeepMemoryExportSheet { line = $0 } }
        .sheet(isPresented: $importing) { KeepMemoryImportSheet(file: nil) }
    }
}

/// The import screen with its own Done, for Settings and for "Open in Amika".
struct KeepMemoryImportSheet: View {
    let file: Data?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            KeepMemoryImportScreen(file: file)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("keepMemoryDone")
                    }
                }
        }
    }
}

/// Pick a file (unless "Open in Amika" brought one), type its passphrase, bring her memory back. A memory that holds
/// something is replaced only after he says so; Cancel is the default and changes nothing.
struct KeepMemoryImportScreen: View {
    @State private var file: Data?
    @State private var picking = false
    @State private var passphrase = ""
    @State private var working = false
    @State private var line: String?
    @State private var replace: (facts: Int, turns: Int)?

    init(file: Data?) { _file = State(initialValue: file) }

    var body: some View {
        Form {
            Section {
                Button(file == nil ? "Choose the file…" : "Choose another file…") { picking = true }
                    .accessibilityIdentifier("keepMemoryChoose")
                if file != nil {
                    SecureField("Passphrase", text: $passphrase)
                        .textContentType(.password)
                        .accessibilityIdentifier("keepMemoryImportPassphrase")
                    Button("Bring her memory") { bring(replacing: false) }
                        .disabled(working || passphrase.isEmpty)
                        .accessibilityIdentifier("keepMemoryBring")
                }
                if working { ProgressView() }
                if let line {
                    Text(line).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("keepMemoryImportLine")
                }
            } footer: {
                Text(KeepMemoryWords.setupDetail).foregroundStyle(.amikaText)
            }
            }
        .amikaScreenBackground()
        .navigationTitle("Bring her memory")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.amikaMemory, .data]) { result in
            guard case let .success(url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            line = nil
            file = AmikaMemoryFile.read(url)
            if file == nil { line = MemoryExport.Failure.notAMemoryFile.description }
        }
        .alert(KeepMemoryWords.replaceTitle, isPresented: Binding(get: { replace != nil }, set: { if !$0 { replace = nil } })) {
            Button(KeepMemoryWords.replaceButton, role: .destructive) { bring(replacing: true) }
            Button("Cancel", role: .cancel) { replace = nil }
        } message: {
            Text(KeepMemoryWords.replaceMessage(facts: replace?.facts ?? 0, turns: replace?.turns ?? 0))
        }
    }

    private func bring(replacing: Bool) {
        guard let file else { return }
        let phrase = passphrase
        working = true
        line = nil
        Task {
            do {
                let got = try await PhoneMemoryKeeper.bring(file, passphrase: phrase, replacing: replacing)
                passphrase = ""
                self.file = nil
                line = KeepMemoryWords.imported(turns: got.turns, facts: got.facts)
            } catch MemoryExport.Failure.notEmpty(let facts, let turns) {
                replace = (facts, turns)  // the file and passphrase wait for his answer
            } catch {
                line = KeepMemoryWords.failed(error)
            }
            working = false
        }
    }
}

/// Two passphrase fields, then the save sheet.
private struct KeepMemoryExportSheet: View {
    let done: (String) -> Void
    @State private var passphrase = ""
    @State private var again = ""
    @State private var working = false
    @State private var file: AmikaMemoryFile?
    @State private var saving = false
    @State private var failure: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Passphrase", text: $passphrase).textContentType(.newPassword)
                        .accessibilityIdentifier("keepMemoryPassphrase")
                    SecureField("Passphrase again", text: $again).textContentType(.newPassword)
                        .accessibilityIdentifier("keepMemoryPassphraseAgain")
                } footer: {
                    Text(failure ?? KeepMemoryWords.problem(passphrase: passphrase, again: again) ?? KeepMemoryWords.passphraseNote)
                        .foregroundStyle(.amikaText)
                }
                if working { ProgressView() }
            }
            .amikaScreenBackground()
            .navigationTitle("Export her memory")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Export") { seal() }
                        .disabled(working || KeepMemoryWords.problem(passphrase: passphrase, again: again) != nil)
                        .accessibilityIdentifier("keepMemoryExportConfirm")
                }
            }
            .fileExporter(isPresented: $saving, document: file, contentType: .amikaMemory,
                          defaultFilename: KeepMemoryWords.fileName) { result in
                passphrase = ""
                again = ""
                if case .success = result { done(KeepMemoryWords.exported()) }
                file = nil
                dismiss()
            }
        }
    }

    private func seal() {
        working = true
        failure = nil
        let phrase = passphrase
        Task {
            do {
                let data = try await PhoneMemoryKeeper.run { try $0.exportMemory(passphrase: phrase, sealer: PhoneMemoryKeeper.sealer) }
                file = AmikaMemoryFile(data: data)
                saving = true
            } catch {
                failure = KeepMemoryWords.failed(error)
            }
            working = false
        }
    }
}
