---
title: Notes from branch claude/v15-app-pro
type: branch-notes
branch: claude/v15-app-pro
---
# Notes from branch `claude/v15-app-pro`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-14800 app-pro step 1: Home is her, one page above a pinned message bar
Decision: Home's first screen is her page. Her face fills the space above the message bar (HomeBar, pinned above the keyboard), and his and her newest lines sit in a band under her. The crisis card and the Setup card stay under the greeting. At accessibility sizes the Setup card is one row (SetupHomeRow). The phone-amika rule 'at least 0.6 of the window, the rest one scroll' is replaced by a floor on the page (PhoneHomeLayout.page), tested in AmikaCore PhoneHomeTests.swift; the UI test is renamed testHerFaceKeepsHerPageAndHerWordsStayBelowHerFace.
Why: the brief's step 1 ('Home is her': her face, newest line and the field on screen after a send, bar 1).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L221 agent","996d217a:L294 agent","996d217a:L323 agent","996d217a:L334 agent","996d217a:L343 agent","996d217a:L358 agent","996d217a:L396 agent","996d217a:L407 agent","996d217a:L439 agent","996d217a:L448 agent"],"by":["claude-code"]} -->

## D-14801 app-pro: the before pictures come from today's Home before the layout changes
Decision: the frame test HomeHerFaceUITests was added and pushed with a Compile request on today's Home (b10c7d0, batch68's app code unchanged) before the layout was changed, so before and after pictures and numbers exist.
Why: the brief asks for the screens before and after by picture name, and for the bars in a table.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L221 agent","996d217a:L231 agent","996d217a:L246 agent","996d217a:L269 agent","996d217a:L273 tool"],"by":["claude-code"]} -->

## F-build-14800 Lints and scripts pytest run in about 390 s in the quick gate on the Linux PC
`.github/scripts/check_all.sh quick` ran every lint (all ok, check_guards: 20 guards, no problems) and the scripts pytest on this Linux PC: 1163 passed, 1 skipped in 390.27 s (0:06:30). The quick run started with a 600000 ms timeout was moved to the background at 600 s and was read from its output file; no second copy was started.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L251 tool","996d217a:L259 tool","996d217a:L264 tool","996d217a:L268 agent"],"by":["claude-code"]} -->

## F-build-14801 Core Swift tests for the Home step: filtered run passes on the Linux PC
From AmikaCore/, `/opt/swift/usr/bin/swift test --filter "PhoneHomePageTests|ShipFixHomeCareTests|PhoneHomeLayoutTests|TurnCardsTests|EasySetup"` ran 104 tests in 14 suites, all passed (about 3 s of test time after the build). This filter covers the Home rule tests and the source pins on the Home views.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L457 agent","996d217a:L458 tool"],"by":["claude-code"]} -->

## D-14802 app-pro: tab bar is Amika, Chat, Settings; Digest only with mail or Demo Mode; Camera is Settings > Camera & Eyes
AmikaCore PhoneTabs decides the bar (tested on Linux). Digest shows when a Mac is set up, a real digest exists, or in Demo Mode; UI tests of the Digest's own screens pass -AmikaUITestDigestTab. A link's tab that is not on the bar lands via PhoneTabs.landing (Camera -> Settings with EyesScreen pushed, hidden Digest -> Amika). The Desk Mode 'Coming in v2' line and DeskMode enum were removed. UI tests reach the old Camera screen with Tabs.openEyes. Rejected: keeping Digest with made-up people outside Demo Mode; Settings root regroup (many largest-size tests pin its row order; left for a second pass).
Why: docs/briefs/app-pro.md step 2: two of five tabs were dead on a phone with no Mac

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-app-pro-14800 app-pro: the 'Amika 551 ms' pill is not drawn by the app's code
No Swift string in AmikaPhone, Shared, AmikaCore or the widgets produces 'Amika <n> ms'. It matches iOS's own Developer > Hang Detection readout (a main-thread hang of about half a second after a send). Not confirmed on a device; the hang's cause was not found. The other readout the design audit saw ('idle 0.00 / none 0') is HomeWanderProbe: DEBUG builds with the -AmikaWander launch argument only.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->
