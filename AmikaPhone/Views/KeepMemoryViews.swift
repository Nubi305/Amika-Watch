// "Keep her memory" (docs/briefs/phone-memory.md): Settings > Privacy > Export her memory / Bring her memory from a
// file, Setup's row on a fresh install (SetupViews.swift, SetupSheet.memory), and "Open in Amika" on an .amikamemory
// file from Files or the share sheet (Info.plist's exported type; AppNavigator.openFile). The file, its passphrase and
// what it holds: AmikaCore MemoryExport.swift and AmikaSeal; the words: KeepMemoryWords. Nothing here sends the file
// anywhere: they pick where it goes.
import AmikaCore
import AmikaSeal
import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension UTType {
    /// The app's own type (Info.plist UTExportedTypeDeclarations). Fixed at `app.amika.memory` on purpose, not under
    /// the bundle-id prefix: a prefixed type would differ between the free build and the paid team's build, and a
    /// file exported from one would stop matching the other (the lead's decision, round 15).
    static let amikaMemory = UTType(exportedAs: "app.amika.memory", conformingTo: .data)
}

/// The sealed file, for the system's save sheet.
struct AmikaMemoryFile: FileDocument {
    static var readableContentTypes: [UTType] { [.amikaMemory] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// A picked or opened file: its bytes, or what is wrong with it in their words.
enum PickedMemory: Sendable {
    case file(Data)
    case problem(String)

    /// Read off the main actor (review 15-5): its size and first 8 bytes first (MemoryExport.precheck), so a file
    /// far larger than any memory file, or one that is not one, is refused without reading its body.
    static func load(_ url: URL) async -> PickedMemory {
        await Task.detached(priority: .userInitiated) {
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  let handle = try? FileHandle(forReadingFrom: url) else { return .problem(KeepMemoryWords.unreadable) }
            let head = (try? handle.read(upToCount: 8)) ?? Data()
            try? handle.close()
            if let failure = MemoryExport.precheck(size: size, head: head) { return .problem(failure.description) }
            guard let data = try? Data(contentsOf: url) else { return .problem(KeepMemoryWords.unreadable) }
            return .file(data)
        }.value
    }
}

/// Her memory for an export or an import: the one her mind has open, or, before her mind is made (a fresh install
/// whose model is still downloading), the memory folder opened for this one call and closed after it.
@MainActor
enum PhoneMemoryKeeper {
    nonisolated static let sealer = CryptoMemorySealer()
    /// The app's model (AmikaPhoneApp.init): Delete All's state, and the screens an import makes stale.
    private static weak var model: PhoneModel?
    static func attach(_ model: PhoneModel) { self.model = model }

    /// An import refused because Delete All is running (KeepMemoryWords.deleteAllRunning).
    struct DeleteAllRunning: Error {}

    static var wipingAll: Bool { model?.isWipingAll ?? false }

    static func store() throws -> (store: MemoryStore, owned: Bool) {
        if let open = PhoneHerMind.shared.openStore { return (open, false) }
        do {
            return (try HerMemoryFiles.open(folder: PhoneMemoryFiles.folder(), files: PhoneProtectedFolders()), true)
        } catch where !UIApplication.shared.isProtectedDataAvailable {
            throw KeepMemoryWords.MemoryShut()  // before the first unlock: her memory's class is shut
        }
    }

    /// Runs `body` off the main thread (their passphrase's key takes about a second) on her memory.
    static func run<T: Sendable>(_ body: @escaping @Sendable (MemoryStore) throws -> T) async throws -> T {
        let opened = try Self.store()
        return try await Task.detached(priority: .userInitiated) {
            defer { if opened.owned { opened.store.close() } }
            return try body(opened.store)
        }.value
    }

    /// Their file opened with their passphrase (the slow part, before anything of hers stops; a cancel during it changes
    /// nothing), then her memory replaced with it: her mind lets go of hers first and is made again from the imported
    /// rows after (PhoneHerMind.letGo), so she answers from the file without a restart; then every screen that shows
    /// or keeps words of the old memory is cleared (PhoneModel.memoryReplaced). A memory that holds something needs
    /// `replacing`. `replacingNow` is called once it can no longer be cancelled. Refused while Delete All runs.
    static func bring(_ file: Data, passphrase: String, replacing: Bool,
                      replacingNow: @MainActor () -> Void) async throws -> (turns: Int, facts: Int) {
        if wipingAll { throw DeleteAllRunning() }
        let memory = try await Task.detached(priority: .userInitiated) {
            try MemoryExport.open(file, passphrase: passphrase, sealer: PhoneMemoryKeeper.sealer)
        }.value
        try Task.checkCancellation()
        if wipingAll { throw DeleteAllRunning() }
        if let blocked = try await run({ try $0.importBlocked(replacing: replacing) }) { throw blocked }
        try Task.checkCancellation()
        replacingNow()
        await PhoneHerMind.shared.letGo()
        defer { PhoneHerMind.shared.takeBack() }
        do {
            let got = try await run { try $0.importMemory(opened: memory, replacing: replacing) }
            model?.memoryReplaced()
            // routines: the book that came inside the file, taken out of her memory's meta into her private folder
            if let files = try? await run({ try $0.takeKeptFiles() }) { PhoneRoutines.shared.restore(files) }
            return got
        } catch let after as MemoryStore.ReplacedThenFailed {
            model?.memoryReplaced()  // committed: her memory is the file's, whatever failed after
            throw after
        }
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

/// Settings > Privacy: export and import, above Delete All. Their sheets are the app root's (AppNavigator.memorySheet).
struct KeepMemorySection: View {
    let model: PhoneModel

    var body: some View {
        let navigator = AppNavigator.shared
        Section {
            Button(KeepMemoryWords.exportTitle) {
                navigator.memoryLine = nil
                navigator.memorySheet = MemorySheet(kind: .export)
            }
            .accessibilityIdentifier("keepMemoryExport")
            Button(KeepMemoryWords.importTitle) {
                navigator.memoryLine = nil
                navigator.memorySheet = MemorySheet(kind: .bring(nil))
            }
            .accessibilityIdentifier("keepMemoryImport")
            if let line = navigator.memoryLine {
                Text(line).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("keepMemoryLine")
            }
        } footer: {
            Text(KeepMemoryWords.sectionFooter).foregroundStyle(.amikaText)
        }
    }
}

/// The import screen with its own Done, for Settings and for "Open in Amika".
struct KeepMemoryImportSheet: View {
    let opened: PickedMemory?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            KeepMemoryImportScreen(opened: opened)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("keepMemoryDone")
                    }
                }
        }
    }
}

