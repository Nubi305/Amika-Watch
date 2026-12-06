import Foundation
import Testing
@testable import AmikaCore

// BrainMindModel on phone-mind's own MindGovernor over its test engine (RecordingMindEngine): her turn reads the
// governor's tokens, and a barge-in while the reply is in the engine cancels the engine.

@Suite("Her turn on the real MindGovernor") struct BrainMindRealTests {
    private func model(_ governor: MindGovernor, prefix: Int) -> BrainMindModel<MindGovernor> {
        BrainMindModel(governor, prefixCount: prefix) { messages, prefix in
            MindRequest(messages: messages.map { MindMessage(role: $0.role, content: $0.content) }, prefixCount: prefix, sampling: .her(seed: 7))
        }
    }

    @Test func herTurnRunsOnTheGovernor() async throws {
        let engine = RecordingMindEngine()
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        let brainModel = model(MindGovernor(engine: engine), prefix: persona.prefixMessages)
        let session = BrainSession(persona: persona, memory: ReplayMemory(restored: []), model: brainModel, maxTurns: 12) {
            BrainClock(year: 2026, month: 12, day: 3, hour: 8)
        }
        let got = await session.turn("Morning!", context: "[Context: time 08:00]")
        #expect(got.segments.map(\.text).joined(separator: " ") == "t1 t2 t3")
        #expect((brainModel.last?.stop).map { $0 == .end } == true)
        #expect(engine.calls.contains(.reply(.gpu)))
    }

    /// Barge-in: her turn's task is cancelled while the reply is still in the engine; the engine is cancelled.
    @Test func cancellingTheTurnStopsTheEngine() async throws {
        let engine = RecordingMindEngine()
        engine.holdOnGPU = true
        let brainModel = model(MindGovernor(engine: engine), prefix: 1)
        let task = Task { for try await _ in brainModel.stream([BrainMessage(role: "user", content: "sing")]) {} }
        for _ in 0..<60_000 where !engine.calls.contains(.reply(.gpu)) { try await Task.sleep(nanoseconds: 10_000_000) }
        task.cancel()
        for _ in 0..<60_000 where brainModel.last == nil { try await Task.sleep(nanoseconds: 10_000_000) }
        #expect(engine.calls.contains(.cancel))
        #expect((brainModel.last?.stop).map { $0 == .stopped } == true)
    }
}
