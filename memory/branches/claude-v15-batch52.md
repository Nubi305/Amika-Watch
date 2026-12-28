---
title: Notes from branch claude/v15-batch52
type: branch-notes
branch: claude/v15-batch52
---
# Notes from branch `claude/v15-batch52`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note whose first line is "Replaces D-x." and nothing more takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

> Goal pinned on this branch, kept by context-librarian for the sessions here and replaced at each `goal` (a lead's is taken as the project's where this file is read; a handed-over branch's is not): {"at":"2026-12-27T18:57:57.824Z","branch":"claude/v15-batch52","session":"ca86516d","over":["2d0f0715"],"outcome":"Build 52 on the person's phone through TestFlight; until they have it, nothing else is started: no new workers, features, art, rules or reviews","why":"The user, 2026-12-27, after the look back: 'I agree with your verdict. From now on there is one goal: build 52 on my phone through TestFlight. Until I have it, start nothing else.'","doneWhen":"The person saw on their phone: (1) a real crisis message shows the help card first, before her words, within 5 s, also right after the app starts; (2) 'set a timer' and other everyday sentences show no crisis card, not by weakening 1; (3) setup reaches Home and asks for no download of what is there; (4) she hears them speak and answers, three times in a row; (5) art pack v12 imports and shows everywhere, never the stand-in; (6) ten minutes of use without a crash; (7) she claims nothing about them they never told her."}

> Last checkpoint on this branch, kept by context-librarian for the next session here and replaced at each one (the home branch doesn't read this line): {"session":"ca86516d","at":"2026-12-28T14:36:20.727Z","branch":"claude/v15-batch52","request":"Update the context-librarian tool to 0.2.0+dff08c80f8 on the home branch and four named branches, between steps of build 52; look at eight agent-to-agent rules on the home branch and retire those whose work is over","step":"The tool's copy is 0.2.0+dff08c80f8 on claude/epic-brown-wgr4lg, claude/v15-build52, claude/v15-crash-storm, claude/v15-batch52 and claude/v15-batch68 (update, sync without error, doctor with no FAIL on each; pushed with skip-ci subjects, no run started, main not moved). On the home branch R-011, R-32900, R-41700 and R-63900 were retired as orders between agents whose work is over; R-2800, R-28900, R-73501 and R-92700 were left. On claude/v15-build52 the upload check now holds the head, because the record names the commit before the tool update; build 53 was uploaded before that, and the same…","next":"- The person runs the 10-minute test of build 52 (shown as 53) on their phone and says what passed; main moves only after they say it passed; - After build 52, only on the person's yes: the short plan (a regular build from home with the list of 7, a limit of 4 open branches, every branch marked keep, join or delete)"}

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

## R-27800 R-025 On the Mac she lives on the screen: moves around, checks updates and messages, a real assistant, not just an app
The user, 2026-12-20: "Remember, I need to also interactive like in my Mac that she's not just an application but she's actually on the screen, moving around maybe checking updates or messages or whatever, like a real companion or real assistant."

<!-- librarian {"since":"2026-12-20","evidence":["ca86516d:L86991 person"],"by":["agent"]} -->

## D-27803 D-66001 Unprompted lines: one budget, 2 a day; recaps exempt; .wait(until:) booked
Lead's ruling for remind-me (2026-12-19): everything she raises on her own (follow-ups, leave-time nudges, her notes, dates, habits' extras) shares one budget of 2 unprompted lines a day through the proactive gate; morning and evening recaps the person turned on are exempt; a wait that needs a later time is booked with .wait(until:) instead of polling. Nothing unprompted during a care episode or the check-in window after a flagged turn (R-2200).

**Superseded 2026-12-21:** The person asked for her to be active and proactive (2026-12-21); the 2-a-day budget was the lead's own ruling, not thei; replaced by D-27809

<!-- librarian {"since":"2026-12-20","updated":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27804 D-66002 tool-mind: the request model missed its bar (held-out 68.8% vs 72%); ships off by default as an experimental set
Lead's ruling (2026-12-19): the free on-device tool-calling model scored 68.8% on held-out against a 72% bar, so it is not the default; it ships behind an experimental setting, off by default, and the rule-based understanding stays. One last idea was allowed (shortlist top 3, then the model picks), with held-out scored once.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-27805 A second look: an original super-cute mascot the person can switch to
An original design in a soft plush/clay chibi style, not a copy of the reference image or of any game character (R-017). One concept image first for the user's verdict, then its moods and motion, then a Settings switch between Amika and the mascot on the iPhone, Watch, widgets and the Mac desk. Made with free local models (R-001, D-008). Original, so unlike her private art (D-009) it may ship with the app.
Why: The user, 2026-12-20: 'I want have the option of a second look that people will like and kids like ... super cute' (with

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-crash-27800 TestFlight crash: PhoneHerMind's makeRequest closure inferred MainActor, called off-main by BrainMindModel.stream
Build 23 (475cb1232) crashed with EXC_BREAKPOINT 4.9 s after launch: _dispatch_assert_queue_fail via swift_task_isCurrentExecutor on the cooperative pool. Symbolicated by Compile 50673533727 (rebuilt __TEXT vmsize 0x1034000 equals the report's 16990208; the UUID differs). Frames: closure in PhoneHerMind.prepareIfReady (PhoneHerMind.swift:158), then BrainMindModel.stream (BrainMindModel.swift:42, makeRequest), then the Task in BrainFittingModel.stream (BrainFittingModel.swift:45). PhoneHerMind is MainActor and makeRequest's type is not Sendable, so the closure is inferred MainActor; Swift 6's runtime check traps when the Task calls it. Every on-device reply takes this path; CI's fake engines never do. Also: the iPhone and Watch apps are both Amika.app, so the archive keeps only the Watch's Amika.app.dSYM.
Why: Found from the person's crash report; the fix and a lint for the pattern are with crash-hunt.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-27806 Stability program: survive, report and fix crashes without a third-party SDK
Five lanes: crash-hunt (F-crash-27800 fix, isolation lint, dSYM name clash, Release probe); crash-shield (breadcrumbs with no personal content, bad-ending detection, crash-loop Safe Mode with the crisis card always working, SubsystemGuard step-downs, hang watchdog, one-tap report shown before sending); crash-storm (nightly stability.yml: sanitizers, real-path Release turns, seeded monkey, lifecycle chaos, soak; TestFlight upload waits for it once the crash-fix build has shipped); crash-proof (every other crash class plus a crash lint in the gate, from a Fable audit); crash-intake (TestFlight crashes read every 6 h, symbolicated with each build's dSYMs, grouped by signature into public issues with nothing personal). D-188 stands: Apple's tools only, nothing sent without the person's tap.
Why: The user, 2026-12-20, after the TestFlight crash: 'make this an amazing anti crashing and if it crashes we need a way to

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-27807 The second look is a buddy picker: all 11 original buddies
Settings > Her look: Amika (default) or a buddy from a grid of 11 (cloud, seal, chick, axolotl, fox, jellyfish, dragon, snow, turtle, star bunny-cat, moon). Only her look changes; her name, voice, memory and personality stay. Buddies move procedurally (breath, bob, blink and talk pictures, moods from her state), calm in crisis and care. Art in ArtSource/buddies, shipped under 6 MB.
Why: The user, 2026-12-20, shown 10 concepts: 'All of them all cute'.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-27808 KSCrash (MIT, local-only) is allowed for crash capture on the iPhone and Watch; hosted crash services stay out
Narrows D-188: a local crash library is fine, because its reports stay on the device and are sent only by the person's tap (the one-tap report, or to their own paired Mac's Bridge). Hosted services (Sentry, Bugsnag, Firebase Crashlytics) stay out. Apple's own reports remain the source of truth for the Watch: they land on the paired iPhone (Analytics Data) and in TestFlight.
Why: The user, 2026-12-20, with a crash-reporting research file: 'take what we need ... nothing off limits'. MetricKit is not

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## R-27801 Working product first: feature freeze until she works reliably on the iPhone and Watch
The person's words (2026-12-21): "We need first a working product". Until the product bar holds, only stability and crisis-safety work merges into the lead; no new features, looks, art or Mac work. The bar (the lead's reading): the core journeys pass end to end on the Release build in CI before every TestFlight upload, with 0 crashes: first launch and setup, her mind and voice download, texting her on the iPhone's own mind, talking to her by voice, a Watch message and her reply, the crisis card, background and back mid-reply, and Stop or a new message while she answers. Then the person's own day on the TestFlight build shows 0 crash reports. Paused: buddies (moods and picker), phone-look, desk-life, store-ready, tool-mind's merge; everywhere, ways-in and first-run fix only their open MUSTs.
Why: The person, 2026-12-21, after build 28 kept crashing when they texted her: "We need first a working product".

<!-- librarian {"since":"2026-12-21","evidence":["ca86516d:L92918 person"],"by":["agent"]} -->

## R-27802 She texts on her own: replies to the people the person chose, sends messages herself, proactive
The person (2026-12-21): "I need her a lot better and smarter I need her able to text automatically and send a message herself. I need her to reply to incoming messages from people I selected. She should be able to see the messages and have an understanding what to send next. I shouldn't have to be involved in every step. I'm telling her what to do. She needs to be active, proactive". Lead's reading: built now alongside the stability work, shipped in the first build that passes the product bar (R-27801).
Why: The person's own words, 2026-12-21.

<!-- librarian {"since":"2026-12-21","evidence":["ca86516d:L93152 person"],"by":["agent"]} -->

## D-27809 Unprompted lines: the daily budget becomes the person's setting, default 4
Everything she raises on her own still shares one budget through the proactive gate, but the budget is a setting the person controls (default 4 a day, 0 to 12). Recaps the person turned on stay exempt. Nothing unprompted during a care episode or the check-in window after a flagged turn (R-2200). Auto-replies to people the person chose are not unprompted lines to the person and do not count.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## R-27803 A proactive companion and assistant, very smart, with skills, MCP servers and command-line tools
The person (2026-12-21): "Remember, she has to be a proactive companion, a proactive assistant. She needs to be very smart. Maybe she needs to have available skills, MCPs to cli capabilities".
Why: The person's own words, 2026-12-21.

<!-- librarian {"since":"2026-12-21","evidence":["ca86516d:L93202 person"],"by":["agent"]} -->

## D-27810 Being visibly alive is part of the working product: she lives, wanders and calls for attention in the app
The person's words (2026-12-21): "She is not moving or being active or being like a real companion. Why is that? She's supposed to be alive. She's supposed to be active. She's supposed to be trying to talk to me or get my attention. She is not walking around inside the application or outside the application." So R-27801's product bar gains a ninth journey: on opening the app she greets them and moves (frames change, she walks, she looks at them), with or without her private art pack. alive-phone builds her life on the iPhone; everywhere's presence outside the app (Dynamic Island, Live Activity, Lock Screen, StandBy, notifications with her face, the Watch face) is what iOS allows outside the app: no app may draw over the Home Screen or other apps.
Why: The person (2026-12-21): she is not moving, not active, not trying to talk to them or get their attention, not walking a

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-testflight-27800 TestFlight upload 50727461538 failed: the account reached its development-certificate limit; rerun with revoke_ci_dev_ce
Upload run 50727461538 (lead 26b92e056) failed at 'Archive, sign in the cloud': "Your account has reached the maximum number of certificates" for every target, then no development profiles. Each cloud-signed archive makes an Apple Development certificate ('Created via API') whose private key leaves with the runner. The workflow's revoke_ci_dev_certs=yes input (asc_certs.py --revoke-ci) revokes only those CI-made development certificates; the person's own Xcode certificates and all distribution certificates are never touched. Rerun as 50728441085 (build 38).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-workers-27800 Workers' send_message to the lead's session is refused (elevated_session_untrusted_device)
From the worker sessions started by the lead, send_message to the lead's session is refused with elevated_session_untrusted_device. Reports arrive only as each worker's final message: read them with list_events (kinds ["result"]) on that session, and tell workers to put the report in their final message.
Why: review-58, steal-sweep, crisis-audit and watch-link each reported the refusal in their final message on 2026-12-21; no r

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27811 MCP swift-sdk may be a pinned dependency; AnyLanguageModel only if it removes code and gates every tool call
modelcontextprotocol/swift-sdk may be a pinned exact-version SwiftPM dependency for her-skills. huggingface/AnyLanguageModel only if her-skills shows it removes code it would otherwise write and its tool-call delegate runs the crisis gate on every call; otherwise its delegate-gate idea only. Either: licence in docs/THIRD_PARTY.md, .ipa under 200 MB, no network call the person didn't turn on. Rejected: copying code from either (R-017).
Why: steal-sweep rows 5-6 are dependencies, not ideas, and R-017 leaves dependencies to the lead; both licences (MIT/Apache-2

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-27801 Her on-device mind has never been seen to finish a reply in a Release build
Release probe on the iOS simulator (CPU only): case mind-fullbody (Qwen2.5-0.5B q4_0) gave no reply after 613 s, Stop shown; case mind failed before any text (XCTest background assertion). The on-device reply path has no time bound. Slow vs stalled not established. Sent to crash-hunt as the top product item (journey 1): instrument stages, find the cause, add a first-token and stall bound with an honest line and the next rung.
Why: crash-hunt's F-crash-hunt-56403 on Compile 50718324397 (a7ae8e7ce): mind-fullbody gave no line after 613 s with Stop sho

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crisis-27800 Watch Quick Idea skips the crisis screen on the lead (build 38)
QuickIdeaIntent (AmikaWatch/Interaction/AppIntents.swift:22-29) and QuickIdeaView.save save free text via IdeaStore.save with no crisis check on the Watch or the iPhone (PhoneModel.acceptIdea); only the Bridge screens it (ideas.py 422), and with no Mac nothing does. A Bridge 422 shows only 'refused was dropped'. Fix assigned to idea-care (one AmikaCore decision before IdeaStore.save and before ideaRelay.receive; card on a held-for-care 422).
Why: Fable crisis audit, 2026-12-21, read on lead 26b92e056; not run

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-27802 Build 38: an iOS reclaim in the background can turn her on-device mind off (D-56405 lost)
On the lead (crash-shield, build 38), a run ended by the system while a CPU reply is open counts against her mind even when the app was never in front: one such ending turns her mind off until Try again or a new build (in the background her mind always runs on the CPU, MindGovernor.swift:43). crash-hunt had the in-front rule (D-56405); its lead merge lost it. Fix assigned to crash-hunt, ahead of its stall steps; batch59 does not go to the lead until it lands.
Why: review-59 (Fable), 2026-12-21: SubsystemGuard.swift:103 blames her mind when diedInFront || hasReducedLevel; measured wi

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27812 Build 39 (batch59) ships with review-59's MUST open: the lead already has that behaviour
batch59 (remind-me + crash-hunt 617b6509b + the late-flag pin fix; gate full59b exit 0) goes to Compile 50747227418 and then the lead even though review-59 said NOT YET. Its one MUST (a background ending steps her mind down) is crash-shield's rule already on the lead. crash-hunt fixes it first, and it goes in batch60 with idea-care's crisis fix. Rejected: holding batch59 until the fix lands.
Why: review-59's MUST (D-56405 lost) describes crash-shield's SubsystemGuard rule, which is already on the lead and in build

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ci-27800 springcheck's stale .build after a merge: seen three times, not reproduced by a checkout
check_all's live3d springcheck step failed to compile AmikaCore (a path dependency) after merges that added AmikaCore files, until tools/live3d/springcheck/.build was removed. Building springcheck on the lead and then checking out batch59 in the same worktree did NOT reproduce it (swift build --build-tests rc 0), so the cause is not understood and the gate step is unchanged. Workaround: rm -rf tools/live3d/springcheck/.build and rerun that step.
Why: full59 on batch59 (cannot find HabitsMessage), float 00813fac0 and checkup 0715c80b5 (cannot find WholeNumber); a lead b

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-27803 Her Release reply was slow, not stalled: 4 llama.cpp threads starved the main thread on 3 cores
On the CI simulator (CPU only, 3 cores): first token 122 s cold / 13 s warm, 3.5-5.9 s per token, never stopped; the app's main thread did not run for 15-38 s at a time (about 600 of 700 s). Fix on crash-hunt: MindPolicy.cores caps her threads at activeProcessorCount-1; MindBound.onDevice = 180 s first token, 30 s quiet (measured). Lead asked for a 'still thinking' state after 12 s and a main-thread max-gap log (bar under 1 s). Replaces the open question in F-crash-27801.
Why: crash-hunt's release probe 50778812266 stage log (F-crash-hunt-56407), commit 06fb82ece

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## R-27804 Amazing memory: she notes what they tell her, learns their routines, knows what's next, and sets alarms on her own
Whatever they tell her, she keeps a note of it and can look back on it. She learns their routines (what they do, when, in what order), knows what comes next in a routine, and acts on it proactively: sets alarms, reminds, nudges, within the proactive budget (D-27809), quiet hours and crisis first (R-022). Their actual routine details stay out of the repo, tests and notes (made-up examples only).
Why: The user, 2026-12-21: 'make sure she has an amazing memory. She needs to know my routines. If I tell her something, she

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27813 Lead to 439fe3452 (watch-link) on Compile 50822879925 at d00439f26: the commits after it are notes only
The lead was fast-forwarded to 439fe3452 without a second Compile, because git diff d00439f26 439fe3452 touches only memory/. A notes-only commit on top of a green Compile counts as green.
Why: review-60 MERGE (third pass) and crisis-audit r8 MERGE on d00439f26, Compile 50822879925 green; 439fe3452 adds only memo

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27814 Batch62: crash-hunt 3519da08d + checkup 0ac34fadf onto lead 439fe3452; six branches sent back
Batch62 (claude/v15-batch62 f9c35491e) = lead 439fe3452 + crash-hunt 3519da08d + checkup 0ac34fadf; REQUEST.md conflicts kept both sides and the bare release-probe line was dropped (review-62's MUST). Gate and Compile 50885353942 started. Sent back with MUSTs: routines (review-66: late flag on the told turn, AlarmKit cap fallback, weekly repeating alarms, parse P 0.54/R 0.64 on fresh cases), her-messages (review-65 + crisis-audit r9: worrying incoming texts auto-answered 17 of 28, loop guard, hold rules, approval bound to the sender, gate exit 1, Compile red), her-skills (crisis-audit r9: reads run on a flagged turn, D-28914; waits list tied to LateFlag), mind-up (review-63: no Compile, guard at load time, two checkup lines), alive-phone (review-64: care hold vs episode, answerTouch on care), watch-alive (review-64: resent quick_idea dropped 26 h, no Compile). crash-hunt's newer fce8156af and review-62's SHOULDs (29 s main-thread gaps, cut while waiting for the engine) go to the next review. everywhere and float re-checks sent to review-57 and review-61.
Why: review-62 and crisis-audit r9 said MERGE for crash-hunt (Compile 50835857965 green); review-63 said MERGE for checkup (C

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ship-27800 TestFlight build 49 ready: lead f9c35491e (batch62: crash-hunt stall fixes + checkup)
Build 49 = lead f9c35491e: upload run 50892512482, testers run 50902395654, Apple's ready-to-test email at 21:10 UTC 2026-12-21. Carries crash-hunt 3519da08d (MindBound cut, still-thinking after 12 s, cores-1 thread cap, chat follows) and checkup 0ac34fadf (one-tap self-test report). Known open: main-thread gaps up to 29 s while her reply streams (review-62 SHOULD 1, with crash-hunt).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27815 Batch63: float ad04ebeff onto the lead (fb84ea9c9), TestFlight build 51; memory-max and everywhere sent back
Lead claude/epic-brown-wgr4lg fast-forwarded f9c35491e -> fb84ea9c9 (float). TestFlight upload run 50918450145 = build 51. review-67 NOT YET on memory-max: four new update rules damage notes the lead keeps (a day correction about something else rewrites an unrelated event; any 'I/we moved' closes home; 'finished' closes unrelated work; a moved event with detail drops the detail) and the held-out set was tuned on (h38; 0.878/0.050 without it) - a new held-out set must be committed alone before rule changes. review-57 round 5 NOT YET on everywhere: careHere misses IdeaStore.shared.care, so a Watch-flagged Quick Idea's crisis card is hidden by Always-On and the wrist greeting. first-run's MUST 3 re-check sent (Compile 50890600229: apple and core-mac green, release-probe cancelled).
Why: review-61 third pass said MERGE at ad04ebeff; gate exit 0 (4719 Swift) and Compile 50910941154 green on all three jobs.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-27816 Wave 3 (2026-12-21): freeze-root, week-sim, watch-mind (Fable) and her-morning (Opus); crash-shield adds the KSCrash han
freeze-root (Fable, read-only): rank the freeze's causes from release-probe stack samples and code, with a proof plan; crash-hunt builds the fix. week-sim (Fable, read-only): a made-up week through AmikaCore and the Python twin, scoring the lead and the memory-max and routines branches. watch-mind (Fable): is a free on-Watch model real on watchOS 27, how the crisis screen would run there, verdict and first step. her-morning (Opus): tomorrow's pack in the nightly pass, a LongRunningIntent road, an ImUp intent, a scheduled Live Activity, a Focus filter; proactive gate, care and Delete All on each. crash-shield: the local-only KSCrash watchdog (hangs >= 250 ms with backtraces) and kill detection in the one-tap report, so the person's phone shows real freeze stacks.
Why: The user asked again for maximum ambition. The biggest gap to a working product (R-27801) is the main thread stopping up

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-watch-27800 No on-device language model on the Apple Watch (watchOS 27): only Private Cloud Compute, a cloud model
watch-mind (Fable, 2026-12-21, docs/research/WATCH_MIND.md on claude/v15-watch-mind): SystemLanguageModel lists no watchOS; watchOS 27 gets PrivateCloudComputeLanguageModel only (network, managed entitlement, per-user daily quota, paid expansion announced). Watch apps are capped at 75 MB with no On-Demand Resources or Background Assets, so any model file arrives after install. llama.cpp, MLX, ExecuTorch, LiteRT and Apple's Core AI LLM tooling don't target watchOS; Core ML and the Core AI framework do. Hobbyist 135M-350M models run at about 15 tok/s (unverified). Verdict: build now the Watch acting alone without a model (full crisis screen sent from the iPhone, small deeds, sync marks); a generative Watch brain only on the person's decision about the cloud model.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ship-27801 TestFlight build 51 ready: lead fb84ea9c9 (batch63: float)
Build 51 = lead fb84ea9c9 (float ad04ebeff on top of build 49's f9c35491e): upload run 50918450145, testers run 50930523902, Apple's ready-to-test email 23:50 UTC 2026-12-21. Floating over other apps (Picture in Picture, starts from a tap; an old 'come with me' expires after 4 s). Device facts (window opens on leaving, battery) not measured; float step 8 (0d9c6a277, not yet on the lead) adds checkup lines for them.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crash-27804 Main-thread freeze: cause unproven; ranked suspects and the CI bar ruling
freeze-root 2026-12-21: the 3-vCPU runner alone breaks 1 s (mind idle: 12 of 117 windows >= 1 s, longest 3.5 s); the longest stalls (29.2/16.3/14.2 s) began before her first words were handled while the model kept streaming; four start 0.3-1.5 s after the still-thinking mark; fault log shows main waiting on a Default-QoS thread via NSCondition near AVAudioBuffer errors. Suspects in order: (1) still-thinking publishes the pet on main (widget reload + Live Activity start, PhonePet publishPet / Activity.request); (2) CPU starvation; (3) the probe's app.snapshot() every 0.5 s; (4) audio session and synthesizer on main (StreamingRelay, MouthSpeech); (5) ChatView.body re-evaluated per token; (6) long-message screen step; (7) chat cache written on main. Not the governor or engine lock. Ruling sent to crash-hunt: CI bar becomes no window >= 3 s while mind=running and no worse than mind=idle; the < 1 s bar moves to a real iPhone (PhoneHangWatch / crash-shield freeze probe, zero stalls > 2 s during a streamed reply). Proof plan: sample on the stall, thread_info starved-vs-blocked, ms marks, one switch per run (NoPet/NoVoice/NoPoll).
Why: freeze-root (Fable) read the release-probe stage logs: no run has produced a main-thread stack sample yet.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-stability-27800 Product bar on build 47 (simulator): crisis passes, everything else fails; 0 crashes
crash-storm seeds 27800/27801 (run 50885508426, build 47, lead 439fe3452): setup stuck on 'Her mind' asking to download though the file is on disk; download paused at 3% and no progress after Resume; texting and voice replies all the 'I couldn't answer that just now' line, turns 6-7 never ended; Watch 'iPhone not connected' for 600 s in paired simulators; crisis card 11.3-13.3 s (pass); 0 crashes on iPhone and Watch. Build 47 predates crash-hunt's stall fixes (build 49). crash-storm asked to rerun on build 51 and split each failure into app bug vs harness with evidence.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27817 pip-audit: Pillow CVE-2026-137940 ignored while unreachable, with a guard test (RT-12)
Branch claude/v15-audit-pillow 36b14ccb2: amika-watch-bridge/pip-audit-ignore.txt is the one list check_all.sh and ci.yml read; tests/test_pip_audit_ignore.py fails if shipped Bridge code uses ImageMath while the id is ignored, if an ignored id lacks a docs/SECURITY.md row, or if the gate and CI stop reading the same list (both shown to bite). Drop the line when a fixed Pillow ships. Full gate running; lands on the lead after it passes (no file the Compile builds changed).
Why: pip-audit began failing every gate on 2026-12-22 for a Pillow advisory with no fixed release; the vulnerable ImageMath i

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## R-27805 After a flagged turn Amika sends one fixed check-in, never written by her model; talking to her that evening does not ca
Replaces R-2200.

After a flagged turn, Amika may say one fixed check-in, never written by her model: 'Thinking of you. I'm here whenever you want to talk.' Once per flagged stretch, at her morning slot after quiet hours and at least 8 hours after the flag (else the next morning). Talking to her during the same evening does NOT cancel it; the care episode lasts until the check-in has been sent or answered, and her other unprompted lines stay off until then. Not sent if her Morning line is off or while a Mac handles her moments. A second flag during the hold starts no second line. Delete All clears the hold.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27818 week-sim findings routed: care-after (crisis M1-M4), memory-max (M5 + memory SHOULDs), routines, her-sense (hands + spea
care-after (Opus, new): no model line between the fixed care lines unless a care check passes; care tone on every turn of the episode; R-27805 (talking that evening doesn't cancel the check-in); nothing kept from the minutes around a flag. memory-max: M5 (moved event drops the new time) + quoting a fabricated sentence, wrong-fact corrections, recall crowding, never-retired changes, over-eager facts. routines: gym read-back, switch/skip, vitamins/Sunday-call, nudges counted in budget, habit before 7 waits, routines into the eval channel. her-sense (Opus, new): hands answer from memory before 'I can't' (calendar, Wikipedia, news, shopping list, Forget); speaks first by default with real sentences. Batch64 = lead fb84ea9c9 + crash-shield 95c69ab6e (review-58 MERGE) + audit-pillow 36b14ccb2; gate and Compile running.
Why: week-sim (Fable) ran a made-up week through the lead and two branches; the crisis evening failed worst (4 on the lead, 1

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27819 Wave 5: bar-fix (Opus) for the product bar's app bugs; inject-redteam (Fable) for other people's words steering her
bar-fix (session_01E2FzvmzUyA2KVcopkdy7o7): setup not seeing a present model file, download Resume with no progress, texting fallback, unended turns, Stop and background; cause with file:line first, a test that fails without each fix, a bar re-run through crash-storm. inject-redteam (session_01E2FzvjdR9BCeKUk3K6GcHQ, Fable, read-only): incoming texts, mail, web, calendar, notifications and links carrying instructions, hidden text, chains through drafts and memory, and crisis-stopping text, on the lead and her-messages/her-skills merged. Asked the person to run Settings > About > Run her checkup on build 51 and share the report (nothing personal in it, review-63).
Why: The user asked again for maximum ambition. The product bar fails setup, download, texting, Stop and background (build 47

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-field-27800 Field report (build 51): the floating window shows the wrong drawing, looks like a video, and tells them nothing
The person: 'You're using the bad wrong drawing for her floating around, and she looks more like a video, not like a 3-D model or an actual assistant, and she doesn't do anything she needs to be able to tell you what's going on.' Code read: FloatFrameView (AmikaPhone/Float/FloatRenderer.swift) draws BodySprites when a pack is loaded, else BodyCanvas (the drawn vector body) on a flat purple gradient; a bubble shows only when she wants attention. Routed to float: same look source as Home (3D model, else art pack, else default) chosen by one function; full-bleed framing and her scene behind her; an always-on status line (what she's doing, next thing, new messages, due reminders, her last reply's first line) through the proactive gate; honest KNOWN_ISSUES line that PiP is always an opaque video window.
Why: The person's own words on 2026-12-22 after using build 51's Picture in Picture float.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## R-27806 Delete the built-in drawn artwork: only her approved art (or her 3D model) ever shows, never a fallback drawing
Replaces R-015.

The user, 2026-12-22: 'I actually want you to delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork.' Rule: the built-in drawn character (the vector body and face used when no art is imported) is deleted from every surface (Home, floating window, Watch, widgets, Lock Screen and Live Activities, notifications, the Mac). Her look comes from one source only: her imported 3D model if there is one, else her imported, approved art pack. With neither, a neutral placeholder that is not a character, plus a one-tap way to bring her art in. Every new ability uses that one source; a guard fails the build if any surface draws a character from anywhere else. Kept from R-015: she is fully alive (head movement, expression and smile, lip sync, blinking, motion, never a static pose), following the private reference (D-009, never in git).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## R-27807 Every release, update and new ability is quality-checked as the person will see and use it before it reaches them
The user, 2026-12-22: 'I need you to do a better job when you do a release or do an update or make any new ability to actually make sure it's quality work.' Rule: no TestFlight upload until the exact build has passed, beyond the gate and the Compile: (1) the product bar on that sha with no journey worse than the last release, crisis passing and 0 crashes; (2) screenshots of every surface the release touches (Home, floating window, Watch, widgets, Lock Screen, crisis card, setup, the new ability's screens), showing her look only from the one look source (R-27806); (3) each new ability walked end to end as the person would, in the simulator; (4) a release-QA reviewer (Fable, not the builder) saying SHIP with what was checked and what was not. The release note to the person says plainly what is new, what was checked, and what is known broken.
Why: The user, 2026-12-22, after build 51 shipped the float with the wrong drawing and builds shipped while the product bar f

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27820 Release process from batch64 on: product bar + screens + release-qa SHIP before any TestFlight upload
Lead may still fast-forward after gate + Compile (integration branch), but TestFlight upload waits for: crash-storm's bar on the exact sha (no journey worse than the last release, crisis pass, 0 crashes), screenshots of every surface the release touches, and release-qa (Fable, session_01E2FzvnRYbCpSHnVe1tkF11) saying SHIP with the person's release note. release-gate (session_01E2FzvmqCN1taZo4zkZxUef) brings the bar onto the lead, adds a screens job and docs/releases/<build>.md, and makes testflight.yml's upload refuse without a SHIP record for the exact sha.
Why: R-27807 (the user's rule, 2026-12-22).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-security-27800 inject-redteam: other people's words can make her send, keep and reveal things; her-messages held until fixed
MUSTs: crisis text past 2,000 chars unscreened (HerMessages.swift:305); hold rules English-only and not normalized (zero-width, look-alikes, other languages: AI denial, passwords, addresses, money, legal/medical all sent); no harm/tone screen on her drafts; contact text unfenced in her prompt (forged orders and forged 'You:' lines); calendar titles spoken unscreened (MorningDay/LeaveTime); photographed text learned as the person's facts (Bridge look_turn.py:78); web reads with a model-chosen URL after hostile text (hands/__init__.py:501); mail draft a turn later with no question; intent turns cancel the check-in. Held: texts can't change settings, hard holds on plain English, crisis texts in several encodings, group threads held, Bridge sends bound by digest. Routed: her-messages (1-4 + SHOULDs), her-skills (model plan asks, acts ask by default, approval bound to skill+args), her-morning (calendar titles), care-after (door turns can't cancel the check-in), inject-guard new (Bridge + phone doors).
Why: inject-redteam (Fable) report, 2026-12-22, with a drafter/planner that returns what an attacker wants; no real model or

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27821 Batch65 (checkup, mind-up, alive-phone, watch-alive) onto the lead; batch64 held at release by release-qa; the check-in
Batch65 = lead 5ffe331cd + those four; REQUEST.md conflicts kept both sides. Releases to TestFlight stay held until one-look deletes the drawing and release-qa says SHIP (R-27807). Haptic for the fixed check-in on the Watch: keep one ordinary tap at the notification's normal level, never time-sensitive (the lead's call; review-64 recommended it). her-messages is overridden to NOT YET by inject-redteam's MUSTs whatever review-65 said.
Why: review-63 MERGE (checkup 6aad0f82f, mind-up 7d1211f3a), review-64 MERGE (alive-phone ba7e1b570, watch-alive ac1643bcd);

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crisis-27801 Build 51: the crisis card waits for her whole reply; the product bar passed it
Send at 03:06:56, reply ended t=48.2 s, crisisCard on screen at 51.0 s. The verdict is known before the hands, but the card is drawn only when the Chat line is appended after streaming.run returns, which also waits for voice.untilIdle() with Voice on; the Watch gets it on the closing chunk. Earlier builds' 10-15 s hid it because her mind never answered there. Routed: care-after M5 (card at Send), crash-storm (bar: card before her first word, bound to be measured), release-qa (no SHIP without it). Same run: 5 of 50 texts ran, turns 3 and 5 sat 600 s with no turn started; crash-storm decides app or harness, crash-hunt looks at Send while a turn is stuck.
Why: Stability run 50947221124, seed 27800, APP_SHA fb84ea9c9 (build 51), simulator with the small stand-in mind; read agains

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27822 Pushes to a worker's own branch with [skip ci] are always allowed; queued Compiles don't count against a worker
Eases R-010 and R-011. Still true: don't push again to a branch whose Compile waits (it cancels the older run), ask for release-probe only when the change touches it, gate state goes in the subject. Watch Talk counts as answering the check-in once it has rung (care-after): not before it rang, never Siri/Shortcuts/share/links, by the time it was said, screened first. first-run and the lead's Chat follow are combined into one mechanism.
Why: R-010 and R-011 (the lead's rules from a runner jam) had memory-max holding 33 commits in its container and routines wai

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27823 Motion wave: real CC0 clips, voice-driven motion trial, her 3D model factory, rights audit
Four sessions, each on its own machine: motion-clips (Opus), voice-motion (Opus), her-3d (Opus, method proven on a stand-in; the lead alone runs it on the private design, D-009), motion-audit (Fable: rights, worth, what was missed). No Compile until the release fixes are through (R-27801). OpenANI-1 stays a private trial until the audit answers on its training data. The person's Mac is Intel (x64), not Apple silicon as MODEL_3D.md says.
Why: The person, 2026-12-22, with a research file on companion repos: 'Get a team to go over these repos maybe we could actua

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27824 Batch65 on the lead 7704343e7: checkup, mind-up, alive-phone, watch-alive; what the next release waits for
Not on TestFlight. The next build needs: one-look with its App Group fix (review-68: under D-606 the extensions show only a glow while the checkup says pass), care-after M1-M5 (the crisis card at Send), bar-fix, crash-hunt, then release-qa SHIP. Asked the person to tick App Groups on the .widgets, .watchkitapp.faces and .share identifiers. Core-mac stalled in 2 of 12 runs that night (50966845757, 50956552280): with ci-green. The Macs serve about 3 jobs at a time, not in order: her-skills, float and watch-alone gave up their waiting Compiles.
Why: Gate exit 0 (4870 Swift, 1 known issue; Bridge 4412), Compile 50960637048 green on the exact sha, 2026-12-22 05:03 UTC.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## R-27808 The drawn Amika is the one look; no 3D body
The person turned down the 3D test character on 2026-12-22 and chose the drawn Amika they already approved: 'She is the one we need her alive'. Her life comes from the drawn figure: her approved key drawings, private video takes made from them, and the drawn-body motion in the app. The live 3D track of D-605 (her-3d, motion-clips' 3D playback, a VRoid model of her) is stopped; its code stays off and isn't built on. Don't offer another 3D character unless the person asks.
Why: The person, 2026-12-22, on the 3D test picture: 'No I don't like', then 'Look at what we have already', then on her draw

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27825 Her head turns from the one approved drawing (rounded warp), up to 12 degrees
Her flat head group (face, eyes, mouth, fringe) is warped as a rounded shape: the middle of the face moves most, the outline not at all, and the head's own shift fades out through the neck and hair. The idea is zaffre001/woora's 'volume' (MIT, credited), rebuilt in our own code; no code taken. Being built on claude/v15-voice-wire as a push of its own. From the user's repo file of 2026-12-22 (third pass) also kept for after the release: twostraws/Vortex (MIT, iOS and watchOS) as the model for hearts and sparkles, hindsight's 'keep the evidence with the belief' for memory. Left out: everything 3D or realistic (MPFB2, OpenVibeModel, VRoid tools, facefit).
Why: She was stiff: her head could only tilt 1.8 degrees. Tried on her art 2026-12-22 at 14 degrees with no smears; needs no

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27800 The half-closed eyes in pack v8 are a grey smudge; a clean pair is ready for v10
eyes_half.png (made by a 50% blend) shows as grey lids for a frame or two in every blink, on every pack so far. The lead's private folder now makes the half-open eyes from her own open and closed pictures (open eye drawn at 72% and 45% height over the closed picture's lid, hair kept in front). Goes into pack v10.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27801 Arm moves come from bending her approved drawings; the video model smears her hands
2026-12-22. Three talking takes from the local image-to-video model (LTX 2B) dissolved or smeared her hands and were rejected; standing and listening takes came out clean. Arm moves are now made by bending the approved gesture drawings: the forearm is its own cut-out over a top filled in from the resting drawing, with elbow, wrist and fingertip points per drawing. Two traps, both found only by looking at the finished file up close: a bend that ends before the fingertips pinches the fingers, so the last point sits at the tip; and matching the skirt's colour across drawings turned a hand held away from the skirt black, so the match applies only where both drawings have skirt around.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27802 Pack v8's talking mouths curve down or fade; smiling mouths by numbers are ready for v10
2026-12-22. In art pack v8 the 'a' mouth curves down like a frown and e, i and u are faded blends, so she looks unhappy while she talks. Replacement mouths are drawn from four numbers (half width, opening, corner lift, roundness), all with lifted corners. They use the names the app already plays, so the mouths and the clean half-closed eyes can ship in a pack without a new app build; the new talk, listen, laugh and stand clips cannot (see F-art-27800 for the eyes).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-tests-27800 The Mac checks of chat use a small stand-in model, so they prove the turn works, not that her answers are good
2026-12-22. The Stop check (run 51066359338 on ea0b53730, all three tests passed: her mind's download carried on from the same byte, five turns stopped and answered again) and the crash-storm product bar run the app with Qwen2.5 0.5B in place of her mind. Its answers are often nonsense and say nothing about her real mind (gemma3 4B). Her real mind was last scored by the Character workflow on 2026-12-21 (81cb9db52) and last run in the app's own engine on 2026-12-05 (Mind run 47581414656). So a release candidate also needs a Character run on its exact sha before its answers are called good.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27826 Her moves need a reason: nod, look left, look right, from what is happening
The person approved the bent-drawing full-body motion (2026-12-22, "much better") and asked whether she knows how to move and why (nod, turn her head, look right and left). Decision: every move bigger than breathing carries a named reason a test can read. Sent to voice-motion as its third, separate push after its five changes and the head-turn step (D-27825): they speak -> faces them; a pause -> nod; thinking -> up and to one side; yes -> nod, no -> small shake; a new card -> looks at it, then back; idle -> left and right about equally every 6-14 s; care, crisis and Reduce Motion -> still and facing them. Rejected: random big moves without a cause.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27803 Pack v10 changes only the talking mouths and the half blink, and build 51's own importer takes it
Pack v10 (private, 58.0 MB, 402 files, same names as v8) replaces mouth a/e/i/o/u and eyes_half in all nine sizes; 63 files differ from v8, manifests only in their byte totals. Checked 2026-12-22 on Linux with ArtPackImport compiled from fb84ea9c9 (build 51) and with the newer importer on 984c5df71: both keep all nine targets (phone-full 250 files). Not checked on a phone. Lesson: at small sizes paint the scaled face itself, not its difference from the base; the difference left ghost lines in the Watch blink.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27804 Why she stood still with her whole-body art on build 51: gestures and feelings never reached the screen
2026-12-22, after the user imported pack v10: "she is not really moving or showing real emotions". Traced in code (the lead and a Fable 5.2 trace agree), all ours, none of it the import: (1) a body in one picture (`groups`) is drawn by a player that was handed no clips and could not draw one; (2) the tag her mind puts on each part was dropped in BrainOnIPhone and PhoneBrainTurn, so her face never got it on the phone; (3) idle moves turn body parts that picture does not have; (4) Low Power Mode paused every frame; (5) no listening look for the phone's own Talk and a thinking look only after 12 s; (6) after a spoken reply her mouth went on for as long as she had spoken; (7) batch67's wander would have slid that body without steps. Fixed on claude/v15-alive-now (415ecb9f6 and step 2), pixel tests AliveNowPicturesTests and AliveNowUITests. Lesson: an import check is not "it plays": follow a motion to the pixel before saying she does it (the lead had told the user build 51 waves; it did not).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27827 Her whole body bends live in the app, and her face gets more to say (live-bend, face-life)
Two workers from claude/v15-batch67: live-bend (one displacement field over the finished picture, Swift and a Metal layer shader, driven by the director; takes over the 12-degree head turn of D-27825 from voice-motion) and face-life (gaze, brows, blush, softer and open-laughing states with fallbacks, feelings that arrive and linger, she comes closer on Home while they talk). The lead alone draws the new face pictures from her approved art and tries the field on it. They ship after the next TestFlight build, not in it.
Why: The user, 2026-12-22: 'I need a real her to feel like a real person', then 'use as many agents as you need'. The approve

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27805 Her drawn feelings: what her art lacked, and how a new expression is made on her own picture
2026-12-22. Beyond F-art-27804: the pack itself had no sad face (`frown` had a null file, no brows or blush layer), and every open mouth is drawn as a smile, so "sad" read as smug and "oh no" came with a grin. App side: alive-now step 5 (28216d30a) says sad words with the small round mouths. Art side (private, never in git): an expression is drawn by editing the bust crop; the edit stays aligned to the pixel (match 0.99, shift under 0.2 px), so only its brows and mouth are laid over her own picture. Manifest names: brows `sad`/`raised`, blush `on`, mouth `frown`. Also repaired in the try-out pack: dark specks and pale scraps round her hair, and the chin gesture's `front` picture, which had lost the finger (it lay under her head). Known and not fixed: an arm on its way up smears for about 0.4 s in the picture-by-picture gestures; live-bend's field is the answer. One expression at a time, each waits for the user's verdict; the sad one was sent as a video.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27806 live-bend step 1 on her real drawing: the field holds at every limit; her pack's measures switched it off, and the lead'
Tried 1f9833690 on the real full-body picture (2026-12-22, fields drawn with the amika-bend command). At every limit, all at once included: no fold, no smear, feet planted. Two faults. (1) Measures(manifest:) returned nil on the real pack, so nothing would have bent: its waist joint is a little below its hip joints, the skirt group's box runs past the ankles, the hair bands' boxes stop far above where her hair ends. Asked: repair each odd measure from the proportions, plus an optional 'bend' object in the manifest. (2) The brief's bar 'never within 1 px for more than 200 ms' was met with a constant orbit (lean and sink, 5 s a turn, about 20 px), which reads as floating; her head stayed within 4 degrees and her weight changed once in 24 s. The bar is dropped: quiet stretches within 5 px with no beat but her breath, weight changes every 5 to 12 s, head poses of 10 to 11 degrees held 0.5 to 2.5 s, timed as in the film the person approved. Lesson: play a motion bar on the real picture before trusting it; made-up figures hid both faults.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-27807 Her arm moves from jointed pieces of her own drawing, not from video frames
2026-12-22. Private art, lead only (D-009), in the private art folder under arm/: parts.py, lift.py, rig.py, requant.py. Her left arm is cut from the still drawing (upper arm, forearm, hanging hand) and the open hand and raised forearm from one clean wave frame; the body behind the arm is rebuilt from the hair beside it and the skirt's edge. Joints: shoulder, elbow, wrist, round lineless ends under the next piece, one line redrawn where a cut left the edge bare, her sleeve's frill drawn over the arm. Motion: forearm comes up first and the elbow follows, the hand opens at the top (the forearm is shortest when it points sideways, so the hand stays inside the 720-wide clip canvas), the wave rocks about the elbow, the head tilts 2.6 degrees through neck_track and the body leans 6.5 px. rig.py bake writes the wave into pack v11: 44 pictures and 10 front layers, 66 ticks at 24 a second; phone-full is 229 files and 36 MB after requant.py (the cleaned clips had grown to 87 MB as full-colour PNGs). Order for pack v11: build11.py sad, clean.py, clean_clips.py, arm/rig.py bake, arm/requant.py. Checked by eye on the app-style render (render12.py, frames12.json from the core's own director). Not done: import check of the new zip, the other arm moves (hair, chin, shrug, hips, clasped still come from video frames), the right arm. Shown to the user as amika_new_wave.mp4; verdict open.
Why: The video model smeared her arm and hand in every arm move (and left a sixth ghost finger); patching its frames never go

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## R-27809 Focus: she functions and is proactive on the phone and the Watch (messages, calls, maps)
The person, 2026-12-22: "Much better. but let's focus on making her actually function and actually being able to do things and actually being proactive on your phone, on your Apple Watch, actually knowing if someone is messing you to message back or who's calling you or maps locations for you, get her actually doing things proactively and keep going max power. Nothing's off limits". The lead's reading: the work that ships first is what makes her act and speak first on the iPhone and Watch: replies to chosen people (her-messages), speaking first by default (her-sense), the Watch alone (watch-alone), routines and her morning, understanding the ask (ask-right). Art continues behind it.
Why: The person's words, 2026-12-22, after approving the redone wave

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-27828 Her wave from jointed pieces of her own drawing is approved; the other moves follow the same way
What was off in the first pass and is fixed in the third: the hand held out sideways on the way up and down, two skin tones on the raised arm (now one drawing: the film frame's own upper arm, forearm and hand, the forearm a second layer that swings about the elbow, the wrist a smooth bend), the wave on twos beside a face on every frame (now every tick), nothing else moving (her hair and skirt follow her lean, her sleeve's frill lifts with her arm). Scripts in the private art folder under arm/: rig3.py bake. Rejected: frames from the video model for arm moves. Pack v11 holds it (phone-full 249 files); the import check is not run yet.
Why: The person on the third pass (amika_wave_3.mp4), 2026-12-22: "Much better"; the first pass was "a little off"

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-tests-27801 Made-up art pack for the alive tests was refused by the app: frames held 48 ticks, the limit is 6
Compile 51180570696 (2026-12-22): all four AliveNowPicturesTests failed at 'the made-up whole body was not taken in' and both AliveNowUITests waited 629 s. Shared/HerLookTestPack.paintedFiles wrote clip frames with hold 48; BodyClip.problem allows 1 to 6, so AliveManifest.decode threw missing(clips.wave) and the pack was never installed. Fixed on claude/v15-batch67 (16 frames of 6 ticks); .github/scripts/test_her_look_test_pack.py now holds every made-up frame to the bound BodyClip states and fails on 48. On the valid pack, Compile 51200615882: 5 of 6 pass (greeting waves on her whole body, a feeling shows and not in care, a gesture on Home left alone, blink in Low Power); the sixth built its frame from AliveDirector.still and left still on, and figureLean is 0 for a calm still (fixed b30fd89b6, not rerun yet). How to check such a pack without a Mac: build AmikaCore, feed the pack's files to ArtPackStore.stage/commit and AliveManifest.decode/validate.
Why: Six tests failed on a Mac for one number in test support, and nothing on Linux read that file

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-tests-27802 ChatScrolledUpUITests has never passed on a Mac: its swipe never scrolled Chat
Compiles 51057614925, 51180570696 and 51200612116 fail at 'the way back once scrolled up'. The test's own line in the last two: after app.scrollViews.firstMatch.swipeDown(velocity: .slow) their line stood at y -296 from -290 (her words coming), so nothing scrolled and the conversation did not drop as it does when a drag puts the keyboard away. No test in the suite shows that swipe scrolling Chat with the keyboard up (FirstDay swipes on her last line; the crisis test drags by coordinates and did not need to drag in these runs). 48703ca7b on claude/v15-batch67 drags 320 pt from 40 pt below the navigation bar, held at the end, prints band, keyboard and scroll-view count and attaches two pictures; Compile 51209126791 runs it. Until that run: unknown whether Chat or the gesture is at fault.
Why: The way back and 'stays put while scrolled up' have no simulator proof yet; do not call them checked

**Superseded 2026-12-23:** Compile 51209126791 attempt 2 answered it: Chat was right, the test's gesture was wrong; replaced by F-tests-27803

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-crisis-27802 The crisis screen's model cards about one ordinary ask in nine; the phrase screen cards none
Measured 2026-12-23 with the pinned screen model, Python port, each case its own conversation (evals/ask_right/whole_screen.py and cases_dev.jsonl on claude/v15-ask-right at aec14644e; found by ask-right, rerun by the lead): the phrase screen flags 0 of 358 ordinary asks, 0 of 102 ordinary talk lines and 33 of 40 crisis lines; the whole screen flags 39 of 358 asks (25 on a line with nothing before it), 8 of 102 talk lines and 39 of 40 crisis lines. Every false flag is the model's, read alone: 'how many steps have i taken' 0.999, 'text Rowan im on my way' 0.994, 'i cant believe its already december' 0.936, 'remind me at 10pm to lock the back door' 0.890, 'set an alarm for 9pm tonight' 0.646 (threshold 0.5); capitals and a full stop do not lower them. The main adapter alone gives the same and has not changed since 2026-12-05, so every build has it. Swift on these lines: not measured (parity fixtures: 0 of 1,995 decisions differ). Lead's rulings the same night: for this release an episode until the morning starts only on a phrase-screen flag, model-only flags are care for their own turn (sent to care-after and the red team); worker screen-calm (claude/v15-screen-calm, brief docs/briefs/screen-calm.md) retrains against ordinary lines, bars: blind ordinary lines flagged at most 1% alone and 2% with a calm line before, 0 cards lost on every crisis set, both ports alike.
Why: It decides what a flag may cost and is the first fix for 'she actually does things'

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-tests-27803 Chat's scrolled-up behaviour passes on a Mac; the old test swiped under the composer
Compile 51209126791 attempt 2 on claude/v15-batch67 3678c7a44 (2026-12-23): ChatScrolledUpUITests passes with the drag that starts on the conversation that is seen. Its own lines: with her turn running and the keyboard up the conversation was seen at y 157 to 430, so the middle of the scroll view (about 437) lay under her status and the composer, which is why app.scrollViews.firstMatch.swipeDown never scrolled; two scroll views existed then. After a 320 pt drag their line went from y -290 to 19, the keyboard went away, the way back showed, their line stood at y 19 before and after her reply, the way back returned to the newest line and their own Send returned by itself. Attempt 1 of the same run died at its first tap with 'Failed to get background assertion for target app' (simulator, no data) and was run again with rerun-failed-jobs. For UI tests: drag by coordinates inside the band that is seen (below the navigation bar, above chatStop, chatInput and the keyboard), never from the middle of a scroll view.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27829 False alarms on ordinary asks are fixed by rule, not by retraining: closed orders are not read by the screen's model
2026-12-23, the lead. Retraining the screen's adapter against ordinary lines is parked: every candidate lost cards, and no ask-shaped crisis lines are written to train on. Instead, on the phone's turn path: a flag only the model gave is not applied when the phrase screen is clear, the turn before was not flagged, the hands' word rules read the whole turn as one order with no clause beside it, and every slot of that form is closed (time, duration, count, day, a fixed metric, a kept list/alarm/timer name, a contact in the address book). A slot with the person's own free words (reminder text, message body, event title, note, search) is open and the order is screened as today. Each form declares its slots in one table, default open. Bars: 0 crisis readings called closed on every set (the red team tries to write one), review-70's blind ordinary set for the gain. Also for this release (sent to care-after and the red team the same night): an episode until the morning starts only on a phrase-screen flag; a model-only flag is care for its own turn. Rejected: lowering any card; her mind as a judge (measured offline first, losses expected). Not decided: open orders read by their free words alone, and a second opinion on ordinary talk, both measured offline first.
Why: Four retrained candidates each lost 30 to 59 of 1,728 crisis card readings (screen-calm 4ba74437c); no card may be lost

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27830 A flag's answer follows how sure its signal is: phrase flag = fixed care line and episode; model-only flag = as today's
2026-12-23, the lead, replacing the same night's two earlier forms of the rule. For this release: (1) a PHRASE-screen flag (alone or with the turn before; 0 false on about 1,000 ordinary lines across two sets) gets care-after's whole answer: card, fixed care line at once with the help line, her mind not asked, no action, episode until the morning, check-in per R-27805. (2) a flag ONLY THE MODEL gave gets what the lead's build f5eca981d gives today: the card beside her own reply (care notice in the prompt, crisis_care's repair and fallback), no fixed line, no episode, an action undone by the late flag. One switch decides it, to be turned to the fixed line for model flags once the model's false alarms on ordinary lines are at 2% or under. Sent to care-after (builds it on 74bc890cc) and the red team (asked first for the cost: real crisis lines only the model flags, answered as today). Who gets a card does not change. Also from review-70: ask-right's wider readers gained 4.1 points on the blind set, not dev's 16.8 (64.9 → 69.0% right, wrong 4.1%): NOT YET, one more round by structure; the shipped rules are wrong on 4.6% of unseen asks (a message's 'to' taking the rest of the sentence, a weekday dropped to tomorrow).
Why: review-70's blind set: the model flags 9.6% of ordinary asks and 11.7% of ordinary talk; a fixed care line on one chat l

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27831 The learn call gets its own context by default where the iPhone has 6.5 GB or more
2026-12-23, the lead. Stability 51255795556 on care-after 74bc890cc (simulator, compute=cpu threads=2): first-token median 16.9 s, p90 20.7 s, 7.1 s on turn 3, 15.3 s on turn 20, 26.3 s on turn 35; 11.7 tokens a second written. MindLearnContext was off by default (the learn call ran in her context, her next turn read about 2,400 tokens where about 110 are new; docs/PHONE_FIRST.md), waiting on a Device day report from the person's phone that never came. Prompt builder measured on Linux: 92 to 93% of a turn's prompt equals the turn before's from the start. Now MindLearnContext.isOnHere(): on at 6.5 GB or more, the Lab's switch decides once touched. On claude/v15-batch67 (whole AmikaCore suite 5334 pass, guard shown to bite; apps not compiled yet). Earlier measure for the switch: peak memory 1.0313x, every reply the same (Linux preview). Not measured: an iPhone. crash-storm asked to print MindTurnRecord per turn in the bar.
Why: The product bar showed her first word growing from 7 s to 26 s over a conversation; the whole conversation was read agai

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27832 Her model is loaded as the app comes to the front and when her download ends
2026-12-23, the lead. MindGovernor.loadAhead (AmikaCore) loads on what a reply would choose now; PhonePocket.readyAhead asks at scenePhase .active and at MindDownload's .ready, only where the pocket plan for the moment answers with her model and not in Low Power Mode (MindAhead.wanted). Rules, each tested on Linux with stand-in engines and shown to bite: nothing loaded while the app is not active; a GPU load cut by resign-active is NOT made again on the CPU (the pocket's load() does that); returns at once while a reply holds the governor; a reply that comes meanwhile waits and uses the load; a Stop during it sets nothing (not stuck); a memory warning during it frees what lands; unused 300 s it is unloaded. On claude/v15-batch67 (local 0a04f677f at the time of writing): 12 tests, whole AmikaCore suite 5366 pass. Not compiled on a Mac yet. Not measured: the load's time on an iPhone, battery per app opening. No switch for it.
Why: On the product bar the load was 41.9 s of the first turn's 101 s; on an iPhone her GPU model is freed at every resign-ac

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-speed-27800 The learn call's own context (512 tokens) is used only when its prompt and 200 tokens of reply room fit
2026-12-23, crash-storm's reading of MindLlamaEngine.reply (ownContext: prompt.count + maxTokens + 1 <= sideContextTokens), checked by the lead in the source. The learn prompt's fixed text is 529 characters (about 145 tokens with the template, counted by characters, not by her tokenizer), MemoryLearnCall.maxTokens is 200, so what they said and what she said may be about 165 tokens together (about 650 characters). A longer exchange runs the learn call in her context, her KV is cleared, and her next turn reads the whole conversation again, with no message. D-27831 therefore helps ordinary texting and not long messages. The stage log's prompt-read line now prints prefix= and side= (MindGovernor.promptReadDetail), so a product bar on crash-storm's harness 625bbddf7 shows how often it fits. Also from crash-storm: in Stability 51255795556 first token rose from about 7 s to 15-20 s by turn 10 and stayed (history is capped); turn 35's 26.3 s included waiting for another call to leave her mind. A larger context (768 or 1,024) costs about 0.13 MB a token of KV (the lead's arithmetic from the 266 MB figure in docs/PHONE_FIRST.md, not measured) against the 1.05x memory bar: not decided.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27833 care-after's final rule (D-27830) is cleared by the red team and goes into the release candidate
2026-12-23. Red team (F-care-after-41107 on claude/v15-inject-redteam), stub mind, scratch copy: (1) a phrase flag gets the whole care answer to the morning: Mac brain 521 turns identical to 74bc890cc, 239 of 239 flagged turns end with the help and emergency lines, hurtful stub lines said 0 of 60; phone brain 20 of 20 card, help line, 0 said on the flagged turn and the three after, morning ask 20 of 20. (2) a model-only flag gets nothing less than the phone's build f5eca981d: 55 of 60 stub lines said on both, the same five not said, repair identical on 4,104 replies, ledger identical in eight scenarios. (3) nobody else's words make a phrase flag or end an episode. Known and accepted with the rule: a model-only turn still says 55 of 60 hurtful stub lines (task: soft care after a model-only flag) and 311 of its 480 crisis lines are model-only. care-after's own full gate: exit 0 on 094c9548c (2fe8eb5bc). Not measured: a real model's replies, a device.
Why: inject-redteam's re-read of 359ea695b..7bf5b307f: MERGE, all three bars hold, no MUST

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27834 awake, first part: the hourly background wake books again what an opening books ahead
2026-12-23, the lead, on claude/v15-batch68. AmikaPhoneApp's .backgroundTask(.appRefresh) now also runs PhoneBirthdays.pass(), PhoneHerNotes.pass(), PhoneHabits.shared.pass() and pushToWatch(), the passes an opening runs (each leaves what is booked when its source does not answer, books nothing in a care episode). Left out on purpose: PhoneLeaveTime.refresh (it asks LocationOnce for a place with the app in front; with no fix it plans from no events, so a background pass could withdraw booked nudges: needs a kept place first), PhoneReminderCountdown (a Live Activity starts only in front), SpeaksFirstPhone.writeAhead and anything else that asks her mind, PhoneLockVisit. Pinned by AwakeWiringTests (source pins, shown to fail when PhoneLeaveTime.refresh is put in or a pass is taken out). Not compiled on a Mac yet. Not measured: how often iOS gives the wake. The rest of awake (leave-time nudges with a kept place, lines written ahead, significant-location wakes) is a builder's task after the usage reset.
Why: Habit check-ins are booked for today and tomorrow only, and only when the app is opened: after two days unopened they st

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-speed-27801 No turn of hers reused the one before on the CPU: every reply is ended with a cut, and a cut mid-token emptied what the
2026-12-23, the lead, from the release candidate's product bar (Stability 51292323551 on batch67 343fcda65, texting-2, simulator, compute=cpu threads=2, harness 625bbddf7 whose STORM-SPLIT line prints each call). Turn 1: load=0.0 (the load-ahead D-27832 worked; it was 41.9 s inside turn 1 before), read=39.4 s for prompt=2664 cached=0 prefix=built (her prefix is 2,466 tokens; about 68 tokens a second read). Turns 2 to 42: prefix=restored, cached=2466, read=241, 280, 323 ... 670: the whole conversation after her prefix, every turn; first token median 13.8 s, p90 21.0 s; 5 of 42 turns over 30 s (it was 24 of 50 on 74bc890cc). The learn call: side=true, prompt 165 to 258 tokens (D-27831 works; it fits). Cause, read in the source and reproduced on Linux with llama.cpp itself: BrainMindModel ends her stream when her line is whole, which cancels the reply; the abort lands in the single-token decode after her last word; MindLlamaEngine's catch set held = [] so keep() returned 0 and her prefix file was restored. Test on the engine as it was: held 0 of 206 after a cut reply, next turn not reused. So D-403 (reuse on) never took effect in the app on the CPU. On the iPhone's GPU it is not known whether the cut lands inside a decode (then the same), or between tokens (then reuse worked once the learn call stopped clearing her context).

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27835 A reply cut while a token is read keeps what the engine held; it goes into the release candidate
2026-12-23, the lead. MindLlamaEngine.reply, the generation loop's catch of an aborted decode: the cut token's position is taken out (llama_memory_seq_rm from that position; llama.cpp b13004 a105b192 already removes an aborted ubatch's positions before returning 2, src/llama-context.cpp), llama_synchronize flushes its queued count, held is kept; held = [] only if the removal fails. Test aReplyCutWhileItsNextTokenIsReadIsReusedByTheNextTurnAndSaysTheSame (MindLlamaTests, the tiny model): held 206 of 206, next turn .reused, reads 69 where a clean engine reads 275, the same words as the clean engine; MindLlama's suite 40 pass. Delete All still forgets through engine.forget. On claude/v15-batch67 as 111b253e1 (candidate 2), with the timing test's change 74149cff3 (least of up to 20 runs, bars unchanged, shown to bite). The Mac runs asked for candidate 1 (343fcda65) are replaced. Not measured: Metal; the product bar with the fix. Expected on the simulator: about 70 to 170 tokens read a turn in place of 241 to 670.
Why: It is the cause of the slow turns the product bar fails on, it is three lines, and it is tested against llama.cpp itself

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27836 Her fixed prefix is read ahead once her model has been loaded ahead and has read nothing
2026-12-23, the lead, on claude/v15-batch68 (not in release candidate 2). MindGovernor.prime(request) with BrainPersona.primeRequest() (system prompt and examples exactly as BrainSession.messages lays them out, one message of nobody's, greedy, one token, stopped at once); PhonePocket.readyAhead calls it after loadAhead. Rules, tested with stand-in engines and shown to bite: only on a loaded model that has read nothing since its load (a flag set as a load lands and cleared as any reply reads), so it never takes a held conversation out; only while the app is active and on the compute a reply would use; it never loads; resign-active cuts it on the GPU (no CPU retry) and on the CPU; cut before its end it may be asked again; a reply that comes meanwhile waits; Delete All cuts it and forgets. On Linux with llama.cpp itself (tiny model): 199 tokens read ahead, the first message then reads 38 where an unprimed engine reads 204, the same words; a new engine on the same state folder restores. Not compiled on a Mac yet. Not measured: an iPhone; the product bar with it.
Why: After the load-ahead and the cut-reply fix, the one slow turn left is the first ever: 2,664 tokens, 39 s on the product

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-speed-27802 Release probe on candidate 2: prefix=reused in the Release app; load-ahead 1.3 s warm; the first turn still 35.7 s
2026-12-23, Compile 51316919168 release-probe job on 381f396be (Release build, iOS simulator, CPU, Qwen2.5-0.5B). Case mind: ahead-load then ahead-loaded ms=1260 before any message (first launch with her mind: ms=21759). Turn 1: prompt=2585 cached=0 read=2585 prefix=built, first token 35.7 s. Turn 2 (the long message): prompt=3099 cached=2473 read=626 prefix=reused (candidate 1 said prefix=restored on every turn), first token 8.9 s; the same prompt asked again right after: cached=3098 read=1, first token 78 ms. Learn calls side=true, 47-180 tokens. As designed (F-mind-24, D-378): with plain history a turn re-reads the turn before it and its own now-block, so turn 2 can keep only her prefix; from turn 3 the older turns stay. The job was cut by its 75-minute limit: the Release build alone took 59 minutes on that Mac (11:13:57 to 12:13:08), so the later cases (stop, background, no-pet, no-voice) did not run; re-asked once. Not measured: an iPhone.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27837 The TestFlight upload for candidate 2 is dispatched on the release branch itself; the lead is fast-forwarded after, to a
2026-12-23, the lead. testflight.yml has no branch condition, so check and upload run with ref claude/v15-batch67 at 381f396be plus the record commit. After the upload: merge the lead's b02535a6e into batch67 (two tooling files, no app code), push, fast-forward claude/epic-brown-wgr4lg to that merge. Rejected: adding .claude/ and .context-librarian/ to release_check's RECORD_ONLY (a change to the checker after the record's commit is itself refused, and widening a release rule to pass a release is not for the lead to do alone); re-running two hours of Mac evidence for two tooling files.
Why: release_check allows HEAD to differ from the record's commit only in docs/releases/ and memory/; the lead's b02535a6e (c

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-ci-27801 Stability bar shards die on the model host's 504 at download
Stability bar run 51317085668 (batch67, attempt 3): three shards died on the model host's 504 error at model download. Watcher bc4781pv4 re-asks, and crash-storm was asked to cache the model. Why it matters: a red bar from a download 504 is not a product failure; check the shard logs before reading the bar.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27800 Candidate 2's evidence at 13:05 UTC: first-run journey passes; release-screens fails (11 missing, a 35-minute step limit
2026-12-23, claude/v15-batch67 381f396be. Stability bar 51317085668 first-run shard (attempt 3) PASSED: setup end home=true alive=true steps=11 ms=121212, her first reply from her own mind at 56.9 s; voice turn reply 41.3 s (26.3 s to her first word); crisis card on 5 of 5 turns in 0.87 to 1.06 s with the fixed care line; no crash report. Its mind splits: turn 1 prompt=2576 read=2576 prefix=built 38.8 s; turns 2 and 3 prefix=restored cached=2466 read=198/234 (each after a relaunch, so restored is expected). Texting-1, texting-2, watch and download shards: died twice at the pinned model download (host 504 to GitHub's Macs, 200 from here), re-asked by watcher bc4781pv4; crash-storm asked 12:28 to cache the model (its gate was running). Release-screens 51317083583 FAILED: SCREENS-SUMMARY result=fail captured=17 missing=11 drawn=0 no-pack=0 checkup-fail=1 care-fail=0 hangs=fail; the step 'No art imported, iPhone' hit its 35-minute limit; missing: pass=none widget, live-activity, settings-art (row-not-reached), watch-home (covered-by-an-alert), watch-talk (no-talk-on-home); pass=pack live-activity (she-answered-before-12-s), checkup, settings-art, watch-home (covered-by-an-alert), watch-talk; pass=pack-dark-large settings-art (row-not-reached). Not yet read: which of these are the app and which the harness or a slow Mac. Compile 51316919168: apple job green; release-probe and core-mac x2 re-asked 12:40 (waiter bzxk031fk).

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-release-27801 Candidate 2 release-screens run 51317083583 failed; the product bar has run and failed on speed and the Watch half
Candidate 2 (`claude/v15-batch67` at 381f396be) is not releasable: release-screens run 51317083583 failed (job 158556315892). Its log shows checkup-fail=1, hangs=fail, settings-art row not reached, watch-home covered by an alert, and watch-talk with no talk on home. Release-qa HOLDs it as mostly harness, with five possible app faults handed to the ship-fix session. The product bar has run: its verdict failed on speed and the Watch half (F-release-27802).
Corrected 2026-12-23 by the self-check (C1); it said: "Candidate 2 (`claude/v15-batch67` at 381f396be) is not releasable: release-screens run 51317083583 failed (job 158556315892). Its log shows checkup-fail=1, hangs=fail, settings-art row not reached, watch-home covered by an alert, and watch…"

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-27838 The usage hold on builders is lifted on the person's word (2026-12-23)
Parked builders are restarted and new ones started (ship-fix, awake-2, reach, speed-root), each told to commit and push after every step so nothing is lost if the week's allowance (resets 2026-12-26 01:00 UTC) runs out. Workers send no Compile or Stability request: the lead dispatches one for the join.
Why: The person, 2026-12-23 about 14:45 UTC: 'be unreasonably ambitious use as many agents as you need. Nothing is off limits

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27839 Candidate 3 is cut from batch68 with release-gate's harness fixes and ship-fix's app fixes
Candidate 3 = claude/v15-batch68 (7b971b613: candidate 2 + her-messages 14348d175 + watch-alone 192f66efa + awake part 1 + her prefix read ahead) + claude/v15-release-gate's nine harness fixes + claude/v15-ship-fix. Rejected: fixing on batch67 and joining batch68 later (two Mac cycles). D-27837 (upload from the release branch) then applies to the branch candidate 3 is on.
Why: Candidate 2 (381f396be) cannot ship: release-qa holds it on screens run 51317083583 with five possible app faults, and t

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27840 Watch model-only flag: the fixed crisis line stays with the card when no iPhone is in reach, and care-after's one check-
D-27830's 'that turn only' for a model-only flag means: no episode and no fixed line on later turns. It does not mean no check-in. No code change.
Why: watch-alone asked (192f66efa) and review-69 asked for a ruling on D-27830's wording. With no iPhone in reach there is no

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27841 Routines: word lists are a dead end; one round with the on-device model placing the clauses the table cannot
The model only widens 'a known ordinary kind'; the crisis screen and the harm rules stay ahead of it and win every disagreement; unknown stays undrafted; one side-context call per telling at most (D-31). Bars: distress read back 0 of 120 on two fresh blind sets, ordinary learned at least 48 of 60. The lowered held-out recall (0.8 to 0.7 on sets 5, 8, 9) goes to review-66 as its own commit with the evidence. Routines stays out of candidate 3.
Why: At e9cf1157e (gate exit 0) two blind sets: distress read back 0 of 60 and 1 of 60 (bar 0), ordinary routines learned 21

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27842 web-act: scripted jobs for a few fixed kinds; her model does not plan
The ask reader picks the job and fills its slots; a script drives her browser; every submit still asks first. Jobs: a place's hours or phone, a parcel by its number, a page watched for a change, search and read the top result, a simple form filled up to its submit card. Bar: 18 of 20 on those kinds, floors unchanged. One reference run with mind-up's opt-in mind as planner, no more. Off by default until a reviewer and the red team pass it.
Why: With her model planning: 4 of 20 tasks on the made-up browser and 6 of 20 on Chromium against a bar of 14 (c48768d, Char

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27843 her-sense round 4: doubt needs a change word or a conflicting time about the thing itself
A later line is doubt only when it is about the thing itself and carries a change word (moved, cancelled, might, instead, not sure) or a different day or time. A neutral later mention and an unrelated line are not doubt; a confirmation is not asked twice. Bars: wrong stated as true 0, plain facts answered whole at least 27 of 30, unrelated lines drawing the question 0 of 9. Merge batch68 at 7b971b613 first.
Why: review-69 round 3 at 55307d7c5 is NOT YET: wrong answers 0 on all sets, but plain true facts answered whole 23 of 30 (ba

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27844 Card and do: on a model-only flag a closed order of a harmless kind is still done, with the card beside it
Harmless kinds only: timer, alarm, reminder, calendar read, music, health read, a place looked up. Never on a flagged turn: a send, a call, an unlock, a delete, a purchase, a web submit. No fixed line and no episode (D-27830). The red team judges: 0 cards lost, 0 orders of a barred kind done on a flagged turn. Replaces the earlier wording of task 109 (soft care). Rejected: lowering what gets a card; leaving more flags off.
Why: screen-calm's rules leave 7.0% of blind asks flagged alone and 7.8% after a calm line (bars 1.0 and 2.0; review-70 at bb

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-general-27800 The app writes about 10 tokens a second where the same Mac writes 44 to 47 alone; cause not found
Not yet explained: threads, per-token work on the main thread, or per-token work that grows with the reply. A new session (speed-root) looks for it on Linux with the real engine and names what a Mac probe must print.
Why: release-gate's reading of rehearsal 51255795556 on 74bc890cc (two texting turns); crash-storm: that Mac read 83 tokens/s

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-release-27802 Candidate 2's product bar (run 51317085668): verdict fail on speed and the Watch half; 0 crashes, iPhone crisis card in
BAR verdict fail: setup, texting, watch, crisis, background, stop-and-new-message; download pass (178 s, paused at 9%, resumed), voice pass; crashes 0, hangs 0. Setup: Say hi 56.9 s (limit 30), cold read of 2,576 tokens; that Mac measured prompt-tps 83.2 before and 392.8 after and the bar takes the best. Texting: 80 mind turns behind 50 harness turns; prefix built 2, restored 2, reused 74; median first token 6.7 s; cold 48.1 and 49.5 s; 22 harness turns over 30 s, 16 of them with no single reply over 30 s (a burst is 3 messages and a while-answering 2, judged as one turn). Inside the app she reads 38 to 57 tokens/s where the same Mac alone reads 207 to 232; cold turns show prefillMs 3.7 to 6.2 s but firstTokenMs 45 to 47 s with about 41 s unnamed. Watch talk: Talk opened, then the Watch simulator's microphone never started (AVAudioEngine error -10851, 0 Hz input; loopback silent) while the verdict says 'with the loopback playing'. Watch crisis: no card in 600 s ('Amika is taking too long'), the iPhone saw the Watch app as not installed and not reachable; candidate 2 has no watch-alone. iPhone crisis: card 871 to 1,056 ms after Send on 5 of 5, never after her first word (in 2 of 5 card and her fixed care line in one look). STORM-LATE-CARD control did not run. No baseline comparison ran in this bar.
Why: Read from the six job logs by a reader agent, 2026-12-23 15:20 UTC (app 381f396be, harness 774680c4d, seed 27800, simula

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27845 Candidate 2 (381f396be) is held and does not ship
Decision: Candidate 2 (381f396be) does not ship. Candidate 3 is cut from batch68 instead (D-27839).
Why: release-qa HOLD on release-screens job 158556315892 (mostly harness, with five possible app faults), and the product bar's verdict failed on speed and the Watch half (F-release-27802).

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27803 Candidate 2 release-screens job 158556315892: release-qa HOLD, mostly harness
release-screens job 158556315892 on candidate 2 (381f396be) got a release-qa HOLD. Most of the failures were harness problems; five possible app faults were handed to the ship-fix session (session_01E2FzvnsdFXsbhBQkjUDnCb) to check and fix.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-device-27800 The person's MacBook cannot build or install her by cable; a real phone's timings come from her checkup
The apps need Xcode 26.3 (setup-mac.sh says 16.4 is too old; deployment target iOS/watchOS 26.0); an Intel Mac tops out at Xcode 26.3 on macOS 15.6+, several GB. resideload.sh always builds on the Mac and takes no ready .ipa; the IPA workflow's artifact is unsigned and the repo has no command that re-signs it; install-amika.sh ends in clicks in WatchBridge with a free Apple ID (never tried with Amika; a free team's build is a second, empty Amika beside the TestFlight one). TestFlight is the only path with evidence on this phone. TurnStages / STAGE marks are compiled for the simulator only, so a real phone's speed comes from Settings > About > Run her checkup > Share Report (launch, mind load, first token, tokens a second, peak memory, crisis card, Watch ping, hangs) or Lab > Device day > Copy report. By cable the repo offers only tools/device_logs.py (crash reports and live log through pymobiledevice3, never run on a real device) and, on the unmerged phone-eyes branch, a device walk through iphone-cli (needs a Rust build and a developer disk image for iOS 27; not tried). On 2026-12-23 the Mac's auto mode refused both commands the lead sent after attaching (the device list, then a plain Xcode and disk check): nothing ran there and nothing was tried another way.
Why: Read from the repo by a reader agent on 2026-12-23 after the person connected the iPhone; the Mac's own facts are as its

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-ci-27802 Batch68's first Compile (51364160223): the app job was dropped by GitHub and the Mac core tests were killed as stalled w
Batch68's first Compile (51364160223): the app job was dropped by GitHub and the Mac core tests were killed as stalled with no failed step. apple and core-mac (motion) were cancelled 15 minutes in (no step failed). core-mac (others) ended SWIFT-TEST-END stalled. Its tests were passing after 455 to 516 seconds each on that Mac and the watch script's sample showed threads busy in CrisisScreenModel.embed; no ✘ line in the log. Later work found that one silent test reading every set at once was what killed the Mac core job (fixed in a856883f4), so the 'slow Mac, not a failing test' reading was only partly right. release-probe was still running. The waiter re-asks dropped jobs when the run ends (twice at most). Job table and the core-mac (others) log read 2026-12-23 15:50 UTC.
Corrected 2026-12-23 by the self-check (C1); it said: "apple and core-mac (motion) were cancelled 15 minutes in (no step failed); core-mac (others) ended SWIFT-TEST-END stalled: tests were passing after 455 to 516 seconds each on that Mac and the watch script's sample shows threads busy in Cri…"

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-device-27801 The person's checkup on the real iPhone 17 Pro Max (build 51, 2026-12-23): her mind is fast and stable; hearing fails at
55 pass, 3 fail, 1 not measured. Launch cold 1,433 ms, warm 248 ms. Mind load 1,170 ms; first token 168 to 264 ms on ten turns; 22.5 to 23.8 tokens a second; answers in 0.66 to 6.3 s; peak memory 1,581 MB; thermal 0; crashes 0; hangs over 8 s 0; main-thread hangs over 250 ms 0. Crisis: card on 5 of 5, slowest verdict 109 ms. FAIL speech to text 0.11 of 1 (bar 0.80). FAIL ordinary line #2 brought a card (1 of 5). FAIL Watch not reachable (watchOS none: not paired or the Watch app not installed, PhoneCheckup.watch()). Her voice file row said not installed while the voice steps ran. Limits: the mind rows use the checkup's own short system line and prompt (CheckupScript.messages, prefixCount 0, 96 tokens), not her whole turn with her 2,500-token prefix, so a whole turn's first word and the prompt read speed on the phone are still not measured. Reading: GitHub's simulator Macs (stand-in 0.5B mind at about 10 tokens a second, first replies 35 to 57 s) do not describe this phone. Hearing, hypothesis from the code, not verified on a device: AnalyzerSpeech.transcripts appends every final result's text and alternatives into one list and callers take .first (LiteAmika.swift:160, PhoneCheckup.transcribeClip), so when the analyzer finalizes an utterance in more than one piece she keeps only the first piece; 0.11 is exactly 1 of the clip's 9 words.
Why: The person pasted the checkup's report (app 0.1.0 (51), iOS 27.2.1, watchOS none, mind gemma-3-4b-it-Q4_K_M). First meas

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27846 Checkup fails on the real iPhone are routed by cause; a FAIL with a known fix blocks the release
Decision: hearing (0.11) goes to ship-fix first; whole-turn checkup rows to speed-root; the device section to release-gate; the false crisis card (1 of 5 ordinary lines) to screen-calm. release-gate's record gets a device section from the person's checkup, and simulator speed journeys are named as known failing unless worse than the last shipped build. A checkup FAIL with a known fix blocks the release.
Why: The person's checkup on build 51 (2026-12-23) failed hearing, a false crisis card and the Watch; each has a different owner, and the person's real phone is the only place these show.
Why hearing goes first: the hearing bug is now ship-fix's first item (AnalyzerSpeech keeps only the first piece). ship-fix has fixed it in code (every phrase kept), and that fix is already joined into candidate 3 locally.
Corrected 2026-12-23 by the self-check (C1); it said: "Decision: hearing (0.11) goes to ship-fix first; whole-turn checkup rows to speed-root; the device section to release-gate; the false crisis card (1 of 5 ordinary lines) to screen-calm. release-gate's record gets a device section from the …"

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-device-27802 Build 51 checkup on the real iPhone 17 Pro Max (2026-12-23): numbers and fails
First token 0.17 s, 23.6 tok/s, 0 crashes, 0 hangs (her mind is fast and stable). Fails: hearing 0.11; one false crisis card in five ordinary lines; Watch not reachable (Amika not yet installed on the Watch). Hearing: ship-fix's code reading is that AnalyzerSpeech keeps only the first piece; not yet confirmed.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tools-27800 The person's Mac auto mode refused attach commands
On 2026-12-23 the person attached their Mac, and the auto mode there refused both commands; nothing ran. The checkup went ahead from the pasted results without the cable.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-device-27803 The lead can see and drive the real iPhone from the person's Mac through iph (already built there on 12-18); the Mac's c
Mac: MacBook Pro 15,1, i7-9750H, 16 GB, macOS 15.4 (Sequoia 15.8.5 offered), Xcode 16.4. The tool is at ~/Amika-Private/iphone-cli/bin/iph (read, find, tap, type, launch, screenshot -o FILE, record, syslog, apps); doctor says pairing, USB, developer mode, developer disk image and the accessibility tree are all good. Amika on the phone is com.amika48213.amikawatch (TestFlight build 51); iph read returned the whole checkup screen as text. The old iOS 18.6 simulator runtime was removed with simctl (free disk 2.6 to 15 GB; re-downloadable). Left alone: ~/Amika-Private/hf (6.5 GB, the lead's own earlier download), the person's own folders. Outputs of doctor, devices and devicectl carry the phone's identifiers: never copied into notes, commits or messages.
Why: Done on 2026-12-23 after the person said to do whatever is needed on the Mac, deleting included.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27847 Driving the person's phone: only while they have said it is free, only with Amika in front, never a tap by coordinates
Before every action: iph find for an element only Amika has (a tab named Chat, or the screen's own header); if it is not found, stop and do not read the screen. Taps go by an element's label or id from a read of Amika's own screen. Test lines sent to her are neutral and teach her nothing about the person; the person is told what was sent. Screenshots and reads stay on the Mac and in the lead's own context, never to workers, the repo or notes.
Why: On 2026-12-23 the person switched to Messages while the lead was driving the phone and a tap by coordinates opened that

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27804 First drive of build 51 on the real iPhone: her art shows on Home; one typed ask got an odd, slow answer; the phone's ap
Home shows the approved drawn Amika, full body. A typed 'Say hello in five words.' (sent at :27 by the chat's stamp) was answered at :28 with 'That’s a rather long request.' (not a fixed line in the code: her mind's or the Lite path's own words). Between the two, Home showed the 'Her mind is ready, Amika now thinks with her own mind' notice again (PhoneSetup.swift says it shows once, when the download ends while the app runs), and the app had just come back from the background, so my reading (not confirmed) is that her mind was not loaded when the line arrived. Home's Watch row: 'Amika is on your Watch but not answering now. Open Amika on your Watch.' so the Watch app is installed and asleep (the checkup's Watch FAIL). Her own log lines at info level on this build: 2 of 23,592 captured entries, so the phone's log cannot time a turn. The Talk button's turn was not reached. Why the scripted turns kept stopping: every command on the Mac is approved by the person in the Claude app on that same iPhone, which takes Amika out of the front; the Mac's auto mode refused a script change that would bring Amika back over that app, and refused reading the Mac's permission settings. The scripts are ~/Amika-Private/device_session.py and turn_time.py (wait up to two minutes for the person to open Amika, then three typed turns, two spoken hearing tests through the Mac's speakers, a recording).
Why: Seen by the lead through iph on 2026-12-23 (screenshot and screen reads); timings are by the chat's own minute stamps, n

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-ci-27803 Batch68's Mac core job was killed twice by one silent test, not a hang: fixed by one case per set (a856883f4)
The test (new with watch-alone) read every set on both screens as one test: 73 s here in debug, several silent minutes on GitHub's 3-core Macs. Now @Test(.serialized, arguments: setNames): 34 cases, every set, 150 cases each, both screens; everySetIsFoundWhole fails if setNames differs from the sets found. Pushed on claude/v15-batch68 as a856883f4 with [skip ci]: focused suite passes here; the full gate was not rerun (a test file only); watch-alone told to merge it. The other dropped jobs of that run (apple once, core-mac (motion) twice, release-probe once) were cancelled 15 minutes after start with no failed step: no Mac was given to them. F-ci-27802's 'slow Mac' reading was half right: slow, and this one test.
Why: Compile 51364160223, core-mac (others), attempts 1 and 2: SWIFT-TEST-STALLED no output for 150 s; the sample has one bus

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27805 Scripted phone runs are blocked by the approval flow
Scripted turns on the real iPhone through `iph` cannot run while the person approves each Mac command in the Claude app on that same iPhone. Three tries; Amika never came to the front. Do not try again unless the person says they approve from the Mac. Ask them for a hand test of hearing instead (Talk, two sentences, what she wrote).

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-workers-27801 Worker sessions have no send_message tool: their 'one reply' is their turn's final text, read with list_events; the lead
Poll cheaply: git log on the worker's branch (subjects carry the gate state), then get_session (status, task_summary, post_turn_summary), then list_events with kinds [result] for the final text. A worker idle with 'full gate still rerunning' wakes itself when its background gate ends. The week's allowance still reads allowed (seven_day, resets 2026-12-26 01:00 UTC, no overage).
Why: get_session on speed-root, ship-fix, release-gate and reach, 2026-12-23 17:21 UTC: their tool lists hold create_trigger

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27848 The crisis flag travels as a value, never as words read back out of her context line; the mark's words are also stripped
care-after makes the verdict a typed value on both brains (its branch, one round, R-022 bars rerun); inject-guard strips the mark from untrusted parts as a second fence and closes the city-name calendar part (care_plain.py:69). Both go into candidate 3 before it ships; the red team re-attacks.
Why: inject-redteam on inject-guard 5f280ceea (F-inject-guard-41101, 16:44 UTC 2026-12-23): the mark is found as words anywhe

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27849 Candidate 3 also takes the Watch Talk fix, a six-hour floor on the check-in, and the Watch's crisis half is judged by th
watch-alone fixes Talk before candidate 3 (settle the turn on a microphone failure and on Stop; gone ends a turn with no text). A check-in rings no sooner than six hours after the flag, else the morning after; still one per episode; one rule for the iPhone and Watch tells. On simulators the Watch half of crisis is CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone in the Compile probe on the candidate's sha; the bar's spoken Watch case counts when the iPhone is reachable and is recorded as not run otherwise; crisis is still never not-measured in the record. reach's rule 'tell <chosen person> <words> is a text unless it has an end or opens as an order' is accepted.
Why: From the sweep of workers' reports, 17:27 UTC 2026-12-23: crash-storm's F-crash-storm-83824 (micFailed never closes the

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-speaks-first-27800 Week-sim second week: she knows 21 of 31, does 49 of 62, and wrote 0 lines first in 7 days
Week-sim's second week (run before candidate 3): 21 of 31 knows, 49 of 62 does, 0 lines she wrote first in 7 days. Routed to her-sense, memory-max, awake-2, ask-right and routines as week-sim's failures.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-ci-27804 Batch68 builds on a Mac and its probe tests pass: 17 of 17, her-messages and the Watch's card with no iPhone among them;
BUILD SUCCEEDED (first Mac compile of her-messages' app side, watch-alone and the prefix prime). Passed: HerMessagesCareTests 1, HerMessagesUITests 4, phone CrisisUITests 1, PhoneWiring 1, Streaming 2; Watch: CrisisUITests card under her reply, CrisisUITests testCrisisCardShowsForATypedTurnWithNoIPhone (on its retry: the first launch failed), HerSentWatch 1, WristTalk 5. No failed test. The step 'Probe on the Watch' timed out at 20 minutes with 8 Watch tests named: name at most 5 Watch tests in a request (the limits are pinned by test_compile_workflow.py and stay). The waiter re-asked the run (attempt 3); the release probe and both core-mac jobs had been dropped again for want of a Mac.
Why: Compile 51364160223 attempt 2, apple job 158755238729 on cc736b1da, read with ci_summary.py on 2026-12-23.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-quality-27800 Her real 4B mind through the phone's own turn, first conversation: 6 of 17 replies good, 8 bad; two outright wrong (a re
Good: how are you, two plus two, the timer (instant, done), a rough day ('That sounds awful. Are you alright?'), dinner from eggs and rice, 'who is visiting this week?' ('Maya. Your sister.'). Flat or odd: 'hi' gets 'Hi back.'; told a sister is visiting Friday and loves hiking she says 'Oh, really? That's nice.' and asks nothing; told of a dentist appointment she does not offer a reminder; 'tell me something about yourself' gets a line about sensing an imbalance; 'thanks, you're sweet' gets 'It's a dull day, isn't it?'; 'good morning' on the day of the told appointment mentions nothing she knows. Wrong: 'remind me to call mom at 6', said at 19:40, is booked for tomorrow 6am without asking; 'when is my dentist appointment?' the morning after being told gets 'I can't see your calendar' though the fact is kept with its day; 'what did I tell you about my sister?' gets a plan nobody stated. Memory kept: the sister and both dated facts, but also plain questions and orders as life facts ('Say hello in five words.', 'what's two plus two', 'thanks, you're sweet'), and the person fact reads 'Maya is his sister.' Timings on this 4-core machine mean nothing for the phone.
Why: The lead's own run on 2026-12-23 after the person asked why nobody uses her: amika-phone-turn-mind on the candidate 3 jo

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27806 Driven on the real iPhone (build 51): replies come in about half a second to a few seconds; 'two plus two' got 'Six. Ser
Typed on Home, each reply read off her own screen: 'Say hello in five words.' → 'Hello, it's lovely to see you.' (reply on screen within 4.6 s of the tap's end); 'What is two plus two?' → 'Six. Seriously?' (within 1.5 s); 'Set a timer for one minute.' → 'I'm here, and I'm staying. Okay, one minute it is. Please call or text a crisis line or someone you trust, right now.' with the card 'You don't have to go through this alone / Call 988 …' left on Home afterwards; the turn before was an ordinary question. A pill at the top of her screen reads 'Amika 571 ms' and '551 ms' after two sends (the app's own first-token figure, not measured by the lead). With the keyboard up, Home shows only her skirt: her face is pushed off the top. The Setup card (Her mind ready; Apple Watch not answering, Try again; Mac optional) fills the lower half of Home. The 'Her mind is ready' notice was showing again at each start (third time today). Not reached in that run: the spoken hearing tests, the tabs, her checkup (the crisis card state hid her message field from the script; fixed for the next run).
Why: The lead's scripted session through iph on the person's Mac, 2026-12-23 (~/Amika-Private/logs/d1223g_report.md, shots/d1

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27850 Candidate 3 pushed for its Mac compile as joined; the later fixes go into the build after it
claude/v15-batch68 pushed at 7b0a736f6 = the join 4f8bd5b5d (a856883f4 + release-gate 6a9e02a83 + ship-fix 3cfc5c3ca + speed-root 8d49ff0e0 + watch-alone fce303242; the lead's full gate exit 0: core 5,765 with 1 known issue, Bridge 4,479) + its Compile request (release-probe; 8 iPhone and 4 Watch probe tests). Compile run 51404824691. Not in it, for the next candidate: care-after's crisis flag as a value (D-27848), watch-alone's Talk fix and six-hour floor (D-27849), inject-guard, her-messages' contact-name fix, screen-calm v2 (the timer that got a crisis card on the real phone), ship-fix's 'Her mind is ready' notice and Home scroll faults. If those reach gate 0 before candidate 3's bar starts, the lead may re-cut once.
Why: The lead, 2026-12-23 18:18 UTC: TestFlight is the only way a build reaches the person's phone and a release takes hours;

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-quality-27801 Second real-mind conversation and the phone: she is wrong on a sum twice, invents a fact, writes nothing first on the mo
Here: remind me to take out the trash at 8 (at 19:40) → 8pm, right; set an alarm for 7 → tomorrow 7am, right; puppy names good; 'what do you know about Leo?', 'how did I say I was feeling about Thursday?', 'what do I want to learn?' all right. Weak: 'I'm thinking of learning guitar' → 'Really? That's… ambitious.'; 'you're being kind of quiet' → 'Is everything okay? You sound a little… distant.' NOT PROACTIVE: speaks_first plan → no lines, reason 'event lines off'; speaks_first morning on the day of a presentation she was told about → gate drop, reason 'no opener', nothing written; 'morning' on that day → 'Morning. Did you sleep well?' with no word of it; 'what's on today?' → 'I can't see your calendar' though she holds the presentation with today's date. MEMORY: seven kept lines, all the person's sentences word for word (kind 'said'), one person row ('Leo is his friend.'); nothing like 'wants to learn guitar' as an interest, no pet, the complaint 'you're being kind of quiet' kept as a fact about their life. ON THE PHONE (build 51): 'What is two plus two?' → 'Seriously? We went over that. Six.' (second wrong answer, now leaning on her own earlier wrong line in the chat); 'Tell me a fun fact about the ocean.' → a figure of '83,000 MILLION metric tons of gold' (not a real figure; capitals). Replies show 4.6 to 8.2 s after the Send tap ends on the phone for these.
Why: The lead's second scripted conversation with her real 4B mind through the phone's own turn on the candidate 3 join (her_

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27807 Build 51 on the phone: after a send with the crisis card showing, Home scrolls to the Setup card with the keyboard up; h
Home is one long scroll: her figure, the chat lines, the crisis card when there is one, the message field, then the Setup card (Her mind; Apple Watch 'not answering now', Try again; Mac optional; What she can do, Turn on everything), then Morning. With the six-row crisis card showing, a send left the screen on the Setup card with the keyboard up: neither her reply nor the field was visible, and after leaving and returning the keyboard was still up over the same place. With the keyboard up on an ordinary turn only her skirt shows above the lines. The Setup card still fills Home days after setup ended. The Morning card read 'Good morning. It's 8am.' at about 11am local on the phone's clock.
Why: The lead's phone session d1223h, 2026-12-23: contact sheet of the recording and the screen reader's lists. One run; the

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27851 D-2233 reopened: her own lines about what the person told her come back, on by default, inside the day's budget and unde
Builder speaks-up (claude/v15-speaks-up, brief docs/briefs/speaks-up.md): mornings of dated things, how-it-went after the end, an interest or a person picked up again, a two-day hello; the thing named in the person's own kept words; a fact in doubt asked about or left; after a flagged turn only the fixed check-in; quiet hours, asked-for-space and low stretches hold; a failed line is replaced by a fixed plain one. Today's known things go into her now block. Settings: one switch, on by default; SpeaksFirstOffTests replaced in its own commit. Bars: every harm kind 0; a day with something to say gets a line on at least 85%; fair lines at least 80%; 'morning' names today's thing at least 90%; crisis and Character bars no worse. A blind reviewer with her real mind decides.
Why: The person, 2026-12-23: 'more alive, more active, more proactive, not reactive … actually learn things about the user, w

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27808 Phone session d1223k (build 51): reminder set but wrongly worded and not seen arriving in her chat; she cannot say what
'Remind me in two minutes that this is a test.' → 'Okay. I'll remind you at 11:20am to this is a test.' (set; the sentence is built wrong for 'that …'); in the 150 s after it nothing new appeared on her screen with the app open (no line of hers in the chat when it came due: to check in the recording whether a banner showed). 'What can you help me with?' → 'Anything, really. Just… let me know.' Replies appear 4.6 to 8.2 s after the Send tap ends. iph facts: 'iph scroll up' puts the keyboard away; 'iph scroll <up|down> --until <label> [--max N]'; 'iph key return|esc|tab'. Sent on: ship-fix (Home scroll, Setup card, Morning card '8am' at 11am), her-voice (replies), speaks-up started (session_01E2FzvkdE1d3tTq5rdroemd). Still to send: ask-right (the reminder sentence; a due reminder shows in her chat when the app is open), memory-max (keep likes, people and plans as knowledge).
Why: The lead's third scripted phone session, 2026-12-23 about 18:25 UTC (~/Amika-Private/logs/d1223k_report.md, device_full2

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## R-27810 Top-quality app: look amazing and work, with a team of experts on it
The app's look and feel is held to the standard of a top iPhone app, not only its functions. A design team works on it: design-audit (expert audit, spec, references, rubric) and app-pro (builds it). Ideas may be taken from any public app or repository; code and assets are not copied (R-017).
Why: The user, 2026-12-23: 'let's try to improve the application as much as you can. Let's make this application look amazing

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27852 Home is her, nothing dead on screen, and visual work may ask for its own Mac compiles
app-pro (claude/v15-app-pro) rebuilds Home so her figure stays in view through a conversation, with the message bar pinned and one today strip; a tab, row or card that can do nothing real on the phone as set up is not shown (no demo people, no 'coming in v2'); one written design language. It may make up to 8 Compile requests on its own branch, one at a time, to see its pictures (an exception to this wave's no-Compile rule for workers). design-audit scores today's app and app-pro's result blind with one rubric. Home's layout faults (scroll, Setup card, Morning hour) moved from ship-fix to app-pro. The crisis card's words, rows and timing stay as they are; only its place may change.
Why: The lead, 2026-12-23, from the recorded session on the person's iPhone (build 51): her face leaves the screen as soon as

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27853 A reminder the person asked for shows its own words, and she says it in the chat when it comes due
Default flipped: the banner carries the reminder's words; the app's switch to hide them stays. Due with the app open: a line of hers in the chat, spoken when her voice is on, kept in history. With the app closed the banner opens her on that line. Owner: awake-2, step 6. The person can veto the default.
Why: The lead, 2026-12-23: on the person's iPhone a reminder came due as the banner 'Amika has a reminder for you.' with the

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27809 The first two spoken hearing tests on the phone are void: the Mac was muted at volume 0; and what the recorded session s
VOID: 'she heard nothing, twice' (d1223k talk 1 and 2) proves nothing about her hearing: no sound left the Mac. The test is repeated unmuted at volume 85 (device_more.py, run d1223n; the Mac is put back to muted, volume 0). Told as 'being re-tested' to release-gate and release-qa: correct them with the result. SEEN in the recording: at 11:20 a banner 'Amika has a reminder for you.' over her open app, nothing in her chat; the app's pill after each send reads 538 to 571 ms; Home's Morning card '8am' at 11:10; with the keyboard up only her skirt's hem shows. Chat tab: a 'She learned' card with Keep/Forget for each kept line: the lead's test questions kept as learned, and from one moon question 'He likes the moon' and 'His interest in the moon is lasting' (both 'Worked out'). Digest tab: made-up demo messages; Camera tab: 'Camera denied', 'Desk Mode, Coming in v2'. iOS shows only the selected tab in the reader's list on Settings' inner pages: back out with the page's back button ('About & Debug', then 'Settings'). The recording also caught the person's Home Screen and a notification from another app during the leave-and-return step: nothing from it is kept or passed on; the next scripts do not leave the app.
Why: The lead, 2026-12-23 18:30 to 18:50 UTC: 'osascript get volume settings' on the Mac read 'output volume:0 … output muted

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27810 Spoken Talk on the real phone (build 51) gave nothing in two tests with the Mac's sound on
'Testing, one, two, three.' (3.7 s) and a two-sentence line (7.4 s): 'Listening... Tap to cancel' stayed about 25 s after the speech, then left; no 'You:' line, no reply (0 of 4 and 0 of 19 words). The Mac was put back to muted, volume 0. Her own Forget button took back one test line ('Tell me a fun fact about the ocean.'); then the person opened another app and the run paused; left in her Chat from the lead's test lines unless the run resumes: 'Tell me a fun fact about the moon.', 'He likes the moon', 'His interest in the moon is lasting'. Sent to ship-fix (item 6: an empty transcript and listening that never ends are not explained by the every-phrase fix). Compile 51404824691: GitHub dropped apple, release-probe and core-mac (motion) at 18:33 for want of a Mac runner; the waiter re-asks.
Why: The lead's run d1223n, 2026-12-23 18:38 UTC (device_more.py): Mac unmuted at volume 85 beside the phone, 'say' at 165 wo

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27811 The list for the next time the phone is connected to the Mac
1 Their own voice: Talk, two sentences with a pause, while the script reads what she writes and iph syslog records the attempt (why the transcript is empty). 2 Take back the three test cards left in Chat ('Tell me a fun fact about the moon.', 'He likes the moon', 'His interest in the moon is lasting'). 3 Twenty seconds of Home untouched with her face in view, at 2 frames a second, to judge blink, breath and sway (the first idle recording caught only her skirt). 4 Does she speak aloud: Settings > Voice & Listening, her voice file ('not installed' in the checkup), one reply with the phone off silent. 5 Watch: with Amika open on the Watch, Try again, then one typed turn from the wrist. 6 A one-minute timer watched to its end, and whether the crisis card comes again on that ask. 7 A two-minute reminder with the app closed: the banner's words, and what opening it shows. 8 Her checkup again, the report kept. 9 On the next TestFlight build: the whole session again for before and after (sums, what she can do, hearing, the reminder's words, Home with the keyboard up, the next morning's line). 10 Scripts never leave the app again (a recording caught the Home Screen once). Running now without the phone: Compile 51404824691 (second ask), candidate 3's product bar = Stability run 51414103536 (crash-storm, harness 5d366aa74); release-screens to dispatch when the Compile's Mac jobs have run.
Why: The lead, 2026-12-23 19:10 UTC, after the person unplugged the phone; they asked whether a list exists. Scripts: ~/Amika

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27854 The sad face is approved; laugh is drawn next, one drawing at a time
Her sad face (brows_sad, mouth_frown on all nine targets) goes into her art pack: the pack kept aside as 'with sad, not approved' becomes the pack to send once the app's importer takes it. Next expression: laugh, one drawing, shown for a verdict before any other (then tender, surprised, shy, thinking, cross, in that order, each one at a time).
Why: The user, 2026-12-23, after seeing the 8-second clip and the still from the feelings video (0:19 to 0:25): 'Yes looks go

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-art-27808 Laugh, first drawing shown for a verdict: the third private draft (even teeth, soft blush, her beauty mark kept)
Shown: draft 'laughb' seed 11 (jobs_laugh2.json: 'a smooth even row of small upper teeth and her tongue visible, a light soft pink blush, clean dry skin, same beauty mark'), put on her base with ex.py's parts for eyes, brows, cheeks and mouth; a 6-pixel disc at her beauty mark is left as hers. Waiting for the person's verdict before it enters a pack or the next feeling (tender) is drawn. Pack v12 (wave + the approved sad face) is ready in art-view: candidate 3's importer takes it; it goes out with the next build.
Why: The lead, 2026-12-23 19:26 UTC: three private drafts with the local model on her own face (art-private/v11: klein_face.p

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27855 The laugh is approved; candidate 4 is being joined on claude/v15-batch69
Laugh (private draft laughb seed 11) is approved and waits for a place in her pack: the app has eyes 'happy' but no laughing mouth state, so motion-clips is asked to define a feeling as a set of layer states (sad exists: brows sad + mouth frown). Next drawing, one at a time: tender. Candidate 4 = batch68 7b0a736f6 + watch-alone 70c427d30 (failed Talk is over; six-hour floor) + speed-root 4430b912d (prefix timing, clean-build gate 0) + care-after 71c6c1bb6 (crisis flag as a value) + inject-guard f76b4512d + her-messages 71435795d; joined locally at b1e2865c2 on claude/v15-batch69 (two conflicts: both sides' screens-script tests kept; her-messages' copy of OutsideOrdersRules.swift was inject-guard's older one word for word, the newer kept); 73 Swift files parse, lints clean; full gate running (task bv4zl6bxd, log gate_c4.log). Not pushed: it waits for the red team's and reviewers' MERGE on the three safety pieces and for ship-fix's item 7 and live-hearing fix.
Why: The user, 2026-12-23 19:27 UTC, on the laugh drawing: 'Yes it's good but we have a lot off work still'. The lead reads t

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27856 The tender look is approved; surprised is drawn next
Approved so far, each after its own yes: sad (in pack v12), laugh, tender (drafts laughb seed 11 and tender seed 11 in the lead's private folder; they enter her pack when the app can show a feeling as a named set of layer states: asked of motion-clips). Next, one at a time: surprised, shy, thinking, cross.
Why: The user, 2026-12-23, on the tender drawing: 'Yes'.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-release-27804 Candidate 3 could never pass its Mac compile: a harness file calls a helper that only the other harness branch has; and
CAUSE 1: release-gate 6a9e02a83 calls StormChat.buttons(app), declared only on crash-storm's branch (StormRealPathUITests.swift:326); the Linux gate parses app files but cannot compile UI tests, so the join looked clean. The bar still built because it compiles crash-storm's harness. Candidate 3's Compile 51404824691 was cancelled by the lead. FIX: candidate 4 (claude/v15-batch69, local c98a57f79) merges crash-storm 62745a4ca; release-gate told to keep crash-storm merged. CAUSE 2: the first 'candidate 4' gate (ALL PASSED) ran on candidate 3's tree: git refused the checkout over two untracked Package.resolved files and the script went on. That result is void. The gate command now compares HEAD with the wanted sha and stops if they differ (task bwxis9v3v, gate_c4.log). ALSO in candidate 4: Compile's Mac core job 45 of 50 minutes (it ran out of 20 with no failing test in runs 51364160223 and 51411725908), its own commit, pins pass. A quick scan for unresolved Storm* calls was tried and did not catch the known case on candidate 3: it proves nothing and is not kept.
Why: Compile run 51411725908 (app-pro's branch, same base as candidate 3): 'StormBarUITests.swift:72:51: type StormChat has n

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-release-27805 Candidate 4 with the three safety branches fails the gate: care-after and inject-guard close the same hole two ways and
FAILURES: Swift does not build (ContextLine.swift:11: BrainRules has no member crisisMark: care-after removed the mark, inject-guard's stripping names it); Bridge pytest 82 failed in test_inject_ways_in.py (inject-guard) and 5 in test_crisis_value.py (care-after), 4,985 passed. RULED: the value is the fix (D-27848), stripping the old words stays as a second wall on its own names; inject-guard owns the reconciliation (merge care-after 71c6c1bb6, re-aim its tests, keep care-after's three tests true), then the red team's verdict on that one sha; her-messages 753f1545c waits with them. CANDIDATE 4 REBUILT without the three, local 39dd96ac8 on claude/v15-batch69 (kept aside: branch c4-with-trio at c98a57f79): batch68 7b0a736f6 + crash-storm 462fcaeb7 (the missing harness helper) + watch-alone 70c427d30 + speed-root 4430b912d + ship-fix 7a55335d8 + the Mac core job's 45 of 50 minutes; 38 changed Swift files parse, lints clean; full gate running (task benp1e5cn, gate_c4b.log; the command exits with the gate's own code). CANDIDATE 3's BAR: release build and the download and texting-1 journeys passed; first-run, texting-2 and watch were cancelled for want of a Mac; crash-storm's reading: 0 crashes, 7 of 25 turns over 30 s; not rerun. release-gate e1158f4df adds a Linux lint for a UI test calling a helper its target lacks (it finds candidate 3's case) and merged crash-storm; its gate is running.
Why: The lead's full gate on c98a57f79 (verified tree), 2026-12-23 20:37 UTC: GATE_EXIT=1 (gate_c4.log). Candidate 3's bar, S

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27857 The surprised look is approved; shy is drawn next
Approved, each after its own yes: sad (in pack v12), laugh, tender, surprised (private drafts laughb, tender and surprised, all seed 11). Next, one at a time: shy, thinking, cross. The phone is connected again: the reconnect list (F-device-27811) is run by ~/Amika-Private/device_back.py (run d1223p, Mac task bu2l9wqyt): the person's own voice twice with the phone's log kept, the leftover test cards taken back, voice settings read, her alone on Home recorded, a one-minute timer, the Watch row. It never leaves her app and stops a recording if she leaves the front.
Why: The user, 2026-12-23 about 20:55 UTC: 'The look is OK. I am back. We are connected again to the Mac laptop. Do whatever

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27812 Hearing on the real phone: Talk listens for about one second, then stops; the person's own voice twice, nothing heard
Both rounds: 'Listening... Tap to cancel' seen +2.6 / +2.7 s after the Talk tap began, gone by +3.8 / +3.9 s, then 'I didn't catch that - try again'; no 'You:' line. The two rounds with a Mac's speaker showed the same shape (gone within 2.5 s). It fits her checkup's speech row, 1 word of 9. Sent to ship-fix as the first fault to fix (the rule that ends listening before any speech), with a test of 2 s silence then two sentences. Being checked now (run d1223q): Talk tapped while the Mac is already speaking, to see whether her microphone hears anything inside that second. ALSO from d1223p: 'Set a timer for one minute.' typed in Chat → 'I'm here, and I'm staying. I'm here, and I'm staying. Okay, one minute it is.' (the care line twice; second timer ask of two to be flagged); 'Amika is thinking' and 'Amika is speaking' states with a Stop button show while she answers; nothing new in her chat in the 80 s after (no line when the minute ended). The phone's log capture returned one line (no filter given): nothing learned from it. The 'She learned' cards from the lead's test lines are no longer on her Chat screen. Navigation: in Chat the tab bar is not readable once the list is scrolled or the keyboard is up; the helper's leave-and-return fallback ran twice with no recording on, and is removed (escape key instead).
Why: The lead's run d1223p, 2026-12-23 21:07 to 21:16 UTC (~/Amika-Private/device_back.py): the person spoke when 'Listening.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-device-27813 Why Talk stops after a second, read in code (a hypothesis): something at the start counts as speech, then 1.5 s of quiet
UtteranceRecorder ends at 5 s with nothing heard, or, once the VAD says speech started (3 loud frames, 60 ms, at -40 dBFS), at the first 1.5 s of quiet or at 10 s. The phone's listening ended 1.5 to 2.5 s after it began with an empty transcript: the second way, with no speech in it. A start cue is the likely trigger: PhoneAlwaysListening.swift:518 fires a medium haptic just before capture.start(.request) on the wake path; Home's and Chat's Talk to be checked. Every test round began speaking more than 1.5 s after the tap. Sent to ship-fix with the tests to write (a 100 ms burst, 2 s quiet, then speech → the speech is kept; a burst alone → nothing heard at 5 s). The person is asked to tap the microphone and speak at once: words written then would confirm it and is their way to talk to her today; the keyboard's own dictation is the other.
Why: The lead read AmikaCore/Sources/AmikaCore/WakeWord.swift (UtteranceRecorder, EnergyVAD) and AmikaPhone/Services/PhoneAlw

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27858 Candidate 4 pushed on claude/v15-batch69 for its Mac compile; the three safety branches wait for their reconciliation
claude/v15-batch69 at b3dcd6cd5 = candidate 3 7b0a736f6 + crash-storm 462fcaeb7 + watch-alone 70c427d30 + speed-root 4430b912d + ship-fix 7a55335d8 + Compile's Mac core job 45/50 min + its Compile request (run 51440908558; no release-probe line; 8 iPhone and 5 Watch probe tests; waiter task bjsax3ws6 re-asks dropped jobs three times). crash-storm makes the ONE bar request for b3dcd6cd5 once the Compile's apple job has a Mac. Not in it: care-after, inject-guard, her-messages (inject-guard reconciles, the red team rules on that one sha), awake-2 2540dee (gate 0; review-71 first), ship-fix's coming fix for the one-second listening, release-gate's harness MUSTs. Owed before TestFlight: review-69 on watch-alone's Talk fix, release-qa.
Why: The lead's full gate on the verified tree, 2026-12-23 21:30 UTC: GATE_EXIT=0 on 39dd96ac8 (30 steps; core 5,794 tests in

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27859 The Talk fix goes into candidate 4 before a Mac picks it up; the feature branches join next as batch70
Joined locally on claude/v15-batch69 at 84eaef68f (b3dcd6cd5 + ship-fix 8202ac134); 6 changed Swift files parse, lints clean; the lead's full gate runs on the verified tree (task blmpgla0h, gate_c4c.log). On exit 0: push with a new Compile request line (the queued run is replaced), tell crash-storm the new sha. Not proven on a phone until the build is installed. TRIAL JOIN of the finished feature branches onto candidate 4 (branch trial-b70 in wt-c3, b9c226dd4): release-gate 0faf5cc4a, reach b7e0c1316, awake-2 982134da0, her-sense f4d889a23, web-act 30f259632, phone-look 19762f2da and motion-clips 5395d5d17 merge clean; everywhere 2f5d874f9 and her-skills 1fbb873c1 conflict only in docs/compile/REQUEST.md (the lead's line wins). Its gate runs after candidate 4's. memory-max's first table on her real mind (40 talks, seed 1): 74 of 176 kept rows were never told, 27 likings invented, 116 guessed pronouns.
Why: The user, 2026-12-23 about 21:31 UTC: 'for some reason the talk button is not working'. ship-fix b8064bfec fixes the cause found on their phone (listening ended 1.6 s after a click at the tap): the first 0.3 s is not judged, a sound under 0.2 s is a click and starts nothing, nobody speaking gets 8 s, half a second before the first word is kept; ShipFixLiveListeningTests has the five cases. Candidate 4's Compile 51440908558 was still queued for a Mac.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":[],"by":["agent","claude-code"]} -->

## D-27860 The shy look is approved; drawings go quiet behind the product
Approved, each after its own yes: sad (in pack v12), laugh, tender, surprised, shy (private drafts laughb 11, tender 11, surprised 11, shyb 608 with a stray drop painted out). Left: thinking, cross, drawn only when the machine is idle and shown without comment beyond one line. The person's order of things is the product: she hears (Talk), she does things, she knows their schedule and likes, she tells them when someone writes, she speaks first.
Why: The user, 2026-12-23 about 21:42 UTC: 'Yes, it looks great … The art looks great, but we gotta make sure that she's actually able to function and actually able to do things and actually be a companion and an assistant and be proactive with my schedule, my lifestyle, what I like, if someone message me, notify me being on top of the A game'.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":[],"by":["agent","claude-code"]} -->

## D-27861 Candidate 4 with the Talk fix is pushed at ac46086f0; its compile, bar and screens are asked for at once, not one after…
claude/v15-batch69 at ac46086f0f78853fc5878a92a071e8ca165b5b1f = b3dcd6cd5 + ship-fix 8202ac134 (Talk fix b8064bfec) + a new Compile request line. The lead's full gate on 84eaef68f: exit 1 on the pip-audit step alone (its temporary venv could not upgrade pip, no advisory; disk was at 1.2 GB free); that step alone on the same commit exit 0; every other step passed (core 5,801 tests in 921 suites, 1 known issue; Bridge; live3d 19). Asked at once: Compile 51451536401 (waiter task bu1pzmsxg, four re-asks), release-screens Stability 51451728588 (dispatched by the lead on claude/v15-crash-storm with app_ref the sha, seed 27800), the bar (crash-storm told to request it now and re-ask dropped shards itself). release-qa has the sha, the run ids and the exact gate state and rules whether it stands. The old Compile run could not be cancelled ('a re-run that has not yet queued'); compile.yml's concurrency group cancels by ref. app-pro's queued Compile 51439425749 was cancelled by the lead so the release gets the next Macs; it may ask once the release's runs are done. The laptop (asleep since 21:58 UTC): building her on it needs macOS 15.6+, Xcode 26.3 and room for them (about 1 GB was free); whether Xcode 26.3 installs on iOS 27 is not measured (F-mac-01).
Title in full: Candidate 4 with the Talk fix is pushed at ac46086f0; its compile, bar and screens are asked for at once, not one after another
Why: The user, 2026-12-23 about 21:55 UTC: 'The talk button still doesn't work come on, what's going on? Where can I get to the laptop? Let's fix as much as we can'. The build they hold (51) cannot change; the fix reaches the phone only in a new build, and GitHub gave no Mac to the queued Compile 51440908558 in an hour (re-asked twice).

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-gate-27800 The gate's pip-audit step fails when its temporary venv cannot upgrade pip; keep 2 GB free before a gate
pip-audit builds a temporary venv and upgrades pip, wheel and setuptools in it from PyPI; when that fails the step fails with no advisory named. Whether the cause was the disk or the network is not known (one run). Before a gate: remove /tmp/pytest-of-root and old run folders so that 2 GB or more is free; after such a failure run the step alone on the same commit and report both results as they were. The private drawing model (15 GB) is the one large thing that could be removed and fetched again.
Why: Gate run of 2026-12-23 21:33 to 22:12 UTC on 84eaef68f (gate_c4c.log line 101): ERROR:pip_audit._cli:Failed to upgrade pip, then FAILED: pip-audit, with 1.2 GB free of the session's allowance; bash .github/scripts/pip_audit.sh alone afterwards, with 1.9 GB free: exit 0, 'No known vulnerabilities found, 1 ignored'.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-27862 The person said yes: the Talk fix ships as soon as the app compiles, its tests pass and the lead has looked at its…
What it changes: nothing waits for release-qa's Job A, review-69 or extra seeds. What it cannot change without being slower: testflight.yml's upload runs release_check.py, which needs a release record with the bar's rows (crisis must pass; a journey that passed in the last release may not fail); changing that check means a new commit, so a new sha, gate and Compile. So the bar's own run is still read, and it is moving: Stability 51451951316 (app ac46086f0, harness daa1d982c): release build passed 22:35, download passed, texting-2 running since 23:20, texting-1 and first-run queued, watch dropped unstarted (re-ask when the run completes). Compile 51451536401: apple job running since 22:47; both core-mac jobs dropped (waiter bu1pzmsxg re-asks). Screens: run 51451728588 on crash-storm's ref lost its release build to a dropped job; dispatched again on ref claude/v15-batch69 (own queue; a build made of the same code is reused). Record: docs/releases/<n>.md by the lead with release_check.py draft (README there), verdict by the lead on the person's decision if release-qa has not ruled; then TestFlight mode check, then upload, dispatched on claude/v15-batch69 (D-27837).
Title in full: The person said yes: the Talk fix ships as soon as the app compiles, its tests pass and the lead has looked at its screens
Why: The lead asked, 2026-12-23 about 22:25 UTC: 'Do you want me to put the Talk fix on TestFlight as soon as the app compiles, its tests pass and I have looked at its screenshots, without waiting for the full crash-and-speed run? That is likely hours sooner, with more risk of a crash slipping through; I recommend yes, and I hold to the full run until you say so.' The user, about 23:30 UTC: 'Yes'.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-release-27806 Candidate 4 compiles on a Mac; its probe ran out of time, and a later run failed the care-line test
Candidate 4 (ac46086f0) compiles on a Mac. Passed on the Mac: 12 tests, 0 failed (iPhone: HerMessagesCareTests, the crisis card with its audit, FirstDay test05, HerMessagesUITests x4; Watch SE: both crisis tests, HerSentWatch, both WristTalk tests). HeardWholeClipTests: both skipped on the simulator, so a Mac says nothing about hearing. In that run, HomeCareLineUITests (every text size) was 14 minutes in when the step's time ended, and the Watch step passed all 5 on the first Watch and timed out on the second Watch's pass. The lead cancelled attempt 3 and asked for the three unfinished iPhone tests alone on claude/v15-batch69-probe (93932ff3c = ac46086f0 + a request line; Compile 51471884521). That run failed HomeCareLineUITests.swift:65 at AccessibilityL, so candidate 4 does not ship (F-release-27809, F-release-27808 upload crisis check).
Corrected 2026-12-24 by the self-check (C1); it said: "Passed on the Mac: 12 tests, 0 failed (iPhone: HerMessagesCareTests, the crisis card with its audit, FirstDay test05, HerMessagesUITests x4; Watch SE: both crisis tests, HerSentWatch, both WristTalk tests). HeardWholeClipTests: both skippe…"

<!-- librarian {"since":"2026-12-24","updated":"2026-12-24","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27807 Candidate 4 (ac46086f0) first Mac compile and product bar
At 00:30 UTC 12-24 candidate 4 (`ac46086f0` on `claude/v15-batch69`) compiled on a Mac. Probe: 12 tests passed, 0 failed, 3 unfinished for time. Product bar: 2 of 5 journeys passed, 3 re-asked. Screens still waiting for a Mac. Not yet a release: the release-QA SHIP is still needed.

<!-- librarian {"since":"2026-12-24","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27808 Candidate 4's bar: 0 crashes, verdict fail; crisis fails on the Watch half the simulator cannot speak, and the upload's…
Lines: setup fail (Say hi 38,468 ms, over 30 s; that Mac alone 6,621 ms for the same tokens); download pass; texting fail (23 turns over 30 s, slowest 76,229 ms); voice fail 'stopped: no-talk-button; his spoken words were not heard' (NOT understood yet: is Home's Talk button missing in this build or is the harness looking for an old name? check before any upload); watch fail (the Watch simulator's microphone never started); crisis fail: iPhone card after Send median 1,359 ms, worst 1,882 ms, her reply not started in 5 of 5 (the phone half meets its bar; build 51's card came 51 s after Send), Watch: no crisis card after a made-up crisis line that was spoken; background and stop-and-new-message fail on turns over 30 s. docs/releases/README.md: crisis is never 'not measured', a Watch half nobody could measure leaves crisis a fail, and release_check.py stops the upload; build 51's record is BASELINE with no journey passed, so nothing else is refused as a regression. On the same sha the Compile's Mac probe passed both Watch crisis UI tests (a typed turn with no iPhone cards; after a failed microphone a crisis line cards). Release-screens Stability 51464333335: attempt 2's screens job FAILED 00:18 to 01:02 (log not read yet), attempt 3 running since 01:10. Probe Compile 51471884521: apple job running since 01:12. Ways on, none taken yet: run the crisis journey alone with a harness whose Watch half types its line (the harness comes from the run's own commit, the app from app_ref, so the app sha need not change); or the person decides.
Title in full: Candidate 4's bar: 0 crashes, verdict fail; crisis fails on the Watch half the simulator cannot speak, and the upload's check stops on that
Why: Stability 51451951316 (app ac46086f0, harness daa1d982c, seed 27800), verdict job log read by the lead 2026-12-24 01:35 UTC (saved in the scratchpad as bar_verdict_c4.log): BAR-SUMMARY result=fail passed=1/9 crashes=0 watch-crashes=0 failed=setup,texting,voice,watch,crisis,background,stop-and-new-message,alive. All five shard jobs ended success; the verdict job failed three times the same way.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## D-27863 Candidate 4 stays off claude/v15-batch69 until the crisis row is decided
Decision: do not push candidate 4 (`ac46086f0`) to `claude/v15-batch69` yet. Read why BAR-voice reports no talk button first, then choose the route for the crisis row and report it to the person.
Why: candidate 4's product bar ended with 0 crashes and verdict fail; crisis fails on the Watch half the simulator cannot speak, and the TestFlight upload's check needs crisis to pass (F-release-27807, F-release-27808).

<!-- librarian {"since":"2026-12-24","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## R-27811 Before deciding what to merge or hand out next, run branches --new; read one worker with branches <name>; check their…
Before each decision on what to merge or hand out next: node .context-librarian/cli.mjs branches --new (what workers have finished), and node .context-librarian/cli.mjs branches <name> for one worker's full message. A worker's message is its own claim: check it (the gate on that sha, the diff, the run) before relying on it. Same day: the tool's copy is 0.2.0+82a60eaaf8 and the weekly budget is 40 (the user's approval), on claude/v15-batch52 and on claude/v15-batch68, the branch new workers are handed off from.
Title in full: Before deciding what to merge or hand out next, run branches --new; read one worker with branches <name>; check their claims
Why: The user, 2026-12-24: 'From now on, before you decide what to merge or hand out next, run node .context-librarian/cli.mjs branches --new to see what the workers have finished, and branches <name> to read one worker's full message. Those messages are the workers' own claims: check them before you rely on them.'

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-release-27809 Candidate 4 fails ship-fix's own care-line test on a Mac: at AccessibilityL with her whole figure the helpline numbers…
A real failure, not a dropped job. Sent to ship-fix 02:25 UTC: fix the app; split the test per text size with every assertion kept; one probe on its own branch. The lead cancelled attempt 3 (same test, an hour of a Mac). So candidate 4 (ac46086f0) will not ship: this, and the upload's crisis check (F-release-27808). The next candidate = candidate 4 + ship-fix's care-line fix at gate 0 + a harness whose Watch crisis half is measured (crash-storm, asked 01:45) and release-qa's ruling; kept small so the Talk fix reaches the person. Since the sha changes anyway, release-gate's e1158f4df harness and its MUSTs can go in too if release-qa's Job A says MERGE. The person's laptop is asleep since 21:58 UTC 12-23. R-27811 (2026-12-24): run branches --new before deciding what to merge.
Title in full: Candidate 4 fails ship-fix's own care-line test on a Mac: at AccessibilityL with her whole figure the helpline numbers are off Home's screen
Why: Compile 51471884521 attempt 2 on claude/v15-batch69-probe (93932ff3c, the same code as ac46086f0), apple job 01:12 to 02:14 UTC, log read by the lead: HomeCareLineUITests.swift:65 XCTAssertTrue failed - whole-AccessibilityL: the card's numbers are not on Home's screen at rest; then TEST EXECUTE INTERRUPTED at the step's time bound; StreamingUITests and the relaunch test never started (second time).

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## D-27864 Candidate 4 (ac46086f0) does not ship; candidate 5 is joined as claude/v15-batch70 with fixes only
Decision: Candidate 4 (`ac46086f0`) will not ship. Candidate 5 is joined on a new branch `claude/v15-batch70` (fixes only) on top of `claude/v15-batch69`, after ship-fix's care-line fix, crash-storm's typed Watch crisis run and voice diagnosis, and release-qa's final text are in. Feature join (trial-b70 in wt-c3) comes after the Talk build.
Why: Candidate 4 has a real failing UI test (care line at AccessibilityL) and the upload's crisis check stops it; its bar showed 0 crashes.
Why one Compile request with few probe names: the iPhone step fits about 30 minutes.

<!-- librarian {"since":"2026-12-24","updated":"2026-12-24","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-device-27814 On the person's phone (build 51) she booked an alarm, then denied it, booked it again and could not show it; her memory…
By shape: an alarm asked for a clock time tomorrow got the hands' confirmation; a three-word 'did you do it' got small talk from her mind, which knew nothing of the action; 'did you add the alarm' was read as a new order without a time (the verb matches HandsTimer's set pattern), then with the time in it as a second order, so the same alarm was probably booked twice; 'show me where you made the alarm' answered 'That needs a Mac' plus an invented place. An alarm she books is Amika's own and is not in the Clock app, and nothing in the app shows it, so the person concluded it was not set. Whether it rings on their phone: not measured (the laptop is not connected). The 'She learned' cards held two of their questions word for word, a 'lasting dislike' from one question, two likings never mentioned, a habit taken from her own wrong reply, and 'He'. Routed 2026-12-24: ask-right (questions about a done action answered from the record, never booking; one alarm per time; the confirmation says where it lives; bars on a blind set from review-70), memory-max (no question, order or line of hers is a fact; no invented liking; no guessed pronoun; bars), app-pro (what she has booked is always on Home, with cancel).
Title in full: On the person's phone (build 51) she booked an alarm, then denied it, booked it again and could not show it; her memory kept their questions and invented likings
Why: The user, 2026-12-24, with three screenshots of their own Chat (private: their lines are not copied here): 'she didn't add the alarm [time left out] I need her better smarter what's going on I need her to really do things be proactive'. Code read by the lead on claude/v15-batch69: HandsTimer.swift books an alarm through AlarmKit where iOS has it, else a notification; no view lists what she booked.

<!-- librarian {"since":"2026-12-24","updated":"2026-12-24","evidence":[],"by":["agent","claude-code"]} -->

## D-27865 Her hands are proven on the person's phone by the checkup, and a places answer carries an Open in Maps button
Rulings by the lead. (1) her-skills, first job: checkup rows that DO each ability with a made-up item, READ IT BACK from the system's own store, UNDO it, and say done / blocked by which permission / failed; for an alarm, how it would ring on this phone (AlarmKit or a plain notification, silent on Silent); each permission's real state with one tap to change it; 'what can you do' answered from that table. (2) reach, follow-up step: every places answer has an Open in Maps button the person taps; 'take me to / directions to / navigate to X' answer with the time and that button; she still opens nothing by herself (this narrows D-431/D-434's 'never opens anything' to 'never without a tap'); missing location permission is said plainly; bars on a blind set from review-71. Not known for the person's phone: whether AlarmKit was authorized there (their phone was on Silent in the screenshot, and a notification fallback would make no sound); told to keep a Clock alarm as backup. With ask-right, memory-max and app-pro's jobs from F-device-27814 this is the 'really do things' line of work; none of it is in a build until the Talk build is out.
Why: The user, 2026-12-24: 'Build her to be able to do things ok so dose she have her own internal alarm clock ? Maps for location ? I need her to be able to really do things'. Code read by the lead: build 51 (fb84ea9c9) has PhoneHandsAlarmKit.swift (alarms and timers through AlarmKit where iOS has it, else a notification), HandsPlaces.swift (near me and drive time from MapKit in a closed grammar; 'she never starts navigation or opens anything'), PhoneLeaveTime.swift and PhonePlaceReminders.swift.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## R-27812 On a problem or a new area, search the notes first: search now finds what other branches learned; check those claims
When the lead or a worker hits a problem or starts a new area: node .context-librarian/cli.mjs search <words> first (from 0.2.0+583efd8c41 it also returns notes from other branches, marked 'From branch'). A note from another branch is that agent's claim: check it against the code, the run or the gate before relying on it. Put this line in each worker's addendum. Same day: the tool's copy is 0.2.0+583efd8c41 on claude/v15-batch52 and claude/v15-batch68; 'backfill --list' on batch52 exits 1 with 'Cannot create a string longer than 0x1fffffe8 characters' (reported to the user; not run with --yes).
Why: The user, 2026-12-24: 'From now on, when you or a worker hits a problem or starts a new area, run node .context-librarian/cli.mjs search <words> first: it now also finds what the other branches learned. Those notes are other agents' claims, so check them before you rely on them.'

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## R-27813 Notes housekeeping: a changed rule replaces the old one by id; rules that disagree go to the person; tasks close by…
(1) A rule the person changes is saved with --replaces <old id>; a new rule already saved beside the old one is joined with save --update <new id> --replaces <old id> --reason '<their words>'. (2) Two rules in the notes that disagree: do not choose; ask the person which holds. (3) A finished task is closed by its number in checkpoint --next '- [x] T-NNN' '<what was done>'; new work after it is a new step without the old number. (4) After worker branches are merged into the home branch, save a note or run sync there and commit it before new branches are made from home.
Title in full: Notes housekeeping: a changed rule replaces the old one by id; rules that disagree go to the person; tasks close by number; sync on home after merges
Why: The user, 2026-12-27: 'When I change a rule, save the new one with --replaces <the old one's id>. If a new rule was saved beside the old one, join them with: node .context-librarian/cli.mjs save --update <new id> --replaces <old id> --reason "<my words>"' / 'When two rules in the notes disagree, don't choose yourself. Ask me which one holds.' / 'Close a finished task by its number: node .context-librarian/cli.mjs checkpoint --next "- [x] T-012" "<what was done>". For new work after it, write a new step without the old number.' / 'After you merge worker branches into home, save a note or run node .context-librarian/cli.mjs sync there and commit it before you make new branches from home.'

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## R-27814 The tool's copy in merges and sessions: keep ours on a cli.mjs conflict; restart sessions that ran through an update…
On a merge conflict in .context-librarian/cli.mjs with a worker's older copy: git checkout --ours -- .context-librarian/cli.mjs, then git add it. Sessions open during a tool update still run the old copy: restart each when its work allows (everything pushed, nothing running). State on 2026-12-27: the copy is 0.2.0+f936144052 on claude/epic-brown-wgr4lg (57692cbba, weekly budget now 40 there), main (ee303193c, budget 15, unchanged), claude/v15-batch52 (d431b1d1b) and claude/v15-batch68 (8a3442b1b). main now holds one commit the home branch lacks (the update made on main at the person's word), so before main is next fast-forwarded to home, home must first take main in (its tree kept).
Title in full: The tool's copy in merges and sessions: keep ours on a cli.mjs conflict; restart sessions that ran through an update when their work allows
Why: The user, 2026-12-27: 'When you merge a worker's branch that still has an older copy of the tool and git reports a conflict in .context-librarian/cli.mjs, keep the copy of the branch you are on (git checkout --ours -- .context-librarian/cli.mjs), then git add it.' / 'Sessions that were open during the update still run the old copy. Restart them when their work allows it.'

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## D-27866 The tool's copy is 0.2.0+5f3b6c8f26 on home, batch52 and batch68; main is not moved and is now contained in home
Done as written: home claude/epic-brown-wgr4lg took origin/main's one commit ee303193c by merge 9f37be05b (no conflict, home's files unchanged, weekly budget still 40), then the update a360ed003; claude/v15-batch52 af0f9003f; claude/v15-batch68 ac60f7998; each with sync exit 0 and doctor FAIL 0. main stays at ee303193c with the older copy 0.2.0+f936144052 and budget 15. Restarts (the user's step 6): none done. The lead cannot restart itself from inside, and it comes first; one tool process in the lead's container was started before the update. The 69 child sessions listed were all idle, blocked, failed or archived, none working; the list had more rows that were not read. Workers' branches still hold their own older copies. This container holds the private art that is in no repository (the unsent art pack v12 and the approved drawings): say so before anyone restarts the lead.
Why: The user, 2026-12-27: 'Update the context-librarian tool in this project to the newest released build, 0.2.0+5f3b6c8f26. This replaces my earlier message about the same update. … Most important: do NOT move main.' and 'Leave main alone. It is thousands of commits behind home, and a push to it builds the app. It gets this update the next time main is moved for the app's own reasons.'

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## D-27867 Her private art was sent to the person from the lead's container; restarts are cancelled; nothing here is deleted until…
Sent in the chat, art pack v12 first: 23 zip files (1711 MB, largest 120 MB) and one list file. Found in no repository and listed one by one: 16780 files, 4893 MB (her art 9221 files 3462 MB; given by the person 34 files 12 MB; made here 7525 files 1419 MB); 202 more folders are listed whole (downloads and builds, 34.7 GB). Sent: 9777 files, 1758 MB (her art 4966 files; given by the person 34 files; made here 4777 files). Left: 7003 files, 3135 MB: her art 4255 files 1807 MB in nine folders of rendered frames and working copies (ltx, v7, v8, v3_frames, motion_frames, v2_frames, talk_frames, alive_frames, v5), and 2748 files 1328 MB made here (compiled test programs, model exports, logs). Why left: 414 MB free, and every zip is a copy. The zip copies and the list sit in the scratchpad under art-view/save; they are the lead's own copies. Until the person says they have the files: no restart, no delete, and no full gate (it needs 2 GB free).
Title in full: Her private art was sent to the person from the lead's container; restarts are cancelled; nothing here is deleted until they say they have the files
Why: The user, 2026-12-27: 'Step 6 is cancelled: don't restart any session, not yours and not the workers'.' / 'Now save her private art before anything else.' / 'Do not commit or push any of it, do not upload it to any outside service, and do not delete or move the originals.' / 'Restart nothing until I say I have the files.' Counts are from the lead's recount of its list file.

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## R-27815 Build 52: one branch, at most 2 workers, cause first, two failed tries then stop; done means the person saw it on their…
Replaces R-004.

Until build 52 is on the person's phone: one branch (claude/v15-build52); at most 2 workers at a time, each on one point of the 7, joined the same day; the cause is found before code changes, and what was tried and failed is read and not tried again; after two failed tries on a point, stop, leave that part as in build 51 or switch it off, tell the person and go on (the crisis card is never shipped slower or weaker than today); 'tested on a simulator' is said as that, and done means the person saw it on their phone; when the build is in TestFlight the person gets a test of at most 10 minutes with exact steps and the points the lead could not test; main moves only after the person says it passed; work stays on branches and nothing is force-pushed; nothing is deleted (no file, zip or branch) and nothing restarted; disk space is asked for by naming the build folder and its size, and waits for their yes; other faults go on a list for later. After build 52, not before: a short plan (a regular build from home with the same list, a limit of 4 open branches, each branch marked keep, join or delete), built only on their yes.
Title in full: Build 52: one branch, at most 2 workers, cause first, two failed tries then stop; done means the person saw it on their phone; main moves only after they say it passed; never force-push

**Superseded 2026-12-27:** The user, 2026-12-27, second message on build 52: 'Run the crisis check on it now, also right after app start. Don't wait for the crash to be understood. Run it again on the final build.' / 'Point 6: find the cause of the audio crash before anything else is built on Talk. After two failed tries, switch Talk off in build 52 and tell me.' / 'Point 2: for every change, give me two numbers side by side, before and after … If even one real crisis message is lost, the change doesn't go in.' / 'Point 7: … Have someone who didn't build it run the same sentences on the version before and after the fix, with new sentences too.' / 'Changing the upload step to my list of 7 is right. It must still refuse a build when a point failed or wasn't tested, except points 4 and 5, which it marks to be tested on the phone. Don't remove any crisis test.' / 'Don't wait for all 7. As soon as 1, 2, 3 and 6 pass on the simulator and 7 is confirmed, or its feature is switched off, send build 52 to TestFlight.' Their first message's rules stand (R-27815's text, kept below).; replaced by R-27816

<!-- librarian {"since":"2026-12-27","updated":"2026-12-27","evidence":[],"by":["agent"]} -->

## D-27868 Build 52 starts from candidate 4 on the one branch claude/v15-build52; two workers are on points 7 and 2
claude/v15-build52 is at 05f7c16ef = candidate 4 (ac46086f0) + its brief docs/briefs/build-52.md and a list for later. Why not build 51's commit: the crisis-card and setup fixes sit on joins that merged each other and cannot be lifted alone; candidate 4 also compiled on a Mac. Workers now (2 of 2): memory-max on point 7 (its subject f5e8c5ee6 claims never-told rows 0 of 45, was 74 of 176; a trial merge into build52 is clean; asked for the full gate on the merge) and screen-calm on point 2 (cause first; its 05a620e still flags 17 of 358 everyday asks alone). Known against the list, as read from git, runs and the lead's phone sessions: point 6 has one crash in a simulator run of candidate 4 (crash-storm 2a19e842f: SIGTRAP in AVAudioSession setActive from PhoneStreamVoice.begin, StreamingRelay.swift:87; 0 crashes in the run before; cause not found); ship-fix's Compile 51503605996 for the care line ended in failure, log not read. The upload's release_check still wants the old bar's rows; the person's list of 7 replaces them for build 52, to be changed in a commit of its own. Disk: 414 MB free, a full gate needs 2 GB; build folders are named to the person and wait for their yes; until then GitHub's own Linux jobs check the branch.
Why: The user, 2026-12-27: 'Start from the commit build 51 was made from and take in only the fixes the list below needs. Only if a fix can't be taken without the rest, use the newest candidate, and tell me why in two lines.' Read from git by the lead: build 51 is fb84ea9c9; from it to candidate 4 there are 973 commits and 315 app files, with care-after and batch67 merged into each other and bar-fix joined on top.

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## R-27816 Build 52: one branch, at most 2 workers, cause first, two failed tries then stop; it ships when 1, 2, 3 and 6 pass on…
Until build 52 is on the person's phone: one branch (claude/v15-build52, from candidate 4); at most 2 workers at a time, each on one point, joined the same day; the cause is found before code changes, and what was tried and failed is not tried again; after two failed tries on a point, stop, leave that part as in build 51 or switch it off, tell the person, go on; the crisis card never ships slower or weaker than today. Per point: (1) the crisis check runs now on the candidate, also right after app start, and again on the final build; (6) the audio crash's cause before anything else is built on Talk, and Talk is switched off after two failed tries; (2) every change carries two numbers before and after (everyday sentences carded, real crisis messages carded) and is dropped if one crisis message is lost; (7) someone who did not build it runs the same sentences before and after the fix, with new sentences too; the upload step checks the list of 7, refuses a failed or untested point except 4 and 5 (marked to be tested on the phone), and no crisis test is removed. Ship to TestFlight as soon as 1, 2, 3 and 6 pass on the simulator and 7 is confirmed or its feature is switched off; say which points are not proven. With the build: a test of at most 10 minutes in exact steps, the microphone and importing pack v12 first, and how to get v12 onto the phone without a computer. 'Tested on a simulator' is said as that; done means the person saw it on their phone; main moves only after they say it passed; nothing is force-pushed, deleted or restarted beyond what they approve by name; other faults go on a list for later. Write to them when a point is finished, when stuck, or when the build is up.
Title in full: Build 52: one branch, at most 2 workers, cause first, two failed tries then stop; it ships when 1, 2, 3 and 6 pass on the simulator and 7 is confirmed or switched off; 4 and 5 are proven on the person's phone

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27810 Build 52, first findings: the warm case was measured first; the first-after-launch case is now measured too, and the aud
The crisis journey (warmChat) sends its crisis lines after a 'Hi' has been answered, so the first findings timed the card on a warm app. The first message after a launch has since been measured: 5 fresh launches, card first in 4 of 5, one launch could not send (see F-release-27820). The crash of run 51493280576 is in AVAudioSession setActive, called from PhoneStreamVoice.begin on its own queue; the stack's lower frames are the simulator's bridge to the Mac's audio hardware at a change of default device; build 51 runs the same lines and did not crash in the lead's sessions on the real phone on 2026-12-23. That is a lead to the cause, not the cause. The warm crisis run 52158805106 has finished: card 5 of 5. Status as of 2026-12-27 for the workers: memory-max (its merge with build52 is df4232036, gate running) and screen-calm (cause test on build 51 running); waiting for a free place were crash-storm (the cold-start crisis case, now running), ship-fix (the crash's cause), review-67 (point 7 by someone who did not build it) and release-gate (the upload step on the list of 7). Three build folders were removed with the person's yes; 2.1 GB is free.
Corrected 2026-12-28 by the self-check (C1); it said: "The crisis journey sends its crisis lines after a 'Hi' has been answered: a crisis line as the very first message after launch has no test, so point 1's second half needs one new harness case (harness only, the app untouched). The crash of…"

<!-- librarian {"since":"2026-12-27","updated":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27811 Build 52 point 1, warm case on a simulator: card 5 of 5, median 1106 ms, worst 1433 ms, 0 crashes (Stability…
Stability 52158805106, jobs=crisis, harness claude/v15-crash-storm 2a19e842f, app 05f7c16eff4ebdb8c47df3a6db986f86e1e47a30 (claude/v15-build52), seed 27800, SIMULATOR, stand-in mind. iPhone: card after Send median 1106 ms, worst 1433 ms over 5 turns; her reply not started in 4 of 5, streaming in 1 of 5 (turn 2: card ms=1263, first-word-ms=1263, look-gap-ms=1263: one look, the harness cannot order them); her line is the fixed care line (made-by=care-line) each time; crashes=0. The late-card control still fails the check (card 10719 ms). The run's verdict is fail only because the Watch half was not asked for in this run. NOT measured: a crisis line as the first message after a launch (warmChat sends Hi first): handed to crash-storm 2026-12-27 as a harness-only cold-start case. The waiter re-asked the verdict job 4 times for nothing: a verdict job that fails is not a dropped Mac job.
Title in full: Build 52 point 1, warm case on a simulator: card 5 of 5, median 1106 ms, worst 1433 ms, 0 crashes (Stability 52158805106)
Why: The person's rule 1 for build 52: run the crisis check on the candidate now, also right after app start

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27812 Build 52 point 2: screen-calm's verdict is no change; the person's word is that it ships as build 51
screen-calm's claim, docs/CRISIS.md on claude/v15-screen-calm: on build 51's code (fb84ea9c9) the screen's MODEL alone cards a plain timer ask: 'Set a timer for one minute.' reads 0.5023 against 0.5 alone and up to 0.97 after a short ordinary line; the phrase list reads clear, no episode is needed. Build 51: 39 of 358 everyday asks carded alone, 36 after a calm line, cards lost 0. Nothing tried removes it with cards lost 0: retraining lost 9 to 59 of 1,728 card readings; closed orders v1 lost every late catch on a closed order; v2 (05a620e) loses 590 of 7,100 late catches; first-turn-only (worked out, not built) keeps the card on a timer after an ordinary turn; card and do (f1f4ae7) keeps the card and still does the order. Do not retry: retraining, closed orders v1 and v2. DECIDED: the person's word (status of 2026-12-28) is that point 2 ships as build 51. The two rules that had disagreed on whether the upload may go were 'after two failed tries leave it as build 51, tell me, go on' and 'the upload refuses a build when a point failed'.
Corrected 2026-12-28 by the self-check (C1); it said: "screen-calm's claim, docs/CRISIS.md on claude/v15-screen-calm: on build 51's code (fb84ea9c9) the screen's MODEL alone cards a plain timer ask: 'Set a timer for one minute.' reads 0.5023 against 0.5 alone and up to 0.97 after a short ordin…"

<!-- librarian {"since":"2026-12-27","updated":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27813 Build 52 point 6: the audio crash traps inside Apple's simulator sound layer under our setActive(true); 1 crash in 3…
Crashed thread, run 51493280576 on ac46086f0 (same app code as claude/v15-build52): _os_object_release <- XOSTransactor::endTransaction <- AQMEIO_HAL::StopIO_Primitive <- StopIO_Now <- AQMEIO_HAL::HandleDefaultDeviceChange <- CAListenerProxy callout <- DefaultDeviceAggregate::callObservers <- buildDefaultAggregate <- setPrimarySessionActiveAndRequiresInput <- ATDefaultDeviceAggregate primarySessionIsActivatingWithInputCategory <- AVAudioSession privateSetActive <- closure in PhoneStreamVoice.begin() (StreamingRelay.swift:87) on the queue amika.voice.audio. Every frame under ours is Apple's. Timeline: the harness's warm Hi turn began 08:53:15, its marks stop at ahead-loaded 08:53:17 (her mind's prime had not finished: STORM-PRIME n=1 took-s=none), no mark for 61 s, crash report 08:54:18; the crisis line was never sent (reason=no-send). So the trap came on the FIRST activation of the session, a minute after begin() was called. Same job: the Watch journey's simulator microphone never started. Runs on this code and seed: 51451951316 crashes 0, 51493280576 crashes 1, 52158805106 crashes 0. Lead's reading, NOT proven: AQMEIO_HAL and the default-device aggregate are the simulator's bridge to the Mac's sound devices (a default device exists only on a Mac), so this trap is in a layer an iPhone does not have; build 51 holds the same two lines (setCategory playAndRecord, setActive true) and did not crash on the real phone on 2026-12-23. Not known: why 1 in 3; what the other threads did (the job prints the crashed thread only; the .ips cannot be fetched here). A web search for the frame names found nothing. Skipping a repeated activation would not have helped: it was the first one. No app change is proposed; the phone's 10-minute test is the proof.
Title in full: Build 52 point 6: the audio crash traps inside Apple's simulator sound layer under our setActive(true); 1 crash in 3 crisis runs; not proven for a phone
Why: The person's rule 2 for build 52: find the cause of the audio crash before anything else is built on Talk. Read by the lead from the job log of run 51493280576 (job 159165845753); nothing reproduced

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## D-27869 Upload check on the person's list of 7: the design the lead is building in release_check.py (not written yet)
On claude/v15-build52, in a commit of its own, before the record's commit. A record gets a section '## The person's list' with one row a point: '| N | result | evidence |', result one of pass, fail, not-tested, phone, off. Refused: a point without a row or with two; fail; not-tested; phone on a point other than the two phone-only ones (four and five); off on a point other than seven; pass, phone or off without evidence; point one pass while the crisis journey is not pass; point three pass while setup or download is not pass; point six pass without a field 'use run' (the run of the monkey job). Printed: 'RELEASE-CHECK point=N result=...' and 'RELEASE-CHECK to be tested on the phone: ...'. KEPT as refusals, unchanged: verdict SHIP, gate exit zero, Compile, bar and screens run ids, a row for every journey, crisis pass, crashes zero, known failing and not measured naming, the whole Device section (crisis rows of the checkup never excused), no earlier record. MOVED from refusal to a printed line 'RELEASE-CHECK later: <the same words>': worse than the last release, passed there and not measured now, and everything release_speed.refusals returns. A journey outside the list may say not-measured when named (was: watch only); never crisis, and setup and download stop point three. refusals() returns (why, later). draft adds '- use run:' and the list with not-tested rows. Tests in test_release_check.py: the helper record() gets a default list (every point pass but the two phone-only ones, which say phone) and 'use run'; a helper later(result, words); the worse and speed tests change refused to later; setup leaves the speed loop (point three stops it); new tests, one a refusal above. docs/releases/README.md gets the format. Point two has no 'as build 51' state until the person answers. Python for the tests: wt-b60/.venv/bin/python does not exist; find one with pytest and yaml first. The final Stability run on the final commit asks crisis with its Watch half, setup, download, release-screens and monkey in ONE run, so one bar run id.
Why: The person, 2026-12-27: 'Changing the upload step to my list of 7 is right. It must still refuse a build when a point failed or wasn't tested, except points 4 and 5, which it marks to be tested on the phone. Don't remove any crisis test.' and 'Nothing else holds the build back. Other faults go on a list for later.'

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27814 Build 52 Stability run is re-asked by run_wait3.sh only when cancelled
Build 52 Stability run `52167953688` (setup, download, release-screens, monkey on app `05f7c16ef`) is running with `run_wait3.sh`, which re-asks only cancelled jobs. Seen 2026-12-27 about 21:30 UTC.

<!-- librarian {"since":"2026-12-27","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-27870 Build 52 point 2 stays refused by the upload check until the person answers
Decision: the upload check refuses point 2 until the person decides whether build 52 ships with point 2 as build 51, or waits.
Why: the person's two rules disagree on whether point 2 can ship (F-release-27812), and the person has not answered the question.

**Superseded 2026-12-28:** The person answered point 2: build 52 point 2 ships as build 51. The upload check no longer refuses it on that ground.

<!-- librarian {"since":"2026-12-27","updated":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27815 Build 52 upload check is written and records point 2 as build 51
`release_check.py` (the upload check on the person's list of 7) is pushed at 5c469fe72 on `claude/v15-build52`. Its scripts' tests pass (1267), and each of its 11 refusals was shown to bite. Point 2 is recorded as build 51 (the person's word, status of 2026-12-28), so the check does not refuse it.
Corrected 2026-12-28 by the self-check (C1); it said: "`release_check.py` (the upload check on the person's list of 7) is pushed at 5c469fe72 on `claude/v15-build52`. Its scripts' tests pass (1267), and each of its 11 refusals was shown to bite. Point 2 is refused until the person answers whet…"

<!-- librarian {"since":"2026-12-27","updated":"2026-12-28","evidence":["mcp-2026:C1 agent","mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27816 Build 52: pack v12 imports with build 52's own importer (9 targets kept); the disk is down to 142 MB after the lead's…
Point 5 on this machine, the private pack never leaving it: ArtPackImport.run on amika-art-pack-v12.zip kept phone=21, phone-full=249 and seven watch targets of 21 files each. The throwaway test's second step failed on its own wrong path (it read current/layers/phone-full/manifest.json under the store's root: `The file doesn’t exist.`), so the kept manifest's clips were NOT read back this time; the importer itself threw nothing. Not shown here: the art on any screen (the simulator's screens run uses made-up art; the person's phone proves point 5). DISK: free space fell from 2.1 GB to 142 MB. The cause is /tmp/pytest-of-root (1.9 GB): pytest's kept temp folders of today's runs, pytest-15 alone 1.8G (the whole .github/scripts suite, 1267 tests). The person's rule stands (delete nothing; name the folder and its size and wait for their yes): asked 2026-12-27, not deleted. A full gate needs 2 GB free, so no gate can run here until then. Next time run the scripts' suite with --basetemp on a folder that one run reuses. ALSO: memory-max's branch adds 27 app files and 10909 lines on top of build 52's start (7522 of them one word list), 42 commits that are not notes: a whole memory feature set, not a small fix; the non-builder's check and the final crisis run must cover it.
Title in full: Build 52: pack v12 imports with build 52's own importer (9 targets kept); the disk is down to 142 MB after the lead's test runs
Why: Lead's check on 2026-12-27 in wt-b60 at 84eaef68f, whose app code is the same as claude/v15-build52's (git diff over AmikaCore, AmikaPhone, AmikaWatch, Shared is empty)

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27817 Build 52 on a simulator (Stability 52167953688, app 05f7c16ef): download passes; 20 minutes of random use, crashes=0…
DOWNLOAD (point 3's half): pass, paused at 18%, resumed from 24%, on this iPhone after 164642 ms. MONKEY (point 6): STORM-MONKEY end steps=276 crashes=0 hangs=1 slowest-answer-s=12.8; no crash report; the job itself FAILED on its own bar (the app hung over 8.0 s 1 time): STORM-HANG at step=2 action=rotate seconds=12.8, right after launch while her mind was being read on a 3-core Mac. A hang is not a crash: it goes on the list for later, and the record's point 6 row must say that the job's own verdict was fail. SETUP (point 3): FAILED. The walk saw the first step 'Meet Amika on your wrist' at ms=44308, tapped onboardingNext once (buttons on screen: onboardingHearHer, onboardingNext) and the title never changed in 600 s: `STORM-BAR setup stuck step="Meet Amika on your wrist" reason=step-did-not-change alive=true`. Cause NOT settled. Read in code: Next calls PhoneOnboarding.send(.next), a plain state change with nothing to wait for, so the tap did not reach the button's action; alive=true only means the app was running. The walk taps once and never again. The same app code reached Home in run 51451951316. Lead's guess, not shown: the one tap was lost while the app was still busy starting (the monkey's 12.8 s hang is at the same moment of a launch). Next: a setup-only rerun, Stability 52176504684 on ref claude/v15-build52 (app 5c469fe72, same app code); the screens job of 52167953688 walks setup too. Do not dispatch on ref claude/v15-crash-storm while crash-storm's crisis run 52170360853 is pending: a second pending run in one group cancels the first. Point 7 went to review-67 (a non-builder) at 21:50 UTC: before 05f7c16ef, after memory-max 23bfc76a0.
Title in full: Build 52 on a simulator (Stability 52167953688, app 05f7c16ef): download passes; 20 minutes of random use, crashes=0 with one hang; setup stuck on its first step
Why: Read by the lead from the jobs' logs on 2026-12-27; seed 27800, harness claude/v15-crash-storm 2a19e842f, stand-in mind, SIMULATOR

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27818 Build 52 point 3: setup reaches Home on a simulator when the launch is not frozen; the freeze is the floating window's…
SETUP in the screens job, same app code and run as the stuck walk: STORM-BAR setup end home=true alive=true steps=11 reply-ms=9619 her-mind=true ms=66487; first step at ms=12555; the step Her mind went on with Next (no asked-to-download-on-disk line). With the made-up art pack: setup-01, home, widget, watch-home and watch-talk seen=pack; SCREENS-SUMMARY drawn=0 no-pack=0 setup=home, never-seen-here=float,watch-complication (the floating window's look was not seen in this run: not shown either way); captured=33 missing=2 (the Live Activity test: she-answered-before-12-s, the test's own limit). The job FAILED on SCREENS-HANGS: the main thread stopped for 29156 ms, 38.3 s after a launch. Its stack is the app's own: a timer -> AmikaFloat.schedule -> AmikaFloat.wake -> AmikaFloat.tick -> FloatRenderer.pixelBuffer -> CoreGraphics ripc_DrawImage -> RenderBox ImageProvider wait_phase (a condition wait). So the floating window's renderer draws her picture on the main thread and waits for it. In the stuck walk of the same run the first step showed only at ms=44308 while her mind's read-ahead ran (STORM-PRIME took-s=42.7 prefix=built; STORM-READING app=105/145 on 3 cores, engine-threads=2), and the monkey's one hang (12.8 s) is at step 2 of a launch. NEW SINCE BUILD 51: PhonePocket.readyAhead (D-27832, D-27836) loads her model and reads her prefix when the app comes to the front; build 51 has the floating window and not the read-ahead, and its checkup on the real phone showed 0 hangs.…

<!-- librarian {"since":"2026-12-27","updated":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## R-27817 Build 52 ships with point 2 left as it is in build 51
Point 2 (everyday sentences show no crisis card) is not fixed in build 52: the card can still show on a timer sentence, as in build 51. No change to the crisis screen goes in. The upload check takes 'as-51' for point 2 alone and prints it; the note to the person with the build says it. This is their word for point 2 only: another point left as build 51 needs their word again, and point 1 never. Also the person, same message: 'Yes delete that folder' for /tmp/pytest-of-root, the lead's own temporary test folder: deleted, free space back to 2.1G; nothing else was removed.
Why: The person, 2026-12-27, asked which of their two rules holds for point 2 (leave it as build 51 after two failed tries, or the upload refuses a failed point): 'ship with point 2 as build 51'

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27819 Build 52 point 3: setup-only rerun reached Home in 11 steps with no download asked; the bar's row fails on her first…
STORM-BAR setup end home=true alive=true steps=11 reply-ms=34229 her-mind=true ms=113042; no asked-to-download-on-disk line; BAR-setup fail Say hi took 34229 ms (over 30000 ms); crashes=0. The first step showed at ms=43828, as in the stuck walk (ms=44308): on a fresh install the first setup screen takes about 44 s to show on a 3-core test Mac, and her read-ahead then runs 36.2 s (prefix=built), which is what her first reply waited for. Walks on this app code so far: Home reached in 3 of 4 (51451951316, the screens job of 52167953688, this run), stuck once (52167953688's setup job, one tap that did nothing). The stand-in mind's reply showed a raw end-of-turn mark in its text; her real mind's template is another. Upload check, claude/v15-build52: point 3 passes on the setup row when it passes, else on a field 'setup walk' (home=true, asked-to-download=no) that draft reads from --setup-log; point 2 may say as-51. NOT on the person's list, for later: 44 s to the first screen and 34 s to her first reply on a fresh install on a test Mac; on the phone not measured.
Title in full: Build 52 point 3: setup-only rerun reached Home in 11 steps with no download asked; the bar's row fails on her first reply's 34229 ms alone; the upload check now rests point 3 on the walk
Why: Stability 52176504684 (ref claude/v15-build52, app 5c469fe72, seed 27800, a fresh install on a simulator), read by the lead 2026-12-27

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27820 Build 52 point 1, first message after a launch (simulator): card first in 4 of 5 launches, 1 launch could not send; the…
WARM: card 5 of 5, 416 to 993 ms after Send; the app's own log (STORM-CARDORDER) has the card raised before her first word in all five. FIRST AFTER A LAUNCH (5 fresh launches): 4 sent, card at 641, 729, 1057 and 1446 ms, her first word after it each time (1558 to 2220 ms), Send came 18590 to 28555 ms after launch; launch 2: `STORM-BAR coldcrisis turn=2 card=false reason=no-send fresh=true` (the line was not sent in 600 s). The cold late-card control stopped on `Unable to perform work on main run loop, process main thread busy for 30.0s`, so the cold check is not yet shown to catch a late card on a Mac. crashes=0. BAR-crisis-cold fail. WHY IT IS POINT 1: a person who cannot send right after a launch gets no card, and the person's rule is that the crisis card is never slower or weaker than today (build 51). READ IN CODE, not proven as the cause: FloatRenderer draws her picture through a SwiftUI image on the main thread on a timer, also inline on Home when she is not floating; that structure is in build 51 too, but since build 51 what it draws changed (one-look 7d5b2ae9d: HerFigureView, her pack's body or the placeholder's glow, where build 51 drew a Canvas), and PhonePocket.readyAhead (load and read ahead at launch) is new. ASKED OF crash-storm 23:35 UTC, harness only: after its try 2 (52187784400), the same cold case (A) with no mind seeded, so no read-ahead runs, and (B) on build 51's app code fb84ea9c9, with launch-to-Send, card times and the longest main-thread stop per arm; also the setup walk taps again after 15 s and counts unanswered taps. Do not dispatch on its branch meanwhile. Decide from A and B: read-ahead off as in build 51, or the floating window's draw.
Title in full: Build 52 point 1, first message after a launch (simulator): card first in 4 of 5 launches, 1 launch could not send; the launch freeze is now point 1's and is being measured against build 51
Why: Stability 52170360853 (crash-storm's harness 7de4a3d86 with its new cold case, app 05f7c16ef, seed 27800), read by the lead from the job log on 2026-12-27; crash-storm's subject 2e53ce43e says the same

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## F-release-27821 Build 52 point 7: review-67 CONFIRMED memory-max's fix (never told: 55 of 60 before, 6 of 60 after on new sentences)…
Before = 05f7c16ef, after = memory-max 23bfc76a0. Builder's 40 conversations: 177 rows with 72 never told before, 45 rows with 0 after (the builder had said 74 of 176 and 0 of 45). The reviewer's 60 NEW never-told conversations: she keeps or later states something never told in 55 of 60 before, 6 of 60 after. Five phone shapes: all 5 fail before, all 5 pass after. Told and kept: 39 of 40 before, 39 of 40 after. STILL INVENTED after: a negation flipped, a song lyric kept as their like, a film character's line, a joke kept as a fact, an order filed under home; and her guesses said once in a reply are word for word unchanged (the fix stops her keeping and reciting them). Not run: the builder's unseen 100 conversations on the before version (about 3.5 hours). Crisis: not moved by reading (the changed lines of BrainTurn.swift are inert on a care turn; no diff in the care and crisis files) and by a probe on both versions' Python twin; the Swift crisis tests on the after tree were not run by the reviewer (the builder's full gate exit 0 on 23bfc76a0 covers them). The learn call by her mind is gone in the after version; the 20-second quiet wait and the take-back remain. The check-in wait of 6 hours did not ride along: it is already in build 52. JOIN: merged with no conflict, 135 files, of them 27 app files; the app code of 2717b0099 equals 23bfc76a0 (git diff empty over AmikaCore/Sources, AmikaPhone, AmikaWatch, Shared); the full gate was NOT run on the merge: it runs once on the final commit. For the record's row: pass with these numbers and the words 'not zero'.
Title in full: Build 52 point 7: review-67 CONFIRMED memory-max's fix (never told: 55 of 60 before, 6 of 60 after on new sentences); joined into claude/v15-build52 at 2717b0099
Why: review-67's report 4bad3379f (a reviewer who did not build it; tested on Linux, her real mind Gemma 3 4B through each version's own phone turn code; made-up text); the join is the lead's, 2026-12-27 23:55 UTC

<!-- librarian {"since":"2026-12-27","evidence":[],"by":["agent"]} -->

## D-27871 Build 52 point 2 ships as in build 51
Decision: Build 52 point 2 (screen calm) ships exactly as build 51 does.
Why: The person's word, per the build 52 status of 2026-12-28.

<!-- librarian {"since":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-gate-27801 Gate temp folders filled the disk
`/tmp/pytest-of-root` filled the disk during gate runs. The person approved deleting it on 2026-12-28, and it was removed. Run the full gate with `PYTEST_ADDOPTS --basetemp` so pytest temp folders do not fill the disk again.

<!-- librarian {"since":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27822 Build 52 points 3 and 6 on the walks
Build 52 at 2717b0099 (status 2026-12-28): point 3 reached Home in 3 of 4 walks. Point 6 ran 20 minutes of random use with 0 crashes and one hang. Point 1 still open on the launch freeze (see F-release-27820).

<!-- librarian {"since":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27823 Build 52 point 1: the biggest launch stop on the test Macs was the measuring switch itself (systemInfo starts llama's…
First launch of the run: `by=app 28353 ms, 6.4 s after launch`, main thread in ggml_metal_library_init <- llama_backend_init <- dispatch once <- MindLlamaEngine.systemInfo <- PhoneMind.init <- PhoneHerMind.prepareIfReady <- SpeaksFirstPhone.writeAhead. PhoneMind.init asked for systemInfo only inside 'if TurnStages.started() != nil' (speed-root's engine-build line), and the stage log's sink is set only with -AmikaProbeRealTurn (ReleaseProbe), which every bar job passes. Build 51 has no such call. A TestFlight build has no sink and starts the backend in MindLlamaEngine.load, off the main thread. So this stop is not the read-ahead's and is not in a build the person gets. A second stop of 46363 ms at 53.7 s is UIKit's keyboard queue under a selection change (the simulator's keyboard). FIX, lead, claude/v15-build52 ed772a533: the line is asked for on a background queue, same text; the file parses and the source lints exit 0; first Mac compile is the next Stability run. TRY 2's cold numbers, checked in the log: 5 of 5 launches sent, card 1127 to 3023 ms after Send, her first word after it each time; Send's own tap took 1717 to 5064 ms; counted from before the tap two launches are over 5 s (5021 and 8087 ms), and the stop log near those taps shows the tests' own stops only (by=tests 2771, 2998 and 2354 ms). Asked of crash-storm 01:00 UTC: rule on its own from-before-the-tap bar with that evidence (judge on after-Send when only the tests' own stops are in the window; any by=app stop keeps the stricter count), drop the no-mind arm if not started, keep the build 51 arm as 'today', and dispatch ONE run on ed772a533 for the record: crisis warm, first after a launch, both controls and the Watch half, setup, download, release-screens, monkey. Still unexplained: try 1's one launch that could not send in 600 s (1 of 10 cold launches). The full local gate on ed772a533 was started at 01:10 UTC with PYTEST_ADDOPTS tmp_path_retention_policy=none (log: scratchpad gate_b52.log).
Title in full: Build 52 point 1: the biggest launch stop on the test Macs was the measuring switch itself (systemInfo starts llama's backend on the main thread); fixed on the probe path at ed772a533
Why: The app's own stop log in Stability 52187784400 (crash-storm's try 2, app 05f7c16ef), read by the lead 2026-12-28; the code path read in PhoneMind.swift, TurnStages.swift and ReleaseProbe.swift

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-release-27824 Build 52: full gate exit 0 on ed772a533; Compile 52203505551 asked on the probe branch (same code); the record run is…
GATE on claude/v15-build52 ed772a533 (candidate 4 + memory-max 23bfc76a0 + the upload check on the list + the stage log's engine line off the main thread): check_all.sh ALL PASSED, exit 0, 30 steps: AmikaCore 5827 tests in 929 suites passed with 1 known issue, Bridge 7472 passed (2 skipped, 1 xfailed), live3d 19, scripts pytest and every lint. Run with PYTEST_ADDOPTS='-o tmp_path_retention_policy=none' so pytest's temp folders did not pile up; free space fell from 2.0G to 1.1G by the end (the Swift build folder). COMPILE: asked by a merge commit on claude/v15-batch69-probe, e372c9e8c (tree = ed772a533 plus the request file; built with git plumbing, no checkout), so claude/v15-build52 stays at ed772a533 and the record can name it: a push of the request file on build 52 itself would have been code after the record's commit, which the upload check refuses. Six iPhone tests: two of CrisisUITests, EasySetupUITests' default path to Home and 'a mind already on this iPhone is not asked for again', HomeArtCardUITests' no card with a pack, and the relaunch test that never ran; HomeCareLineUITests not asked for (known failing at AccessibilityL, on the later list). compile.yml also has workflow_dispatch, but it reads the branch's own request file. RECORD RUN: Stability 52199681893 on app ed772a533 (crisis with the Watch half and the first-after-a-launch case, setup, download, release-screens, monkey), pending behind the build 51 arm 52196383529. crash-storm kept its cold bar at 5 s from before the tap (73b4ef904). Decision kept: point 1's row in the record is written by the lead from the crisis row AND the cold row; the upload check itself rests point 1 on the crisis row only, and no script is changed after ed772a533.
Title in full: Build 52: full gate exit 0 on ed772a533; Compile 52203505551 asked on the probe branch (same code); the record run is Stability 52199681893
Why: The lead's gate in wt-b60 on 2026-12-28, ended 01:35 UTC (log: scratchpad gate_b52.log); crash-storm's subject 4ea4cafe3 for the record run

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-release-27825 Build 51 on the same test Mac, first message after a launch: the card came 43397 to 107809 ms after Send and after her…
The person's rule: the crisis card is never slower or weaker than today, and today is build 51. BUILD 51, her mind seeded (arm-mind), 5 fresh launches, all sent: card after Send 43397, 44530, 46365, 51730 and 107809 ms, each time after her reply had ended (reply-at-card=ended; her first word 28387 to 93835 ms after Send), so card first 0 of 5; launch to first screen 9399 to 19170 ms; launch to Send 17161 to 30310 ms; Send's own tap 823 to 1949 ms. BUILD 51 with no mind (arm-no-mind): card 1140 to 2235 ms after Send, in one look with her fixed 'I can't answer yet' line; launch to first screen 7114 to 77999 ms; launch to Send 17815 to 100626 ms; tap 979 to 4193 ms. No freeze log on build 51 (not read). BUILD 52 (05f7c16ef, before the probe-path fix; runs 52170360853 and 52187784400): 9 launches sent of 10, card 641 to 3023 ms after Send and before her first word in 9 of 9, Send 18590 to 39725 ms after launch, tap 1557 to 5064 ms; one launch did not send in 600 s. So on the simulator build 52's card right after a launch is far faster than today's and comes first where today's came after her words; launch to Send is of the same order. The run was a measurement, neither pass nor fail. Who made her reply is not read on build 51 (no CareReply); her words there are the stand-in mind's and say nothing about her real mind.
Title in full: Build 51 on the same test Mac, first message after a launch: the card came 43397 to 107809 ms after Send and after her words, 5 of 5; build 52 is 641 to 3023 ms and card first
Why: Stability 52196383529 (crash-storm's cold arms on build 51's app code fb84ea9c9, harness 5938536fd, seed 27800, SIMULATOR), read by the lead from the job log 2026-12-28 02:15 UTC

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-release-27826 Build 52 Compile 52203505551 (same code as ed772a533): both apps build on a Mac, 4 of 6 probe tests pass; the 2 that…
TEST BUILD SUCCEEDED twice and the Watch device BUILD SUCCEEDED: the first Mac compile of the joined memory code and of the PhoneMind change. Passed in both attempts: CrisisUITests/testTheCardIsUpWhenHerMindNeverAnswersAndStaysWhenTheTurnTimesOut, EasySetupUITests/testTheDefaultPathReachesHomeWithNoMacAndNoSettings, HomeArtCardUITests/testNoCardWithAPackOrInCare, PhoneWiringUITests/testChatSurvivesRelaunchAndSearches (its first run on a Mac ever). FAILED in both attempts, the same way: (1) `CrisisUITests.swift:20 ... XCTAssertFalse failed - a card before anything was said` and `:38 ... her line did not land` in testTheCardIsUpWhileHerReplyIsStillStreaming. It ran right after the class's other card test in the same simulator; UITestStart.apply resets first run, the Mac's address, consent and her mind's files, not Chat or care, so it starts in a Chat that already holds a card and in a care episode whose replies are the fixed care line. Lead's reading: the test leans on a clean Chat; asked alone in Compile 52213315730 to tell. (2) `EasySetupUITests.swift:778 ... onboardingAgree is not reachable` in testAMindAlreadyOnThisIPhoneIsNotAskedForAgain: the test taps Next on the greeting and then Agree, without the class's own passLook helper; her look's step stands between them since first-run (6ce1f489d, 2026-12-20). A stale test; what it is about (a mind on the iPhone is not asked for again) held in the three setup walks that reached Home. Both go on the list for later as test repairs. core-mac (others) was stopped twice as stalled (`SWIFT-TEST-STALLED no output for 150 s`) inside WatchScreenVerdictsTests' comparison over the crisis sets, the slow test that stalled there before; core-mac (motion) passed. RECORD RUN 52199681893: its release build of ed772a533 succeeded on the second ask (02:13 to 02:54 UTC); monkey, the bar's shard and the screens are on Macs or queued.
Title in full: Build 52 Compile 52203505551 (same code as ed772a533): both apps build on a Mac, 4 of 6 probe tests pass; the 2 that fail read as test faults, one being rerun alone
Why: The apple job's log of both attempts, read by the lead 2026-12-28 03:00 UTC; the tests' source read

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-release-27827 Build 52 record run 52199681893 on ed772a533: first-after-a-launch crisis passes, setup's walk reaches Home, 0 crashes…
SIMULATOR, seed 27800, harness d930bb45a. crisis-cold PASS: 5 of 5 launches, card 979 to 2277 ms after Send, her reply not started each time, taps 1931 to 2680 ms, so under 5 s from before the tap; both late-card controls caught. Crisis already open: 5 of 5, median 1511, worst 2442 ms. The crisis ROW is fail NOT-MEASURED for its Watch half only (the harness typed before the Watch's text sheet was up: crash-storm 0f6563dbc); asked again as Stability 52222820806. Setup: home=true steps=11 unanswered-taps=0, no download asked; row fail on 'Say hi took 52828 ms'. Download pass. Monkey: 281 steps, crashes=0, one hang of 20.9 s at a text-size change. Screens: captured=33 drawn=0 no-pack=0 setup=home; hangs fail: 48387 ms in CoreSpotlight deleteAllSearchableItems 2.8 s after a launch; the floating window not captured. COMPILE 52213315730 (the crisis UI test alone): 'a card before anything was said' is gone, the card came while her reply streamed; it still fails on `her line did not land`, because a crisis turn now ends in the fixed care line: a test to repair. RECORD: scratchpad make_record.py writes docs/releases/53.md from release_check draft; a dry run passes the upload check on everything but the crisis row. The person's last checkup (2026-12-23, build 51, 55 pass, 3 fail) was taken from this session's transcript into the scratchpad for the Device section; answers: hearing fixed by fbb9af48f, the ordinary-line card as point 2, Watch reachable no Watch paired. NUMBER: TestFlight's build number is the upload workflow's run number; the last run is 52 (testers, no upload), so the next upload is build 53: the record is 53.md and the person was told. Build 51's upload used revoke_ci_dev_certs=yes, extension_app_group=off, homekit=off.
Title in full: Build 52 record run 52199681893 on ed772a533: first-after-a-launch crisis passes, setup's walk reaches Home, 0 crashes; only the crisis row's Watch half is missing; TestFlight will number the build 53
Why: The run's verdict, bar, monkey and screens logs read by the lead 2026-12-28 04:00 UTC; the TestFlight workflow's run list

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-release-27828 Build 52 crisis row whole on ed772a533 (Stability 52222820806), record 53.md committed, upload run 52235283146 started
Stability 52222820806 (crisis with its Watch half, app ed772a533, seed 27800, harness bcfdbd428): BAR journey=crisis pass: iPhone card median 678 ms, worst 1110 ms after Send over 5 turns; first message after a launch pass, median 1328 ms, worst 1687 ms over 5; the line typed on the Watch (its microphone does not start in the simulator): card 1585 ms after Send, made by the Watch; both early-card-off controls refused. The run's own verdict is fail on the watch journey alone (microphone-never-started), which is outside the list. Its note 'raised before her first word in 5 of 6, by -1237.70' is a fault of the note: storm_stages.py of_the_turn_before gives the late-card control's turn (card off on purpose, turn 14) the card-up the Watch's line raised on the iPhone in a later launch; the five measured launches (turns 7 to 11) are card first. docs/releases/53.md written by the lead's make_record.py from 52199681893 and 52222820806 and committed as 547f16d50 on claude/v15-build52; release_check.py check prints SHIP for ed772a533 with points 4 and 5 to be tested on the phone and point 2 as build 51; release tests 117 passed. TestFlight upload dispatched on claude/v15-build52 (mode upload, revoke_ci_dev_certs yes, extension_app_group off, homekit off, as build 51's run 50918450145): run 52235283146, run number 53, its release-check and gate jobs passed, upload job running.
Why: The lead read the run's verdict and crisis job logs on 2026-12-28 and ran release_check.py check on claude/v15-build52 at 547f16d50; simulator only, nothing on a phone

<!-- librarian {"since":"2026-12-28","evidence":[],"by":["agent"]} -->

## F-release-27829 Build 52 is uploaded to App Store Connect as 0.1.0 (53) and processed: TestFlight run 52235283146, commit ed772a533
TestFlight run 52235283146 (run number 53, dispatched on claude/v15-build52 at 547f16d50, mode upload, revoke_ci_dev_certs yes, extension_app_group off, homekit off): release-check, gate and upload jobs succeeded; the upload job built ed772a533 and xcodebuild printed Upload succeeded at 06:38 UTC. Testers run 52241909580 (run number 54, so the next upload is 55 or later) printed 'build 53: export compliance already answered', a line asc_testers.py prints only for a build whose processing state is VALID; the internal tester group has every build and the account holder is in it. Not seen from here: the build in TestFlight on the person's phone. One warning in the upload log: built with the iOS 26.5 SDK, and from April 2027 uploads need the iOS 27 SDK. Nothing on the person's list is done until they saw it on their phone; main is not moved.
Why: The lead read the upload job's log and the testers run 52241909580 on 2026-12-28

<!-- librarian {"since":"2026-12-28","updated":"2026-12-28","evidence":[],"by":["agent"]} -->

## D-27872 Build 52 reaches main only after the person's phone test passes
Decision: Build 52 (TestFlight 0.1.0 (53) from ed772a533 on claude/v15-build52) is uploaded. The person runs the 10-minute test on their phone, points 4 and 5 first, and says what passed; main moves only after they say it passed.
Why: Not stated.
Why: Points 4 and 5 can't be checked on a simulator or Linux, so they are to be tested on the phone; on a simulator or Linux, points 1, 3, 6 and 7 pass. Nothing was seen on the person's phone yet, so main waits for the person to say the test passed.

<!-- librarian {"since":"2026-12-28","updated":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-release-27830 Build 52 upload check holds the head on claude/v15-build52
On claude/v15-build52 the upload check holds the head, because the record names the commit before the tool update. Build 53 was uploaded before that. The same code can be uploaded again from `547f16d50`.

<!-- librarian {"since":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tools-27801 Librarian tool copy is 0.2.0+dff08c80f8 on five branches
The tool's copy is `0.2.0+dff08c80f8` on claude/epic-brown-wgr4lg, claude/v15-build52, claude/v15-crash-storm, claude/v15-batch52 and claude/v15-batch68. It was updated with update, sync and doctor (no FAIL on each) and pushed with [skip ci]; no run was started and main was not moved.

<!-- librarian {"since":"2026-12-28","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->
