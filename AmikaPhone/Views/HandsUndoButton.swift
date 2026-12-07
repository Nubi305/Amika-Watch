// Round 30 (the lead's Undo bars): the Undo button on her reply line in Chat, for the 10 s after her hands booked or
// cancelled something (PhoneHands.canUndo). Shown only beside the line that reported that act (PhoneHands.undoableLine),
// and gone when the 10 s end or his next turn begins. Its one call is PhoneModel.undoHands, which calls
// PhoneHands.undo() and shows her line. Checked: AmikaPhoneUITests/PhoneHandsUITests (macOS CI). Not compiled on Linux.
import SwiftUI
import AmikaCore

struct HandsUndoButton: View {
    let model: PhoneModel
    let line: String
    /// Round 30b: the turn id of her line (the turn door), so the undo is filed as that turn's.
    var turnId: String? = nil

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if PhoneHands.shared.undoableLine == line, PhoneHands.shared.canUndo(now: context.date) {
                Button("Undo") { Task { await model.undoHands(undoing: turnId) } }
                    .buttonStyle(.bordered)
                    .frame(minHeight: AmikaSpacing.minTap)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("Undo what Amika just did")
                    .accessibilityIdentifier("handsUndo")
            }
        }
    }
}
