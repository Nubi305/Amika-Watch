// Her turn's memory and model on the phone's own store and governor: phone-memory's MemoryStore and phone-mind's
// MindGovernor already have the signatures BrainStoreMemory and BrainMindModel are written against.

extension MemoryStore: BrainMemoryBackend {}
extension MemoryRecall: BrainRecallShape {}
extension MemoryTurn: BrainStoredTurnShape {}
extension MindGovernor: BrainMindBackend {}
