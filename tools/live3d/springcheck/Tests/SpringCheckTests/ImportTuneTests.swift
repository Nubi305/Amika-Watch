import Foundation
import Testing
import Live3DTune
import AmikaCore

// review-52 MUST 1: the import keeps a file untuned only when it has no long springs. A file the 3D engine cannot load
// is refused (the old model stays); the tuner stops at its time budget and on cancellation. Made-up test data (D-009).

@Suite("Import tune: refuse what the 3D engine cannot load") struct ImportTuneTests {
    func humanoid() throws -> Data { try Data(contentsOf: URL(fileURLWithPath: testHumanoid)) }

    /// The GLB with its JSON changed by `edit`, the binary chunk kept.
    func rewritten(_ glb: Data, _ edit: (inout [String: Any]) -> Void) throws -> Data {
        let file = try GLBFile.parse(glb)
        var root = try #require(try JSONSerialization.jsonObject(with: file.json) as? [String: Any])
        edit(&root)
        var json = try JSONSerialization.data(withJSONObject: root)
        while json.count % 4 != 0 { json.append(0x20) }
        var bin = file.bin ?? Data()
        while bin.count % 4 != 0 { bin.append(0) }
        var out = Data()
        func u32(_ v: Int) { var x = UInt32(v).littleEndian; withUnsafeBytes(of: &x) { out.append(contentsOf: $0) } }
        u32(0x4654_6C67); u32(2); u32(12 + 8 + json.count + (bin.isEmpty ? 0 : 8 + bin.count))
        u32(json.count); u32(0x4E4F_534A); out.append(json)
        if !bin.isEmpty { u32(bin.count); u32(0x004E_4942); out.append(bin) }
        return out
    }

    @Test func thePlaceholderIsTuned() async throws {
        // A debug build tuning beside other suites can pass the import's 20 s; the budget here only bounds the test.
        guard case .tuned(let r) = await Live3DImportTune.run(try humanoid(), budget: 600) else {
            Issue.record("not tuned"); return
        }
        #expect(r.complete && r.passingAfter >= r.passingBefore)
    }

    @Test func aModelWithNoSpringsIsKeptUntuned() async throws {
        let bare = try rewritten(try humanoid()) { root in
            var ext = root["extensions"] as? [String: Any] ?? [:]
            ext["VRMC_springBone"] = nil
            root["extensions"] = ext
            root["extensionsUsed"] = (root["extensionsUsed"] as? [String])?.filter { $0 != "VRMC_springBone" }
        }
        guard case .untuned = await Live3DImportTune.run(bare) else { Issue.record("not kept untuned"); return }
    }

    @Test func aModelTheEngineCannotLoadIsRefused() async throws {
        // No VRMC_vrm extension: a plain glTF, which VRMKit will not read as a VRM.
        let plain = try rewritten(try humanoid()) { root in
            var ext = root["extensions"] as? [String: Any] ?? [:]
            ext["VRMC_vrm"] = nil
            root["extensions"] = ext
        }
        guard case .refused(.unloadable) = await Live3DImportTune.run(plain) else { Issue.record("kept"); return }
        // And bytes that are no GLB at all.
        guard case .refused = await Live3DImportTune.run(Data("not a model".utf8)) else { Issue.record("kept"); return }
    }

    @Test func theBudgetStopsTheGridAndKeepsTheBestSoFar() async throws {
        let r = try await SpringTuner.tune(try humanoid(), budget: 0)
        #expect(!r.complete)
        #expect(r.passingAfter >= r.passingBefore)
    }

    @Test func cancellingStopsTheTuner() async throws {
        let data = try humanoid()
        let task = Task { await Live3DImportTune.run(data) }
        task.cancel()
        guard case .cancelled = await task.value else { Issue.record("not cancelled"); return }
    }
}