/// Pick a file (unless "Open in Amika" brought one), type its passphrase, bring her memory back. A memory that holds
/// something is replaced only after they say so; Cancel is the default and changes nothing.
struct KeepMemoryImportScreen: View {
    @State private var file: Data?
    @State private var picking = false
    @State private var reading = false
    @State private var passphrase = ""
    @State private var stage = Stage.idle
    @State private var job: Task<Void, Never>?
    @State private var line: String?
    @State private var replace: (facts: Int, turns: Int)?

    private enum Stage { case idle, opening, replacing }

    init(opened: PickedMemory?) {
        switch opened {
        case let .file(data): _file = State(initialValue: data)
        case let .problem(words): _line = State(initialValue: words)
        case nil: break
        }
    }

    var body: some View {
        Form {
            Section {
                Button(file == nil ? "Choose the file…" : "Choose another file…") { picking = true }
                    .disabled(stage != .idle || reading)
                    .accessibilityIdentifier("keepMemoryChoose")
                if file != nil {
                    // As the export sheet's fields: its name above it, no grey placeholder (Compile 47663893395).
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Passphrase").font(.subheadline).foregroundStyle(.amikaText)
                            .fixedSize(horizontal: false, vertical: true)
                        SecureField(text: $passphrase, prompt: nil) { EmptyView() }
                            .textContentType(.password).foregroundStyle(.amikaText)
                            .frame(minHeight: AmikaSpacing.minTap)
                            .accessibilityLabel("Passphrase")
                            .accessibilityIdentifier("keepMemoryImportPassphrase")
                    }
                    Button("Bring her memory") { bring(replacing: false) }
                        .disabled(stage != .idle || passphrase.isEmpty)
                        .accessibilityIdentifier("keepMemoryBring")
                }
                if stage != .idle {
                    // Words beside the spinner (phone-amika): what is happening, not a bare wheel.
                    ProgressView(stage == .opening ? KeepMemoryWords.opening : KeepMemoryWords.replacing)
                        .accessibilityIdentifier("keepMemoryImportWorking")
                    if stage == .opening {
                        Button(KeepMemoryWords.cancel, role: .cancel) { cancel() }
                            .accessibilityIdentifier("keepMemoryImportCancel")
                    }
                }
                if let line {
                    Text(line).font(.footnote).foregroundStyle(.amikaText).accessibilityIdentifier("keepMemoryImportLine")
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(KeepMemoryWords.setupDetail).foregroundStyle(.amikaText)
                    Text(KeepMemoryWords.olderFile).foregroundStyle(.amikaText)
                        .accessibilityIdentifier("keepMemoryOlderFile")
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle("Bring her memory")
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(stage == .replacing)
        .onDisappear { if stage == .opening { cancel() } }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.amikaMemory, .data]) { result in
            guard case let .success(url) = result else { return }
            line = nil
            file = nil
            reading = true
            Task {
                let scoped = url.startAccessingSecurityScopedResource()
                let got = await PickedMemory.load(url)
                if scoped { url.stopAccessingSecurityScopedResource() }
                reading = false
                switch got {
                case let .file(data): file = data
                case let .problem(words): say(words)
                }
            }
        }
        .alert(KeepMemoryWords.replaceTitle, isPresented: Binding(get: { replace != nil }, set: { if !$0 { replace = nil } })) {
            Button(KeepMemoryWords.replaceButton, role: .destructive) { bring(replacing: true) }
            Button("Cancel", role: .cancel) { replace = nil }
        } message: {
            Text(KeepMemoryWords.replaceMessage(facts: replace?.facts ?? 0, turns: replace?.turns ?? 0))
        }
    }

