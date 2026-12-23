// She calls for attention (docs/briefs/alive-phone.md, step 3; AmikaCore AttentionCall, TouchReply `.call`). With the
// app open, a line of hers that rings (speaks-first within the budget, or a reminder due) brings her to the front:
// she walks home along her band (HomeWander.callHome), comes close, smiles and waves (the pack's wave clip when it
// has one), while Home's bubble says the line (it is filed into Chat as it rings: SpeaksFirstPhone.fileRung). In a
// care episode she stays calm (TouchReply). With the app closed it is the notification it was; everywhere's work
// gives that notification her face.
import Foundation
import AmikaCore

@MainActor
enum PhoneAttention {
    /// Something of hers rang with the app open (Notifications' willPresent).
    static func rang(identifier: String, thread: String) {
        guard AttentionCall.calls(identifier: identifier, thread: thread) else { return }
        call()
    }

    static func call(at date: Date = Date()) {
        // In the care episode (not only the hold: review-64 MUST 1) she does not come close or wave: no call at all.
        guard !SpeaksFirstPhone.careEpisode(at: date) else { return }
        AliveCue.touch(.call, at: date)
        AliveCue.gesture(.greeting, at: date)
        AliveCue.show(at: date.addingTimeInterval(1.8))  // to them first, then to her line on Home, and back to them
        AmikaLog.app.info("alive-phone: she calls for attention")
    }

    #if DEBUG
    /// `-AmikaUITestCall` (HomeAttentionUITests): 8 s after Home shows, a line of hers as if it rang now (no
    /// notification in a UI test), and her call.
    static func uiTestCall(model: PhoneModel) async {
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestCall") else { return }
        try? await Task.sleep(for: .seconds(8))
        let now = Date()
        model.addHerRungLines([(id: "uitest-call", text: "Your tea break is now. Come and stretch with me?", at: now)])
        call(at: now)
    }
    #endif
}
