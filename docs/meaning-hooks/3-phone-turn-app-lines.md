# phone-turn's app lines (land after phone-meaning's PhoneMeaning proposer sha; they name its functions)

Order: 1-phone-memory-hook-a.patch (phone-memory) → phone-meaning's proposer + tripwire 2 →
2-phone-turn-turn-start.patch and these lines (phone-turn). Patch 2 applies to e050c5d after patch 1.

## AmikaPhone/Services/PhoneHerMind.swift

After `self.store = store` (line 158), add:

        PhoneMeaning.atLaunch(store: store)  // meaning's kept vectors back into MeaningNear (docs/MEANING.md)

At `turn = BrainOnIPhone.turn(...)` (line 171), replace

                                  learnsAtKeep: false) {

with

                                  learnsAtKeep: false, proposer: PhoneMeaning.proposer(store: store)) {

In `func replied(_ kept: BrainKeptTurn?, verdict: CareNotice?) async` (line 202), after
`await learner?.turnEnded(kept, verdict: verdict)`, add:

        if let store { PhoneMeaning.afterTurn(store: store) }  // new facts get vectors at .utility, off her turn

## AmikaPhone/Models/PhoneModel.swift

Delete All: after `await PhoneHerMind.shared.wipe()` (line 1168), add:

        PhoneMeaning.forgetAll()  // meaning's vectors in memory, and any fill still running (docs/MEANING.md)

`memoryReplaced()`: after `PhoneCrisisScreen.shared.forget()` (line 1221), add:

        PhoneMeaning.forgetAll()