    private func say(_ words: String) {
        line = words
        AccessibilityNotification.Announcement(words).post()
    }

    /// Only while their file is being opened: nothing of hers has stopped yet, so nothing changes.
    private func cancel() {
        job?.cancel()
        job = nil
        stage = .idle
    }

    private func bring(replacing: Bool) {
        guard let file else { return }
        if PhoneMemoryKeeper.wipingAll { return say(KeepMemoryWords.deleteAllRunning) }
        let phrase = passphrase
        stage = .opening
        line = nil
        job = Task {
            do {
                let got = try await PhoneMemoryKeeper.bring(file, passphrase: phrase, replacing: replacing) { stage = .replacing }
                passphrase = ""
                self.file = nil
                say(KeepMemoryWords.imported(turns: got.turns, facts: got.facts))
            } catch is CancellationError {
                return  // Cancel: the screen is as it was
            } catch MemoryExport.Failure.notEmpty(let facts, let turns) {
                replace = (facts, turns)  // the file and passphrase wait for their answer
            } catch is PhoneMemoryKeeper.DeleteAllRunning {
                say(KeepMemoryWords.deleteAllRunning)
            } catch is MemoryStore.ReplacedThenFailed {
                passphrase = ""
                self.file = nil  // it came in: bringing it again is not the way on
                say(KeepMemoryWords.replacedThenFailed)
            } catch {
                say(KeepMemoryWords.failed(error))
            }
            stage = .idle
            job = nil
        }
    }
}

