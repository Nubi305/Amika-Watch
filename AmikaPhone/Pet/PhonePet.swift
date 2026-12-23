// Amika Pet on the iPhone: the Home stage's state, the iPhone widgets' snapshot, and the Live Activity that runs during
// Talk and while helper jobs run (steal list #7, #19), now PhoneHerActivity's (everywhere step 3).
import ActivityKit
import Foundation
import WidgetKit
import AmikaCore
import UIKit

extension PhoneModel {
    var petState: PetState {
        petLook(petTalk)
    }

    /// Her state with this turn phase. No happy bounce while care lasts, whatever the last reply's mood was: a clear
    /// turn inside a care episode may end "happy" too (the review of 2026-12-22).
    private func petLook(_ talk: PetTalkPhase) -> PetState {
        if let forced = PetDebug.forcedState { return forced }
        _ = petClock
        let now = Date()
        let state = PetState.derive(talk: talk, jobs: petJobs, approvals: petApprovals,
                                    quietHours: settings.quietHours.contains(now, calendar: .current), lastOutcome: petOutcome, now: now)
        return AliveCareSource.now ? state.inCare : state
    }

    /// Her turn's phase. The iPhone's own Talk too: she listens while it records (it was the Watch's audio only, so she
    /// stood idle while they spoke to her), and thinks from their last word (it is read and screened first) until her
    /// own first one. In care she only stays calm.
    var petTalk: PetTalkPhase {
        guard petPhone.phase == .none else { return petPhone.phase }
        switch wiring.talk.state {
        case .listening: return .listening
        case .thinking:
            let answered = petPhone.token != petTalkToken || !streaming.draftIsEmpty || VoiceMouth.shared.on
            return answered || AliveCareSource.now ? .none : .thinking
        default: return .none
        }
    }

    /// The phase the widgets and the Live Activity show: never the looks that are her face in the app only.
    private var petTalkPublished: PetTalkPhase {
        petFaceOnly && petPhone.phase == .thinking ? .none : petPhone.phase
    }

    /// Watch audio arrived (a new turn, or a barge-in while she speaks).
    func petAudioArrived() {
        guard petPhone.phase != .listening else { return }
        petPhone.audioArrived()
        publishPet()
    }

    /// Crash-hunt: no words of hers after StillThinking.after seconds puts on her thinking look; her first words or
    /// the turn's end take it off (only that look: one a voice turn put on stays). `publish`: a typed turn's look is
    /// her face in the app only (the lead's freeze-root cause 1: the widgets and Live Activity are not moved for it);
    /// a turn from the Watch publishes it, as its other steps do.
    func petStillThinking(_ on: Bool, publish: Bool) {
        if on { petPhone.stillThinking() } else { petPhone.stillThinkingEnded() }
        petFaceOnly = on && !publish  // Home publishes at every change of her state, so not publishing here is not enough
        guard publish else { return }
        publishPet()
    }

    func petWaitingOnBridge() {
        petPhone.waitingOnBridge()
        petFaceOnly = false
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
    /// 0 `seconds`: nobody is still hearing it (this iPhone said it, and that has ended, or it was only written), so
    /// the turn ends now. Held as talking for as long as she had spoken, she mouthed the whole reply again in silence.
    func petReplied(mood: AvatarState, speakingFor seconds: TimeInterval) {
        let token = petPhone.replied(mood: mood)
        guard seconds > 0 else { return petReplyEnded(token) }
        publishPet()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1.5, seconds)))
            self?.petReplyEnded(token)
        }
    }

    private func petReplyEnded(_ token: Int) {
        let end = petPhone.finish(token: token, at: Date())
        guard end.ended else { return }
        petOutcome = end.outcome
        publishPet()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(PetState.outcomeWindow))
            guard let self else { return }
            self.petClock = Date()
            self.publishPet()
        }
    }

    /// Writes the widget snapshot and moves the Live Activity along.
    /// The snapshot is made here (it reads the model); writing it to the app group's defaults and reloading the
    /// widgets run on `petWriter`, off the main thread, newest snapshot first (crash-hunt freeze-root cause 1).
    func publishPet() {
        guard !ReleaseProbe.noPet else { return }  // the probe's no-pet run (simulator only)
        let started = TurnStages.started()
        defer { TurnStages.markSlow("pet-publish", from: started) }
        let now = Date()
        let push = digest.map { DigestPush(id: "pet", digest: $0, timestamp: now.timeIntervalSince1970) }
        let snapshot = PetSnapshot(state: petLook(petTalkPublished), digest: push.map { ComplicationDigest(push: $0, receivedAt: petDigestAt) },
                                   approvals: petApprovals, updatedAt: now, care: AliveCareSource.now)
        let quietHours = settings.quietHours
        // The guard counts the reload now; a newer publish may replace this job, so the reload is owed to whichever runs.
        let job = Self.petReload.job(owes: petReloadGuard.shouldReload(digestId: snapshot.reloadKey, timeZone: .current,
                                                                       clock: .preferred(), now: now))
        Self.petWriter.submit {
            // Care beginning or ending is drawn now, whatever is left of the hour's reloads: read before the write, in
            // the job that runs, so a care change in a publish that was replaced is still seen.
            let careChanged = PetStore.read()?.snapshot.care != snapshot.care
            PetStore.write(snapshot, quietHours: quietHours)
            if Self.petReload.take(job) || careChanged { WidgetCenter.shared.reloadTimelines(ofKind: PetStore.widgetKind) }
        }
        updateLiveActivity(now: now)
    }

    /// One serial worker for the pet's snapshot: a newer one waiting replaces an older one (AmikaCore LatestWins).
    nonisolated static let petWriter = LatestWins(label: "amika.pet.publish")
    nonisolated private static let petReload = OwedOnce()


    /// Her art pack was replaced or removed, or a new build runs: what other processes drew of her is drawn again. The
    /// widgets are reloaded by the caller; her Live Activity is updated by its content's `look`, and one that an earlier
    /// run of the app left up has no owner to update it, so it ends (PhoneHerActivity).
    func herLookChanged() {
        publishPet()
        Task { await PhoneSurfaces.refresh() }  // everywhere: her day widget and the Watch face
        PhoneHerActivity.endOrphans()
    }

    /// everywhere step 3: the Live Activity is hers now (PhoneHerActivity, AmikaCore HerActivityPlan): a turn in
    /// progress is her thinking, running jobs and things waiting for them follow, one activity at a time with her
    /// timer, place reminder and download, and a crisis flag ends it. Called at every publish, so a care change
    /// (AliveCareSource.refreshed) and a new pack reach it too.
    private func updateLiveActivity(now: Date) {
        guard PetDebug.forcedState == nil else { return }
        PhoneHerActivity.pet(talking: petTalkPublished != .none, jobsRunning: petJobs.running,
                             needsYou: petJobs.needsYou + petApprovals)
    }
}
