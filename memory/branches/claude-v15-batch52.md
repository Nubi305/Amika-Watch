---
title: Notes from branch claude/v15-batch52
type: branch-notes
branch: claude/v15-batch52
---
# Notes from branch `claude/v15-batch52`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-14200 Leave-time nudges are extras: they pause in a care episode; a reminder rewrite never withdraws the original on a timeout
review-52 found PhoneHands.rewritePending -> notify removing the original reminder's pending request on a bookWait timeout (silent loss exactly in a care episode) and leave-time nudges that ignore careHold/careEpisode. Ruling: a rewrite keeps the old request until iOS confirms the new one; leave-time nudges are extras the person never set, so they are held and withdrawn during a care episode while reminders the person set still ring.
Why: Lead's ruling on review-52 of remind-me b01d4e6, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-27800 phone-memory speed bar judges the best of 5 passes' p95 (<= 20 ms); median above 30 ms only warns; the slow mode gets on
Recall p95 CPU time is bimodal within one job (about 8 ms or 16-30 ms) while a reference loop holds 0.55-0.61 ms, so the variation is recall's own, not the runner's. The gate takes the best p95 of the 5 passes against 20 ms and prints all five; a median above 30 ms is a soft warning. ci-green spends at most one round finding the slow mode, and also takes over the failing iPhone UI tests (shared Settings first-row contrast, MindDownload, Memory XXXL, EasySetup audits, Resilience banner, the four always-skipping suites).
Why: Lead's ruling on ci-green's report, run 50477846239, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-14200 VRM spring tuner prototype: per-spring stiffness x drag search moves VRoid-style hair into the 100-250 ms lag bar
On VRM1_Constraint_Twist_Sample (public, pixiv), simulating the VRMC_springBone algorithm at a fixed 60 Hz step (VRMKit 0.12 steps at 1/60 s, SpringBoneRig.swift): long hair (>= 12 cm) passes the motion-spec bars in 1 of 24 checks as authored (lag median 367 ms, no overshoot), 20 of 24 after a per-spring grid search over a stiffness scale and dragForce (median 183 ms). Hips-driven cloth 0/6 -> 6/6, sleeves 0/6 -> 6/6. Bounded over 10 simulated minutes of random drive. Settle must be measured against the final rest (gravity shifts it after a turn). The VRM model cannot reach both 100-250 ms lag and a 1.1-1.3 s pendulum period; lag is chosen. Per-frame drag makes results frame-rate dependent: 120 Hz scored 13/24. Asked live-3d (round 3) to build the tuner in tools/live3d and run it on import.
Why: Lead's private prototype on the public pixiv sample, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-14201 Import Her Art refuses a whole pack that carries layers/phone-full/body.json (bodyrig's intermediate file)
The importer accepts only manifest.json, .png and .mov under layers/<target>/ (ArtPackIndex.isSafeName), so the private pack v5, which still carried art/bodyrig.py's body.json in phone-full, was refused whole as unsafeEntry. The app never reads body.json (its data is the manifest's body section). Without it (v6, 223 entries) the real importer keeps all 9 targets: phone 19, phone-full 61, each watch 19. The repo's pack exporter should leave body.json out, or the importer could skip it by name; asked of alive-body.
Why: Lead's private import check with the real ArtPackImport on the lead 709ea8a43, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-14202 Import Her 3D Model fuzzed: 0 traps over 357k inputs; MUSTs are keeping VRMKit-unloadable files, invalid offsets read as
On Linux: 204k mutation iterations through the check, VRMKit load and 20 updates, 50k image-header iterations and 103,560 crafted inputs gave 0 traps and 0 hangs. MUSTs: Live3DImport.swift:131 try? SpringTuner.tune keeps files VRMKit can't load and announces them; VRMModelCheck byteOffset -1/4.5/true/'0' reads as 0; 2,000 4096x4096 PNGs and 5,000 node instances (counted as 1,656 triangles) pass. springcheck gate step 336.6 s.
Why: review-52 on live-3d 09d1ef7, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-hands-27800 Real-task bench: rules reached 92% on dev but 62% on the sealed held-out; talk taken 0/68; generalising is the model's j
evals/real_tasks: after 17 dev-only rule rounds, right tool 283/309 (92%) on dev, but 125/202 (62%) Mac away on the sealed held-out (127/202 paired), slots 82%, talk taken 0/68, can't-do honest 9/19, port diffs 1 of 244 (x-006: an alarm and a reminder in one turn; Swift books the reminder, the Bridge's reminders.py none). The held-out says the same errands in words dev never had ('what's my day look like', 'pley some classical', 'rice timer 18 min'). Rulings: no more rule rounds; score held-out once on the baseline tree for the real gain; fix x-006; tool-mind's bar is >= 72% held-out with talk taken <= 2%; a reviewer writes a fresh held-out-2 for both systems.
Why: real-tasks round 17, held-out scored once (seal ea99f890..8248), 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-27801 D-67001 A late crisis flag undoes the turn; irreversible deeds wait for the verdict
Lead's ruling: a crisis flag that lands after TurnVerdicts.replyWait cancels what that turn id booked, forgets every held slot or pending ask (slot, after, agentHeld, remindContext, placeWait, PhoneHome.pending), marks the turn for her learner and pushes a care result to the Watch. HomeKit writes, compose and cancel orders wait for the model verdict with no time limit. Siri ask-backs and shared text pass the full screen first. Worker: claude/v15-crisis-late. Branch holes go to their own workers: ways-in 4-5, tool-mind 2-3, real-tasks 3 and 10, smart-home 8, voice-turns 9, memory-time 11, live-3d 13; none merges with its hole open (D-459).
Why: Independent crisis audit 2026-12-20 (docs/research/CRISIS_AUDIT_2026-12-20.md on claude/v15-crisis-late): on lead 4c259e

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-27802 D-67002 One late-flag mechanism: crisis-late's fullVerdict/waitsCleared and its one wait list; branches drop their own
Lead's ruling: crisis-late's mechanism on the lead is the only one. Its single wait list holds every deed that can't be taken back or reaches outside the phone: compose, cancel, list remove/clear, list add, Shortcut runs, calendar add on a yes, HomeKit writes, place lookup for a place reminder. Everything else is stamped with its turn and undone on a late flag. A wait that never answers fails closed after a bound (the deed is not done, she says she couldn't finish), never hangs. TurnVerdicts always asks the model about a composed order, even after a newer turn began. tool-mind and real-tasks drop their own parameters and lists and use crisis-late's once it is on the lead.
Why: Crisis re-audit 2026-12-20: tool-mind (orderScreen/composedCare, bounded 2 s), real-tasks (fullScreen/HandsFullScreen, u

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->
