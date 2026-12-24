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

## D-14803 app-pro steps 2 and 3 built in a separate worktree so the step-1 gate judges step 1's tree alone
Decision: step 2 was built in a git worktree at scratchpad step2 (branch app-pro-step2), with its edits stashed out of the main tree while the step-1 gate ran; step 3 followed in the same worktree. Why: the agent moved the step-2 edits out so the gate judged step 1's tree alone. Rejected: none stated.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L647 agent","996d217a:L649 tool","996d217a:L654 agent"],"by":["claude-code"]} -->

## F-ci-14800 Same-branch Compile runs cancel each other; a Mac job queued about 15 minutes can be dropped unstarted
compile.yml's concurrency group is per ref (compile-${{ github.ref }}) with cancel-in-progress: true. On claude/v15-app-pro, Compile 51431071862 (c266e9a) had its jobs cancelled after Compile 51439425749 (ba0c0d7) was requested. Its Mac jobs were also dropped unstarted after about 15 minutes in the queue, twice. Re-asking once with rerun-failed-jobs got the apple job of 51439425749 to start; that job was then cancelled four minutes in, while fetching a dependency and before any build, so the cause is not confirmed. The lead's batch69 Compile 51440908558 also had its apple job cancelled at the same time, so the shared Mac runners were under pressure.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1178 tool","996d217a:L1222 tool","996d217a:L1231 tool","996d217a:L1264 agent","996d217a:L1265 tool","996d217a:L1288 agent","996d217a:L1289 agent","996d217a:L1290 tool","996d217a:L1296 agent","996d217a:L1297 tool"],"by":["claude-code"]} -->

## F-design-14800 Design audit files are on origin claude/v15-design-audit at 61fb46e, under docs/design
AUDIT, REFERENCES, RUBRIC and SPEC are in docs/design on origin claude/v15-design-audit (61fb46e). Read them with git fetch origin claude/v15-design-audit, then git show FETCH_HEAD:docs/design/<file>.md. AUDIT's MUST 2 reads: In the worst moment the reply and the field are both off screen. Its SHOULD 9 names the Amika 551 ms timing pill; the app's code does not draw that pill (see F-app-pro-14800). The other readout the audit saw (idle 0.00 / none 0) is HomeWanderProbe, which only DEBUG builds with the -AmikaWander launch argument draw.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L770 agent","996d217a:L774 tool","996d217a:L779 agent","996d217a:L780 tool","996d217a:L995 agent","996d217a:L996 tool","996d217a:L998 agent","996d217a:L999 tool","996d217a:L1062 agent","996d217a:L1137 tool"],"by":["claude-code"]} -->

## F-tests-14800 ChatFollowsWiringTests counts proxy.scrollTo( in Chat's file, so Home's page scroll must live elsewhere
The test oneScrollerAndAWayBack in ChatFollowsWiringTests.swift:33:9 expects one proxy.scrollTo( call in AmikaPhone/Views/PhoneViews.swift. Home's page scroll (pageTop) sat in that file, and the step-1 gate failed on it with Expectation failed on the count. Fix: Home's page scroll moved to HomeCare's file and the ShipFixHomeCareTests pin was updated; the full gate then ended ALL PASSED with GATE-EXIT 0, and the squashed commit went up as c0ea35c.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L883 tool","996d217a:L885 agent","996d217a:L903 agent","996d217a:L914 tool","996d217a:L919 agent","996d217a:L1095 tool","996d217a:L1101 agent"],"by":["claude-code"]} -->

## D-14804 app-pro review fixes: Setup sheets hosted by HomeStage, Home's clock as a view task, Chat marks keep the first duplicate
Decision: SetupSheets is attached at HomeStage (with an on flag) rather than inside SetupHomeRow; Home's half-minute clock is a view task rather than a Timer.publish; Chat's marks use uniquingKeysWith keeping the first entry. Why: the compile-error review (L1535) reported a likely regression: a Setup sheet opened from Home, such as the KeepMemory passphrase, closes when the keyboard comes up, because SetupHomeRow sits in the header that 'if !compact { header }' removes; the timer's 30 s count restarts whenever PhoneRootView.body runs; Dictionary(uniqueKeysWithValues:) traps if two ChatLines share an id, and no path gives that today but it would still trap if one appears. Pinned by PhoneHomeWiringPinTests in AmikaCore/Tests/AmikaCoreTests/PhoneHomeTests.swift. Not measured: no Xcode build, no UI test run.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1535 subagent","996d217a:L1569 agent","996d217a:L1591 agent","996d217a:L1597 agent","996d217a:L1610 agent"],"by":["claude-code"]} -->

## F-build-14802 HomeHerFaceUITests poll helper takes its limit first; a closure in parentheses does not compile
In AmikaPhoneUITests/HomeHerFaceUITests.swift the helper is `private func poll(_ limit: TimeInterval = 600, _ what: () -> Bool)`. Calling it as poll({ ... }) fails to compile; the lead reported three such errors. Fixed by passing the limit first (poll(600, ...)) at lines 56, 61 and 76. HomeCareLineUITests.swift has its own poll(_ what:) and was not affected.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1478 tool","996d217a:L1483 tool","996d217a:L1490 agent","996d217a:L1503 agent","996d217a:L1470 tool"],"by":["claude-code"]} -->

## F-build-14803 A gate run in a side worktree stops at GATE-EXIT 2 when the Bridge venv is missing
The check_all.sh run in the scratchpad side worktree step2 (trial merge 52e12f4) stopped with GATE-EXIT 2 and printed 'The Bridge venv lacks packages. Run: cd amika-watch-bridge && .venv/bin/pip install -q -r requirements.txt -r requirements-dev.txt'. ls showed amika-watch-bridge/.venv does not exist in that worktree; the main checkout /home/user/Amika-Watch has one. The gate was rerun in the main checkout (L1452); its result is not read in this transcript.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1431 tool","996d217a:L1434 agent","996d217a:L1436 tool","996d217a:L1452 agent"],"by":["claude-code"]} -->

## F-build-14804 Linux swiftc typechecks plain Swift only; SwiftUI and XCTest are read by hand
On this Linux box /opt/swift/usr/bin/swiftc -typecheck -swift-version 6 (Swift 6.2.4) accepted plain-Swift questions: an unlabelled-tuple closure into a labelled array type, a switch expression into a labelled tuple, and memberwise inits that skip a private wrapped var from another file. It cannot check SwiftUI or XCTest. Xcode is not available here, so those files were reviewed by hand and no Xcode build, simulator run or UI test run was done.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1535 subagent"],"by":["claude-code"]} -->

## F-tools-14800 git merge --ff-only is refused while notes files are modified
Tried: git merge --ff-only 52e12f4 with memory/.records.jsonl and memory/branches/claude-v15-app-pro.md modified. Error: 'Please commit your changes or stash them before you merge.' Worked: git stash -q, then git merge --ff-only 52e12f4, then git stash pop, which kept the notes edits.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1444 tool","996d217a:L1448 agent"],"by":["claude-code"]} -->

## R-14800 Parse-check every Swift file touched before a push
Lead's instruction, relayed in the cross-session message: "parse-check every Swift file you touch (`swiftc -frontend -parse`), and merge origin/claude/v15-batch69". Run the parse check on each Swift file changed before committing.

<!-- librarian {"since":"2026-12-23","evidence":["996d217a:L1470 tool"],"by":["claude-code"]} -->

## F-app-pro-14801 app-pro a60d4cd: gate green, nothing run on a Mac yet
app-pro a60d4cd is a merge of batch69 b3dcd6c, with HomeHerFaceUITests' three compile errors fixed and three read-through faults fixed (Setup's sheets held by HomeStage, Chat's marks cannot trap, Home's clock is one task), pinned in PhoneHomeWiringPinTests. Full gate exit 0 (core 5807 tests, 1 known issue). Step 1 alone is c0ea35c and steps 2-3 are 354dd34, both gate 0. Not measured: nothing compiled or run on a Mac. The lead asked for no Compile request until the release's Compile and Stability bar are done.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-build-14805 Running a focused swift test in AmikaCore beside check_all.sh breaks its `swift build folder` step
Tried: a focused swift test --filter ... (unverified) in AmikaCore/ run while `bash .github/scripts/check_all.sh` was running on the same tree. Error: `swift build folder` failed with a traceback at `shutil.rmtree(build)` in `.github/scripts/swift_build_fresh.py` (line 71) and check_all exited 1. Worked instead: run check_all.sh alone and do not touch the tree until it ends; the undisturbed rerun on a60d4cd exited 0 (GATE-EXIT 0).

