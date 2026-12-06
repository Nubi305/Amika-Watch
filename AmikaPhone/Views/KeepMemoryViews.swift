// "Keep her memory" (docs/briefs/phone-memory.md): Settings > Privacy > Export her memory / Bring her memory from a
// file, and one row in Setup on a fresh install. The file, its passphrase and what it holds: AmikaCore
// MemoryExport.swift; the words: KeepMemoryWords. Nothing here sends the file anywhere: he picks where it goes.
import AmikaCore
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// "Amika memory.amikamemory": no declared type, so Files shows it by its extension (and any file can be picked).
    static let amikaMemory = UTType(filenameExtension: KeepMemoryWords.fileExtension, conformingTo: .data) ?? .data
}

/// The sealed file, for the system's save sheet.
struct AmikaMemoryFile: FileDocument {
    static var readableContentTypes: [UTType] { [.amikaMemory, .data] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Her memory for an export or an import: the one her mind has open, or, before her mind is made (a fresh install
/// whose model is still downloading), the memory folder opened for this one call and closed after it.
@MainActor
enum PhoneMemoryKeeper {
    static func store() throws -> (store: MemoryStore, owned: Bool) {
        #if canImport(MindLlama)
        if let open = PhoneHerMind.shared.openStore { return (open, false) }
        #endif
        return (try HerMemoryFiles.open(folder: PhoneMemoryFiles.folder(), files: PhoneProtectedFolders()), true)
    }

    /// Runs `body` off the main thread (the passphrase's key takes about a second) on her memory.
    static func run<T: Sendable>(_ body: @escaping @Sendable (MemoryStore) throws -> T) async throws -> T {
        let opened = try Self.store()
        return try await Task.detached(priority: .userInitiated) {
            defer { if opened.owned { opened.store.close() } }
            return try body(opened.store)
        }.value
    }
}

/// Settings > Privacy: export and import, above Delete All.
struct KeepMemorySection: View {
    let model: PhoneModel
    @State private var exporting = false
    @State private var importing = false
    @State private var line: String?
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        Section {
            Button(KeepMemoryWords.exportTitle) { line = nil; exporting = true }
                .accessibilityIdentifier("keepMemoryExport")
            Button(KeepMemoryWords.importTitle) { line = nil; importing = true }
                .accessibilityIdentifier("keepMemoryImport")
            if let line {
                Text(line).font(.footnote).foregroundStyle(Color(palette.text)).accessibilityIdentifier("keepMemoryLine")
            }
        } footer: {
            Text(KeepMemoryWords.sectionFooter).foregroundStyle(.amikaText)
        }
        .listRowBackground(Color(palette.surface))
        .sheet(isPresented: $exporting) { KeepMemoryExportSheet { line = $0 } }
        .keepMemoryImport(isPresented: $importing) { line = $0 }
    }
}

/// Setup: one row while her memory on this iPhone is empty (a fresh install); gone once she knows anything.
struct KeepMemorySetupRow: View {
    let model: PhoneModel
    @State private var empty = false
    @State private var importing = false
    @State private var line: String?

    var body: some View {
        Group {
            if empty || line != nil {
                VStack(alignment: .leading, spacing: 4) {
                    Button(KeepMemoryWords.setupTitle) { line = nil; importing = true }
                        .accessibilityIdentifier("keepMemorySetupImport")
                    Text(line ?? KeepMemoryWords.setupDetail).font(.footnote).foregroundStyle(.amikaText)
                }
            }
        }
        .task { empty = await Self.isEmpty() }
        .keepMemoryImport(isPresented: $importing) { said in
            line = said
            Task { empty = await Self.isEmpty() }
        }
    }

    static func isEmpty() async -> Bool {
        let held = try? await PhoneMemoryKeeper.run { try $0.counts() }
        return held.map { $0.turns == 0 && $0.facts == 0 } ?? false  // shut (before his first unlock): no row yet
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
                let data = try await PhoneMemoryKeeper.run { try $0.exportMemory(passphrase: phrase) }
                file = AmikaMemoryFile(data: data)
                saving = true
            } catch {
                failure = KeepMemoryWords.failed(error)
            }
            working = false
        }
    }
}

extension View {
    /// Pick a file, type its passphrase, bring her memory back; a memory that holds something is replaced only after
    /// he says so. `said` gets the line to show.
    func keepMemoryImport(isPresented: Binding<Bool>, said: @escaping (String) -> Void) -> some View {
        modifier(KeepMemoryImport(picking: isPresented, said: said))
    }
}

private struct KeepMemoryImport: ViewModifier {
    @Binding var picking: Bool
    let said: (String) -> Void
    @State private var data: Data?
    @State private var asking = false
    @State private var passphrase = ""
    @State private var replace: (facts: Int, turns: Int)?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $picking, allowedContentTypes: [.amikaMemory, .data]) { result in
                guard case let .success(url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard let read = try? Data(contentsOf: url) else { return said(KeepMemoryWords.failed(CocoaError(.fileReadUnknown))) }
                data = read
                passphrase = ""
                asking = true
            }
            .alert("Her memory's passphrase", isPresented: $asking) {
                SecureField("Passphrase", text: $passphrase).accessibilityIdentifier("keepMemoryImportPassphrase")
                Button("Bring her memory") { bring(replacing: false) }
                Button("Cancel", role: .cancel) { forget() }
            }
            .alert(KeepMemoryWords.replaceTitle, isPresented: Binding(get: { replace != nil }, set: { if !$0 { replace = nil } })) {
                Button(KeepMemoryWords.replaceButton, role: .destructive) { bring(replacing: true) }
                Button("Cancel", role: .cancel) { forget() }  // the default: nothing changes
            } message: {
                Text(KeepMemoryWords.replaceMessage(facts: replace?.facts ?? 0, turns: replace?.turns ?? 0))
            }
    }

    private func bring(replacing: Bool) {
        guard let file = data else { return }
        let phrase = passphrase
        Task {
            do {
                let got = try await PhoneMemoryKeeper.run { try $0.importMemory(file, passphrase: phrase, replacing: replacing) }
                forget()
                said(KeepMemoryWords.imported(turns: got.turns, facts: got.facts))
            } catch let MemoryExport.Failure.notEmpty(facts, turns) {
                replace = (facts, turns)  // the file and passphrase are kept for his answer
            } catch {
                forget()
                said(KeepMemoryWords.failed(error))
            }
        }
    }

    private func forget() {
        data = nil
        passphrase = ""
        replace = nil
    }
}
