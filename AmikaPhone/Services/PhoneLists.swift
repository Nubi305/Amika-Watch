// docs/briefs/errands.md step 2: their lists, kept in her memory store on this iPhone as facts of kind `list` (the
// lead's ruling): gone with Delete All, shown in the memory view (MemoryListsSection), and never in her prompt or
// recall (MemoryStore.facts and recall leave them out). AmikaCore HandsLists decides everything (the closed grammar,
// the crisis vet, the yes before a clear); this only reads and writes the store.
//
// Checked: the decisions and the store's side, in AmikaCore HandsListsErrandsTests and amika-brain
// test_memory_lists.py (Linux). Not measured: on a real iPhone.
import Foundation
import AmikaCore

@MainActor
enum PhoneMemoryLists {
    /// Their lists as the store holds them now, for one turn's decision (AmikaCore reads a snapshot, not the store).
    static func snapshot() -> HandsListSnapshot {
        guard let store = PhoneMemoryAccess.store(), let facts = try? store.listFacts() else { return HandsListSnapshot() }
        return HandsListSnapshot(HandsLists.lists(from: facts))
    }

    /// One list action of a reply, written to her memory store; false when the store could not be reached or written.
    static func apply(_ action: HandsReply.Action) -> Bool {
        guard let store = PhoneMemoryAccess.store() else { return false }
        do {
            switch action {
            case .listAdd(let list, let items):
                for item in items {
                    _ = try store.learn(key: HandsLists.key(list: list, item: item), kind: HandsLists.kind, text: item)
                }
            case .listRemove(let list, let items):
                for item in items { _ = try store.retire(key: HandsLists.key(list: list, item: item)) }
            case .listClear(let list):
                for fact in try store.listFacts() where HandsLists.listName(ofKey: fact.key) == list {
                    _ = try store.retire(key: fact.key)
                }
            default:
                return true
            }
            return true
        } catch {
            return false
        }
    }
}