/// Two passphrase fields, then the save sheet. A cancelled save leaves this sheet open with what they typed.
struct KeepMemoryExportSheet: View {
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
                // The title is the form's first row, where it wraps: in the bar between Cancel and Export it was cut
                // short at both sizes (Compile 47661727192, "Text clipped" on 'Export her memory').
                Section {
                    Text("Export her memory").font(.title2.bold()).foregroundStyle(.amikaText)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                Section {
                    // Each field's name above it in the text colour, and no placeholder: a grey placeholder on the white
                    // row measured 2.21:1 (Compile 47663893395) and "Passphrase again" was cut off in its 21 pt row
                    // (47661727192). The field keeps its name for VoiceOver.
                    field("Passphrase", $passphrase, id: "keepMemoryPassphrase")
                    field("Passphrase again", $again, id: "keepMemoryPassphraseAgain")
                } footer: {
                    // The note until they type; never "too short" before they have typed anything (phone-amika).
                    Text(KeepMemoryWords.exportFooter(passphrase: passphrase, again: again)).foregroundStyle(.amikaText)
                }
                Section {
                    // Never greyed out for a passphrase not yet right: a tap says what is missing instead. The grey
                    // Export failed contrast, by name at the largest size and with no element at the default size,
                    // where the audit then measured Settings' texts behind the sheet (Compile 47685011626).
                    Button { seal() } label: {
                        Text("Export").frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                    }
                    .disabled(working)
                    .accessibilityIdentifier("keepMemoryExportConfirm")
                    // Cancel in the form in the text colour, not in the bar: the bar's pink Cancel on its glass failed
                    // contrast at the largest size (Compile 47677600093).
                    Button { dismiss() } label: {
                        Text(KeepMemoryWords.cancel).foregroundStyle(.amikaText)
                            .frame(maxWidth: .infinity, minHeight: AmikaSpacing.minTap)
                    }
                    .accessibilityIdentifier("keepMemoryExportCancel")
                }
                if working {
                    ProgressView(KeepMemoryWords.sealing).accessibilityIdentifier("keepMemoryExportWorking")
                }
                if let failure {
                    Text(failure).foregroundStyle(.amikaText).accessibilityIdentifier("keepMemoryExportFailure")
                }
            }
            .amikaScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .fileExporter(isPresented: $saving, document: file, contentType: .amikaMemory,
                          defaultFilename: KeepMemoryWords.fileName) { result in
                file = nil
                switch result {
                case .success:
                    passphrase = ""
                    again = ""
                    done(KeepMemoryWords.exported())
                    dismiss()
                case .failure(let error as CocoaError) where error.code == .userCancelled:
                    break  // they closed the save sheet: this one stays, their passphrase typed, for another try
                case let .failure(error):
                    fail(KeepMemoryWords.failed(error))
                }
            }
        }
    }

    private func field(_ name: String, _ text: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // Not hidden from VoiceOver: hidden, the audit still judged it as a node with no element and could not
            // measure it (Compile 47671026585's one element-less contrast failure).
            Text(name).font(.subheadline).foregroundStyle(.amikaText).fixedSize(horizontal: false, vertical: true)
            // No placeholder at all (an empty prompt was an empty text node the audit could not measure, Compile
            // 47668466235), and the field's name said to VoiceOver outright (it had none there).
            SecureField(text: text, prompt: nil) { EmptyView() }
                .textContentType(.newPassword).foregroundStyle(.amikaText)
                .frame(minHeight: AmikaSpacing.minTap)
                .accessibilityLabel(name)
                .accessibilityIdentifier(id)
        }
    }

    private func fail(_ words: String) {
        failure = words
        AccessibilityNotification.Announcement(words).post()  // phone-amika: the failure is announced, not only shown
    }

    private func seal() {
        if let problem = KeepMemoryWords.problem(passphrase: passphrase, again: again) {
            fail(problem)  // shown under the form and said to VoiceOver; nothing is sealed
            return
        }
        working = true
        failure = nil
        let phrase = passphrase
        let files = PhoneRoutines.shared.exportFiles()  // routines: their routines travel inside the sealed file
        Task {
            do {
                let data = try await PhoneMemoryKeeper.run { try $0.exportMemory(passphrase: phrase, sealer: PhoneMemoryKeeper.sealer, files: files) }
                file = AmikaMemoryFile(data: data)
                saving = true
            } catch {
                fail(KeepMemoryWords.failed(error))
            }
            working = false
        }
    }
}
