// Amika on the Mac's stage: the same alive face as the Watch and the iPhone (Shared/AliveAvatar.swift, D-27): natural
// blinks, breath, sway, and her mouth following her voice (VoiceMouth, fed by MacPlayer). Reduce Motion, Low Power
// and the frame rate are AliveDirector's decisions (AmikaCore). The private art pack is not read on the Mac yet:
// AmikaAvatar falls back to the drawn face, alive.
import SwiftUI
import AmikaCore

struct MacFace: View {
    let state: PetState
    var size: CGFloat = 200

    var body: some View {
        AmikaAvatar(state: state, size: size)
    }
}
