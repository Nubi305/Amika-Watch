// docs/briefs/errands.md step 2: their lists in the memory view. They live in her memory store (facts of kind `list`)
// but are not memories of their life, so they have their own section: each list with its items; swipe an item to
// remove it. Delete All takes them with the rest. Not measured: on a real iPhone.
import SwiftUI
import AmikaCore

struct MemoryListsSection: View {
    @State private var lists: [String: [String]] = [:]
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        ForEach(lists.keys.sorted(), id: \.self) { name in
            Section {
                ForEach(lists[name] ?? [], id: \.self) { item in
                    Text(item)
                        .amikaFont(AmikaType.phoneBody)
                        .foregroundStyle(colors.text)
                        .frame(minHeight: 44, alignment: .leading)
                        .listRowBackground(Color(palette.surface))
                        .swipeActions {
                            Button("Remove", role: .destructive) {
                                _ = PhoneMemoryLists.apply(.listRemove(list: name, items: [item]))
                                load()
                            }
                        }
                }
            } header: {
                Text("Your \(name) list").foregroundStyle(.amikaText)
            }
            .accessibilityIdentifier("memoryList-\(name)")
        }
        .onAppear(perform: load)
    }

    private func load() { lists = PhoneMemoryLists.snapshot().all }
}
