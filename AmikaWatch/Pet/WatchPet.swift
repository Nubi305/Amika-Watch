// Amika Pet on the Watch: which state she shows, and the snapshot the complication reads (spec 4.3, 17.7).
import Foundation
import WidgetKit
import AmikaCore

extension WatchViewModel {
    /// What the face on Home and Talk shows. `-AmikaPetState <state>` pins it for screenshots.
    var petState: PetState {
        if let forced = PetDebug.forcedState { return forced }
        _ = petClock  // re-read after the 10 s outcome window ends
        let now = Date()
        return PetState.derive(talk: talk.state, jobs: petJobs, approvals: petApprovals,
                               quietHours: settings.quietHours.contains(now, calendar: .current), lastOutcome: petOutcome, now: now,
                               wakeWordArmed: AlwaysListeningEngine.shared.isListening)  // D-007: listening for her name
    }

    /// Call when Talk, the digest, jobs or approvals change: records how a turn ended and refreshes the complication
    /// (at most 4 reloads an hour, only on a visible change: spec 17.7).
    func publishPet() {
        let now = Date()
        // A spoken reply ends in the mood the Bridge sent (M4 emotion -> avatar_state); a failed turn is sad.
        let ended = PetOutcome.after(previous: petPreviousTalk, now: talk.state, at: now)
        if let outcome = ended?.success == true ? PetOutcome.after(reply: petReplyAvatar, at: now) : ended {
            petOutcome = outcome
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(PetState.outcomeWindow))
                self?.petClock = Date()
                self?.publishPet()
            }
        }
        petPreviousTalk = PetTalkPhase(talk.state)
        let received = digestUpdatedAt ?? now
        let snapshot = PetSnapshot(state: petState, digest: digest.map { ComplicationDigest(push: $0, receivedAt: received) },
                                   approvals: petApprovals, updatedAt: now)
        PetStore.write(snapshot, quietHours: settings.quietHours)
        if petReloadGuard.shouldReload(digestId: snapshot.reloadKey, timeZone: .current, clock: .preferred(), now: now) {
            WidgetCenter.shared.reloadTimelines(ofKind: PetStore.complicationKind)
        }
    }
}
