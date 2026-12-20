// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// "Import Her 3D Model" (docs/briefs/live-3d.md, round 3, item 1). The person makes her real model privately in VRoid
// Studio and exports VRM 1.0; Settings > Appearance > "Import Her 3D Model…" picks the .vrm in Files. Off the main
// thread, AmikaCore VRMModelCheck reads it as a hostile file could be written (sizes, chunk lengths, accessors,
// texture headers, triangles, VRM 1.0, the talking and blinking expressions), then Live3DTune's spring tuner tunes her
// hair and clothes against MOTION_SPEC. Only then is it kept: in Application Support/Her3DModel, excluded from backup,
// with complete file protection (unreadable while the iPhone is locked). It becomes the 3D look (Live3DModel.url).
// A refusal changes nothing and says why in one sentence.
//
// Her model is private (D-009): it is never committed, never in a test, never sent anywhere. Nothing here talks to the
// Watch or the network, and nothing about the file (its name, its size) is logged. "Remove Her 3D Model" and Delete
// All (DeleteAll.Store.her3DModel) delete it.
import Foundation
import Observation
import UniformTypeIdentifiers
import AmikaCore
import Live3DTune

enum Her3DModelText {
    static let importTitle = "Import Her 3D Model…"
    static let removeTitle = "Remove Her 3D Model"
    static let checking = "Checking her model…"
    static let tuning = "Tuning her hair and clothes…"
    static let removed = "Her 3D model is removed. The 3D look shows the stand-in again."
    static let unreadable = "That file couldn't be read. Nothing was changed."
    static let notSaved = "Her model couldn't be saved on this iPhone. Nothing was changed."
    static let unloadable = "That VRM file passed the first checks but Amika's 3D engine can't load it. Nothing was changed."

    /// The result of an import, with the spring tuner's before and after counts.
    static func imported(name: String?, before: Int, after: Int, of total: Int) -> String {
        let who = name.map { "“\($0)” is" } ?? "Her model is"
        guard total > 0 else { return "\(who) in. It has no long hair or clothes to tune." }
        return "\(who) in. Her hair and clothes pass \(before) of \(total) motion checks as made, \(after) of \(total) "
            + "after tuning."
    }
}

/// The file types the picker offers: .vrm (a VRM is a GLB), and plain data for a file with no type.
enum Her3DModelTypes {
    static let all: [UTType] = [UTType(filenameExtension: "vrm", conformingTo: .data), UTType(filenameExtension: "glb")]
        .compactMap { $0 } + [.data]
}

enum Her3DModelFiles {
    /// Application Support/Her3DModel, made excluded from backup with complete protection.
    static func folder() throws -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var folder = base.appendingPathComponent("Her3DModel", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.complete])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        return folder
    }

    /// Her model, when one is kept.
    static var kept: URL? {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("Her3DModel/her.vrm")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Writes the checked, tuned model in place of any kept one, whole or not at all.
    static func keep(_ data: Data) throws {
        let folder = try folder()
        let staged = folder.appendingPathComponent("her-staged.vrm")
        try? FileManager.default.removeItem(at: staged)
        try data.write(to: staged, options: [.atomic, .completeFileProtection])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var stagedURL = staged
        try stagedURL.setResourceValues(values)
        let target = folder.appendingPathComponent("her.vrm")
        if FileManager.default.fileExists(atPath: target.path) {
            _ = try FileManager.default.replaceItemAt(target, withItemAt: staged)
        } else {
            try FileManager.default.moveItem(at: staged, to: target)
        }
    }

    static func deleteAll() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: base.appendingPathComponent("Her3DModel", isDirectory: true))
        // Debug builds' recorded clip (Live3DClip.swift, UI tests only): frames of the stand-in, gone with her model.
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: documents.appendingPathComponent("live3d-clip", isDirectory: true))
        // Debug builds' tuned test rig (Live3DModel.tunedRig), and earlier builds' tuned sample: gone with the rest.
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        for name in (try? FileManager.default.contentsOfDirectory(atPath: caches.path)) ?? []
        where name.hasPrefix(Live3DModel.tunedRigPrefix) || name.hasPrefix(Live3DModel.earlierTunedPrefix) {
            try? FileManager.default.removeItem(at: caches.appendingPathComponent(name))
        }
    }
}

@MainActor
@Observable
final class Her3DModel {
    static let shared = Her3DModel()

    private(set) var kept: Bool
    private(set) var working: String?
    /// The last import's or removal's sentence, for Settings.
    private(set) var lastResult: String?
    /// Bumped whenever the kept model changes, so the 3D look reloads.
    private(set) var revision = 0
    /// Bumped by Remove and Delete All: an import that started before does not keep what it checked.
    private var generation = 0
    /// The import running, so Remove and Delete All can stop its tuner.
    private var importTask: Task<Result<(Data, SpringTuner.Result?, VRMModelCheck.Summary), Her3DImportFailure>, Never>?

    private init() { kept = Her3DModelFiles.kept != nil }

    /// The file the person picked in Files. Reads it (security-scoped), checks and tunes it off the main thread, keeps
    /// it, or changes nothing and says why.
    func importModel(from url: URL) async {
        guard working == nil else { return }
        working = Her3DModelText.checking
        defer { working = nil }
        let started = generation
        let task: Task<Result<(Data, SpringTuner.Result?, VRMModelCheck.Summary), Her3DImportFailure>, Never> = Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            // One bounded read (VRMModelCheck, never mapped); the bytes checked are the bytes tuned and kept.
            let summary: VRMModelCheck.Summary, data: Data
            do {
                let checked = try VRMModelCheck.check(fileAt: url)
                data = checked.data
                summary = checked.summary
            } catch let problem as VRMModelCheck.Problem {
                return .failure(.refused(VRMModelCheck.sentence(problem)))
            } catch {
                return .failure(.refused(Her3DModelText.unreadable))
            }
            await MainActor.run { Her3DModel.shared.working = Her3DModelText.tuning }
            // The tuner rebuilds the model for each grid point, within a time budget. Only a model with no long springs
            // is kept untuned; one the 3D engine cannot load is refused, and the old model stays (review-52).
            switch await Live3DImportTune.run(Data(data)) {
            case .tuned(let tuned): return .success((tuned.tuned, tuned, summary))
            case .untuned: return .success((Data(data), nil, summary))
            case .refused: return .failure(.refused(Her3DModelText.unloadable))
            case .cancelled: return .failure(.cancelled)
            }
        }
        importTask = task
        let outcome = await task.value
        importTask = nil
        guard generation == started else { return }
        switch outcome {
        case .failure(.refused(let sentence)):
            lastResult = sentence
        case .failure(.cancelled):
            break
        case .success(let (data, tuned, summary)):
            do {
                try await Task.detached(priority: .userInitiated) { try Her3DModelFiles.keep(data) }.value
            } catch {
                lastResult = Her3DModelText.notSaved
                return
            }
            guard generation == started else { Her3DModelFiles.deleteAll(); return }
            kept = true
            revision += 1
            lastResult = Her3DModelText.imported(name: summary.name, before: tuned?.passingBefore ?? 0,
                                                 after: tuned?.passingAfter ?? 0, of: tuned?.before.count ?? 0)
        }
    }

    func remove() {
        deleteAll()
        lastResult = Her3DModelText.removed
    }

    /// Delete All and Remove: her model goes, and an import in flight keeps nothing.
    func deleteAll() {
        generation += 1
        importTask?.cancel()
        Her3DModelFiles.deleteAll()
        kept = false
        revision += 1
        lastResult = nil
    }
}

enum Her3DImportFailure: Error {
    case refused(String)
    case cancelled
}
