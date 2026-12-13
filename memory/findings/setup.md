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

## F-setup-06 Round 41 (easy-setup 248ac6e7): D-441 holds by reading, but first run's Continue saves the region as a chosen country
Chosen wins, else the region when the table has it, else the international list; no path gives the US by default. 41-1 ruled MUST: the first-run row opens pre-filled from the region and Continue saves it as chosen, so a later region change is not followed, an unlisted region becomes a chosen INTL, and the region-derived code is saved and synced to the Watch although docs/CRISIS.md says the region is never saved; Continue untouched must leave it unset. 41-2: a phone-only person can still be told to ask again when the Mac is awake (LiteText.refused). 41-3: 'Numbers for any country' over a card with no numbers; Siri's '…with the numbers' on the international card (ways-in).
Why: Reviewer fable-review-app, read only; lead ruling

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-setup-07 Round 45: easy-setup 3a20670c clear (41-1, 41-2, 41-3 fixed by reading)
First run's helpline row opens on the unset value and Continue untouched leaves the country unset (D-441); the Lite refusal names the Mac only with one paired; the international notes no longer say 'Numbers for'. Merges on Compile 47744152816. Not measured: the screen on a device.
Why: Reviewer fable-review-app round 45

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-setup-1500 A container accessibilityIdentifier hides its rows' identifiers
Setting .accessibilityIdentifier("setupCard") on the Setup card's container overrode the ids of its rows, so setupLine-* and setupAction-* were never found by UI tests (5 tests failed on d281946, run 47592064825). Fix: the identifier was removed from SetupViews.swift.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1550 agent","f1ed87bd:L1558 agent","f1ed87bd:L1613 agent"],"by":["claude-code"]} -->

## F-setup-1501 Chat keeps turns across launches; a demo test needs a clean Chat
OnboardingUITests' Say hi in another test's onboarding is now a real turn, and Chat keeps turns across launches. The demo test resets the Chat with the UI-test cache arguments so its Say hi reply is the one it checks.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2200 agent","f1ed87bd:L2208 agent"],"by":["claude-code"]} -->

## F-setup-1502 Home's Setup card and Settings > Setup share one setup sheet
Both cards bound the same setup.sheet, so the card in the hidden tab presented the sheet too and Settings' Add my Mac opened nothing (probe 47610355484 on 9a41a0d: testNewScreensPassTheAudit Light, Dark, LargestLight and LargestDark failed at the setupSheetDone wait). Fix: the sheet is presented only from the selected tab's card (shownSheet in AmikaPhone/Views/SetupViews.swift), with a source check in EasySetupTests.swift.
Unsure (self-check): The claim says all four audit tests failed at the setupSheetDone wait, but the transcript's own account of probe 47610355484 says Dark failed its contrast audit on the 'Her mind is ready' notice; only Light, LargestLight and LargestDark were the sheet-never-opened failures. The transcript: "**Dark:** the contrast audit failed on the "Her mind is ready" notice, which measured 17.62:1 and 7.97:1." (L3079).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2921 tool","f1ed87bd:L2991 agent","f1ed87bd:L3024 agent","f1ed87bd:L3070 agent","f1ed87bd:L3079 agent"],"by":["claude-code"]} -->

## F-setup-1503 Easy setup taps: 8 to a first reply, 10 to Home (the D-1500 note says 10 and 12)
AmikaCore EasySetupTests has tapsToFirstReply 8 and tapsToHome 10. They were changed in 23ee236 (Health and Camera moved out of first run, saving two taps). The D-1500 note still says 10 and 12, so it is stale; the lead should correct it.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L3463 tool","f1ed87bd:L3465 agent","f1ed87bd:L3466 tool","f1ed87bd:L3493 agent"],"by":["claude-code"]} -->
