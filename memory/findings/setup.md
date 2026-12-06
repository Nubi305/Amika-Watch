---
title: Setup
type: findings
---
# Setup

## F-setup-04 App review round 13: the Watch side of Delete All holds; easy setup after Delete All has two bugs (S1, S2)
fable-review-app, round 13 (its branch f264e0b, docs/reviews/fable-app.md). The Watch side of the Delete All fix (1f5294e4) holds: no chunk, final text or spoken sentence from before the wipe is shown, spoken or saved on the Watch after it. S1, bug (D-290): Delete All during her mind's download with the files kept forgets the consent and returns before pause(), so the download goes on with no consent on record (ModelDownloads.swift:404-413). S2, bug: dismissedFromHome is read once at launch, so after Hide then Delete All the Setup card stays hidden until relaunch (PhoneSetup.swift:32). S3, S4 nits (a failure from before the wipe still shows; the Watch says Ready between Delete All and the first run's return). 13-a, low: a Talk or Text request from the Watch is not held to the wipe's time as Quick Ideas are (PhoneModel.swift:353, :375 against :450). 13-b: the Watch's wipe keeps the last care card. 13-c: talkInterrupted with the old id after the wipe. Owners: easy-setup (S1 to S4), phone-turn (13-a to 13-c).
Why: Nobody had read easy setup and Delete All together

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-setup-05 App review re-check at easy-setup 453d68d: S1 to S4 hold; one nit (F1) and the largest-size audit still fails on moving
fable-review-app read easy-setup 453d68d twice (its branch de1f01d, a17ae33; 47 EasySetup tests pass with its four): S1 (Delete All stops her mind's download before the consent is forgotten; a run begun before the wipe drops its outcome), S2 and S3 (the Setup card is back on Home at once, the failure cleared), S4 (the Watch is told 'finish on your iPhone' from the wipe's start until first run ends) all hold, and so does its break list (a download finishing in the gap, Delete All twice, the sheet open, firstUnfinished). Left: F1 SetupStatus.swift:324, her mind downloading plus an install near expiry makes the expiry action primary, so the short Home card shows 'This install' instead of her mind's progress; not checked: a row's action inside the 'Show all' sheet swapping sheets; a download completing in the instant of the wipe leaves a whole file with ready false until the next launch or Download tap. Probe 47629769364 on 453d68d: testHomesSetupCardIsShortAtTheLargestSize passed; the largest dark audit failed on 'Say Hi to Amika to start' measured 21.00:1 and 'Look with me' 17.62:1 while all content moved 419 pt between evidence and audit (the D-416 class plus movement). phone-amika's table from probe 47627209142: every new setup screen passes in light and dark; at the largest size the onboarding steps and Home pass, and Home's Setup card, Settings > Setup and Add my Mac were not reached.
Why: The reviewer's two reads before the merge at a2b3035b, and probe 47629769364.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