<!-- librarian {"since":"2026-12-24","evidence":["996d217a:L1665 tool","996d217a:L1670 tool","996d217a:L1701 tool"],"by":["claude-code"]} -->

## F-app-pro-14802 app-pro f54b134: gate exit 0 on candidate 4; nothing run on a Mac yet
app-pro f54b134 is a merge of batch69 ac46086 (candidate 4 with the Talk fix). Full gate exit 0: core 5814 tests, 1 known issue. Tip c279426 adds notes only. Not measured: nothing compiled or run on a Mac. The one Compile request waits until no release Compile or Stability run is open.

<!-- librarian {"since":"2026-12-24","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-14805 Set for you: what she has set is on Home, always
Decision: Home shows one row (the next thing to ring, or 'Nothing is set'); tapping it opens a sheet listing each alarm, timer and reminder that has not rung, with its time and a Cancel button. The list reads her hands' ledger (HandsLedger). Cancel runs PhoneHands' own cancel through a new `cancelListed`. Chat's booking or cancel confirmation has a 'See what's set' button that opens the list. Soonest first.
Why: the lead's order of 2026-12-24, from the person's phone: they asked her for an alarm, she confirmed it, and no screen listed it; an alarm she books lives in Amika, not the Clock app.
Rejected: newest first, because the ledger keeps no time of booking.

<!-- librarian {"since":"2026-12-24","evidence":["996d217a:L1857 agent","996d217a:L1890 agent","996d217a:L1901 agent","996d217a:L1948 agent","996d217a:L1952 agent"],"by":["claude-code"]} -->

## F-app-pro-14803 app-pro full gate exit 0 on f54b134
Full gate exit 0 on f54b134, the merge of batch69 ac46086 with the lead's candidate 4 (Talk fix): core `Test run with 5814 tests in 925 suites passed after 542.206 seconds with 1 known issue`; second suite `19 tests in 6 suites passed`. Notes pushed as c279426. Nothing compiled or run on a Mac yet.

<!-- librarian {"since":"2026-12-24","evidence":["996d217a:L1788 tool","996d217a:L1793 agent"],"by":["claude-code"]} -->

## F-build-14806 lint_shared_names.py reads only git-tracked files
`.github/scripts/lint_shared_names.py` reads only git-tracked files. A new Swift file gave `AmikaPhone/Views/PhoneViews.swift:154: PhoneBooked.shared: no Swift file here declares PhoneBooked` until the file was `git add`ed; after `git add -A` the lints passed (LINTS-DONE, no FAIL). Run `git add` before the lints.

<!-- librarian {"since":"2026-12-24","evidence":["996d217a:L1925 tool","996d217a:L1933 tool","996d217a:L1937 agent","996d217a:L1942 tool"],"by":["claude-code"]} -->
