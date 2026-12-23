// Round 3, her own notes on the memory screen: what she will bring up, when, and whether they asked or she offered;
// swipe to Forget. Delete All takes them with the rest. Not measured: on a real iPhone.
import SwiftUI
import AmikaCore

struct MemoryNotesSection: View {
    /// Loaded by the memory screen when it appears (MemoryView's task).
    @Binding var notes: [HerNote]
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        if !notes.isEmpty {
            Section {
                ForEach(notes) { note in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.about)
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Text((note.source == .asked ? "You asked · " : "She offered · ")
                             + note.raiseAt.formatted(date: .abbreviated, time: .shortened))
                            .amikaFont(AmikaType.phoneCaption)
                            .foregroundStyle(colors.textSecondary)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .listRowBackground(Color(palette.surface))
                    .swipeActions {
                        Button("Forget", role: .destructive) { forget(note) }
                    }
                    .accessibilityAction(named: "Forget") { forget(note) }
                }
            } header: {
                Text("She'll bring up").foregroundStyle(colors.text)
            }
            .accessibilityIdentifier("memoryNotes")
        }
    }

    private func forget(_ note: HerNote) {
        PhoneHerNotes.forget(note.id)
        notes = PhoneHerNotes.shown()
    }
}
