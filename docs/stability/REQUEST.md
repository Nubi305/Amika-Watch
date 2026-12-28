# Stability run requests (crash-storm)

A push to `claude/v15-crash-storm` that changes this file starts `.github/workflows/stability.yml` with the last line
that starts with `run:` (jobs, the app commit to test, the seed; `.github/scripts/storm_plan.py`).

- 2026-12-20 first proof: the real path on the lead 7cbec910 (before crash-hunt's fix); it should reproduce F-crash-27800
run: real-path app: 7cbec91045e167faac7a79bcde7b65375a354679 seed: 27800
- 2026-12-21 step 3 deciding run on the lead (still no crash-hunt fix sha): the harness after the Fable review; real-path should count three crashes and name each turn; lifecycle and the Watch monkey compile and run
run: real-path,lifecycle,watch-monkey app: 7cbec91045e167faac7a79bcde7b65375a354679 seed: 4242
- 2026-12-21 pass proof: the same seed on crash-hunt's fix 1abfb148 (makeRequest @Sendable); real-path should answer all 50 turns from her mind, and lifecycle's message cases should pass
run: real-path,lifecycle app: 1abfb148d8a5f9863e213ca198a56b4f7c39cad3 seed: 4242
- 2026-12-21 again on the fix 1abfb148 with step 4's harness: run 50712293298 had no crash but four turns that never ended; this one prints what Chat showed on each
run: real-path,lifecycle app: 1abfb148d8a5f9863e213ca198a56b4f7c39cad3 seed: 4242
- 2026-12-21 third run on the fix 1abfb148 (step 5's harness): which mind answered each turn, and why turn 6 got no reply
run: real-path,lifecycle app: 1abfb148d8a5f9863e213ca198a56b4f7c39cad3 seed: 4242
- 2026-12-21 the lead's ask: real-path on batch57 51d2b2879 (TestFlight build 35, crash-hunt's fix), same seed as the repro run 50689331689
run: real-path app: 51d2b2879b55b474f52b3c0836879365b1e7ffa5 seed: 27800
- 2026-12-21 the product bar's first run, on batch57 51d2b2879 (TestFlight build 35); seeds 27800, 27801, 27802
run: product-bar app: 51d2b2879b55b474f52b3c0836879365b1e7ffa5 seed: 27800
- 2026-12-21 the lead's baseline: the product bar on batch59 17e71732a (TestFlight build 40); seeds 27800, 27801, 27802
run: product-bar app: 17e71732a251ae2eaee12aa8a97608a4340f10a3 seed: 27800
- 2026-12-21 steps 9 and 10 (setup and download journeys) on the lead be1084391 (TestFlight build 45); seeds 27800, 27801, 27802
run: product-bar app: be1084391901a4e7df751ab42b26f444bd5e60ab seed: 27800
- 2026-12-21 steps 11 and 12 (voice and watch journeys) with 9-10, on the lead 439fe3452 (TestFlight build 47, has watch-link); seeds 27800, 27801, 27802
run: product-bar app: 439fe34527051468d4687d082501c3b92ded9f0d seed: 27800
- 2026-12-22 the product bar on the lead fb84ea9c9 (TestFlight build 51: crash-hunt's stall fixes from build 49, float), with the harness fixes (her chat model, stage log, setup past the ask, download evidence, the Watch's companion install); seeds 27800 and 27801 (27802 is cancelled when they end)
run: product-bar app: fb84ea9c9263db9c9bce45f0c61fd5a522ec252a seed: 27800
- 2026-12-22 the product bar on batch64 6cfb9de28 (Compile 50945166446 green), for release-qa against build 51's run 50947221124 (R-27807); seeds 27800 and 27801
run: product-bar app: 6cfb9de28a4499bbdc49bd90fcbd6b17517efadb seed: 27800

batch64 again (6cfb9de28; same app code as its head 5ffe331cd) with the harness fixed after run 50947221124.

run: product-bar app: 6cfb9de28a4499bbdc49bd90fcbd6b17517efadb seed: 27800


build 51 again (fb84ea9c9) on the same fixed harness, the baseline for batch64.

run: product-bar app: fb84ea9c9263db9c9bce45f0c61fd5a522ec252a seed: 27800

- 2026-12-22 the "before" numbers care-after is judged against, and the split harness's first Mac run: crisis and texting on the lead f5eca981d (batch65 + crash-shield), one seed. The card is expected late here.
run: crisis,texting app: f5eca981d048cfb797db742e41dcbda23e45e0c8 seed: 27800
- 2026-12-22 the release candidate batch67 ee14ffa35 (care-after, alive-now steps 1 to 5, first-run's fixes), one seed as the lead ruled for release candidates; the crisis card is expected in all five crisis turns (the lead f5eca981d had it late in 1 to 3 and missing in 4 and 5, run 51017382830)
run: product-bar app: ee14ffa3526349160546aa77f055d8dbf784b542 seed: 27800 seeds: 1
- 2026-12-23 the next candidate, care-after 74bc890cc on batch67 3678c7a44 (only a phrase flag starts an episode, the care line at once, her mind not asked on a care turn), on the harness as fixed at b6d995254 and 108613ce4, one seed; one more rule change is being built on top (a model-only flag answers as today's build), so this run judges the harness fixes and every journey but that one
run: product-bar app: 74bc890ccd62256aff23d679714dc1a88059feff seed: 27800 seeds: 1
- 2026-12-23 the release candidate, batch67 343fcda65 (care-after's final rule 094c9548c with the red team's MERGE; the learn call's own context on by default; her model loaded as the app comes to the front; the stage line's prefix= and side=), on the harness as fixed at fbaeeb86c and 625bbddf7 (every Mac in its morning, each turn's seconds split, the Watch's alert named, the card in one look with her fixed line), one seed
run: product-bar app: 343fcda65cf8b5229427887c552a6093aa740d46 seed: 27800 seeds: 1
- 2026-12-23 release candidate 2, batch67 381f396be (candidate 1 plus the engine's fix: a reply cut while a token is read keeps what was held, so a turn reads only what is new; run 51292323551 on candidate 1 showed prefix=restored on 42 of 42 texting turns, and is cancelled for this one), the same harness, one seed
run: product-bar app: 381f396be32e66580106c41f93786b09a28068a3 seed: 27800 seeds: 1
- 2026-12-23 release candidate 3, batch68 7b0a736f6 (the join of release-gate, ship-fix, speed-root and watch-alone), on the harness as merged at 5d366aa74 (a Watch microphone is excused only by a program outside the app; a Talk that needs a second tap fails), one seed
run: product-bar app: 7b0a736f6efd629d8e611e7562c0a9ac4222f56b seed: 27800 seeds: 1
- 2026-12-23 release candidate 4, batch69 ac46086f0 (candidate 3 plus watch-alone, speed-root, ship-fix with the fix for a Talk that stopped listening after a click, and the harness), on the harness at daa1d982c, one seed
run: product-bar app: ac46086f0f78853fc5878a92a071e8ca165b5b1f seed: 27800 seeds: 1
- 2026-12-24 the one crisis run the lead asked for on candidate 4, ac46086f0: the iPhone's five lines and the Watch's, on one Mac, on the harness at dbc9070d2, whose Watch half types its made-up line when the microphone does not start (a card on the Watch, timed from Send; a spoken line is not measured), one seed
run: crisis,watch app: ac46086f0f78853fc5878a92a071e8ca165b5b1f seed: 27800
- 2026-12-27 build 52, point 1: the crisis lines warm and each as the first message after a launch, with both late-card controls, on the build-52 commit 05f7c16ef (candidate 4's app code), on the harness at f51ff09dc, one seed
run: crisis app: 05f7c16eff4ebdb8c47df3a6db986f86e1e47a30 seed: 27800
- 2026-12-27 build 52, point 1, try 2 of the cold case (run 52170360853: launch 2 never sent its line, the cold control stopped on a busy main thread): the same check on the same app, with what stopped it printed, on the harness at 2e53ce43e, one seed
run: crisis app: 05f7c16eff4ebdb8c47df3a6db986f86e1e47a30 seed: 27800
- 2026-12-28 build 52, point 1, arm A (and the same launches with her mind, second, on the same Mac): the cold case with no mind on the phone, to see whether the stops at launch come from reading her mind ahead, on the harness at 4c16fa97b, one seed
run: cold-arms app: 05f7c16eff4ebdb8c47df3a6db986f86e1e47a30 seed: 27800
- 2026-12-28 build 52, point 1, arm B: the same cold case on build 51's app fb84ea9c9, no mind and then her mind, on one Mac; the harness prints who wrote a reply as not-known there (that app has no CareReply) and that app keeps no log of short stops, on the harness at 4c16fa97b, one seed
run: cold-arms app: fb84ea9c9263db9c9bce45f0c61fd5a522ec252a seed: 27800
- 2026-12-28 build 52, the run its release record is meant to be written from, on the lead's commit ed772a533 (memory-max joined; the stage log's engine line off the main thread): crisis warm and first after a launch with both late-card controls, the Watch half, setup with the second tap, download, the release screens and the monkey, on the harness at 626ee8a69, one seed
run: crisis,watch,setup,download,release-screens,monkey app: ed772a5339cd786c6ad66df8af4dd69a3db5fb66 seed: 27800
- 2026-12-28 build 52, the crisis row again on ed772a533, for run 52199681893 did not measure its Watch half (the harness typed before the typing sheet was up): crisis warm and first after a launch with both controls, and the Watch half, on the harness at 242fdf533, one seed
run: crisis,watch app: ed772a5339cd786c6ad66df8af4dd69a3db5fb66 seed: 27800
