// Her turn's model on the phone's own governor: phone-mind's MindGovernor already has the signatures BrainMindModel is
// written against. (Her memory is MemoryStoreBrainMemory, BrainMemoryStore.swift: D-352.)

extension MindGovernor: BrainMindBackend {
    /// Her talk reply's own ticket (crash-hunt, review-62 SHOULD 2): `stop(_:)` with it cuts that reply only.
    public func talkTicket() -> MindTicket? { ticket() }
}
