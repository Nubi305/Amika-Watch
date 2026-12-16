// Amika on the Mac's stage: the same alive face as the Watch and the iPhone (Shared/AliveAvatar.swift, D-27): natural
// blinks, breath, sway, and her mouth following her voice (VoiceMouth, fed by MacPlayer). Reduce Motion, Low Power
// and the frame rate are AliveDirector's decisions (AmikaCore). With the private art pack (fetched from the Bridge,
// MacArt.swift) she is drawn from it; without one, AmikaAvatar falls back to the drawn face, alive.
import SwiftUI
import AmikaCore

struct MacFace: View {
    let state: PetState
    var size: CGFloat = 200

    /// The share of the box her picture fills. Breath scales her about the pivot near her chin, sway turns her about
    /// it and a happy bounce lifts her by up to 4.6% of her size (AliveDirector): drawn at the full box, the top of her
    /// head left the window (seen on the person's Mac, 2026-12-16). The margin is the room those moves need.
    static let fill = CGFloat(MacCompanionLayout.faceFill)

    var body: some View {
        AmikaAvatar(state: state, size: size * Self.fill)
            .frame(width: size, height: size, alignment: .bottom)
    }
}
