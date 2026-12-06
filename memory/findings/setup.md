---
title: Setup
type: findings
---
# Setup

## F-setup-04 App review round 13: the Watch side of Delete All holds; easy setup after Delete All has two bugs (S1, S2)
fable-review-app, round 13 (its branch f264e0b, docs/reviews/fable-app.md). The Watch side of the Delete All fix (1f5294e4) holds: no chunk, final text or spoken sentence from before the wipe is shown, spoken or saved on the Watch after it. S1, bug (D-290): Delete All during her mind's download with the files kept forgets the consent and returns before pause(), so the download goes on with no consent on record (ModelDownloads.swift:404-413). S2, bug: dismissedFromHome is read once at launch, so after Hide then Delete All the Setup card stays hidden until relaunch (PhoneSetup.swift:32). S3, S4 nits (a failure from before the wipe still shows; the Watch says Ready between Delete All and the first run's return). 13-a, low: a Talk or Text request from the Watch is not held to the wipe's time as Quick Ideas are (PhoneModel.swift:353, :375 against :450). 13-b: the Watch's wipe keeps the last care card. 13-c: talkInterrupted with the old id after the wipe. Owners: easy-setup (S1 to S4), phone-turn (13-a to 13-c).
Why: Nobody had read easy setup and Delete All together

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
