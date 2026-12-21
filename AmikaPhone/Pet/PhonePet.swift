// Amika Pet on the iPhone: the Home stage's state, the iPhone widgets' snapshot, and the Live Activity that runs during
// Talk and while helper jobs run (steal list #7, #19), now PhoneHerActivity's (everywhere step 3).
import ActivityKit
import Foundation
import WidgetKit
import AmikaCore
import UIKit

extension PhoneModel {
    var petState: PetState {
        if let forced = PetDebug.forcedState { return forced }
        _ = petClock
        let now = Date()
        return PetState.derive(talk: petTalk, jobs: petJobs, approvals: petApprovals,
                               quietHours: settings.quietHours.contains(now, calendar: .current), lastOutcome: petOutcome, now: now)
    }

    var petTalk: PetTalkPhase { petPhone.phase }

    /// Watch audio arrived (a new turn, or a barge-in while she speaks).
    func petAudioArrived() {
        guard petPhone.phase != .listening else { return }
        petPhone.audioArrived()
        publishPet()
    }

    /// Crash-hunt: no words of hers after StillThinking.after seconds puts on her thinking look; her first words or
    /// the turn's end take it off (only that look: one a voice turn put on stays).
    func petStillThinking(_ on: Bool) {
        if on { petPhone.stillThinking() } else { petPhone.stillThinkingEnded() }
        publishPet()
    }

    func petWaitingOnBridge() {
        petPhone.waitingOnBridge()
        publishPet()
    }

    /// The Watch cancelled the turn (talkInterrupted) or its audio never fully arrived (reassembly timeout).
    func petCancelled() {
        guard petPhone.phase != .none else { return }
        petPhone.cancelled()
        publishPet()
    }

    /// Her reply went out. The Watch plays it; the iPhone knows only its length, so the turn ends on a timer that a
    /// newer turn or a cancel voids. `mood`: the reply's avatar_state (the Bridge's mapping of her emotion, M4).
    func petReplied(mood: AvatarState, speakingFor seconds: TimeInterval) {
        let token = petPhone.replied(mood: mood)
        publishPet()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1.5, seconds)))
            guard let self else { return }
            let end = self.petPhone.finish(token: token, at: Date())
            guard end.ended else { return }
            self.petOutcome = end.outcome
            self.publishPet()
            try? await Task.sleep(for: .seconds(PetState.outcomeWindow))
            self.petClock = Date()
            self.publishPet()
        }
    }

    /// Writes the widget snapshot and moves the Live Activity along.
    func publishPet() {
        let now = Date()
        let push = digest.map { DigestPush(id: "pet", digest: $0, timestamp: now.timeIntervalSince1970) }
        let snapshot = PetSnapshot(state: petState, digest: push.map { ComplicationDigest(push: $0, receivedAt: petDigestAt) },
                                   approvals: petApprovals, updatedAt: now)
        PetStore.write(snapshot, quietHours: settings.quietHours)
        if petReloadGuard.shouldReload(digestId: snapshot.reloadKey, timeZone: .current, clock: .preferred(), now: now) {
            WidgetCenter.shared.reloadTimelines(ofKind: PetStore.widgetKind)
        }
        updateLiveActivity(now: now)
    }

    /// everywhere step 3: the Live Activity is hers now (PhoneHerActivity, AmikaCore HerActivityPlan): a turn in
    /// progress is her thinking, running jobs and things waiting for them follow, one activity at a time with her
    /// timer, place reminder and download, and a crisis flag ends it.
    private func updateLiveActivity(now: Date) {
        guard PetDebug.forcedState == nil else { return }
        PhoneHerActivity.pet(talking: petTalk != .none, jobsRunning: petJobs.running,
                             needsYou: petJobs.needsYou + petApprovals)
    }
}
