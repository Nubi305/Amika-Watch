---
title: Notes from branch claude/v15-desk-life
type: branch-notes
branch: claude/v15-desk-life
---
# Notes from branch `claude/v15-desk-life`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-98200 Mac desk: she lives on the screen (desk life)
Decision: On the Mac, the desk window is a transparent borderless window holding her whole figure. DeskLife (AmikaCore) picks where she stands, which clip plays and where she looks; AmikaMac/MacDeskLife.swift reads the screen, cursor, key idle time and full-screen state each frame and moves the window. She breathes, wanders along the bottom edge only after 10 s with no key (DeskLife.wanderAfterKeys), perches at an edge, looks at the cursor, steps aside when a window is dragged over her, bubbles new things, and sleeps when nobody is there. A click talks; a double-click opens the full window.
Why: the user's words, as quoted in docs/briefs/desk-life.md: "she's not just an application but she's actually on the screen, moving around maybe checking updates or messages or whatever, like a real companion or real assistant."
Rejected: the fixed-corner window with her face, last line and Talk button, which the brief calls "an app, not a presence".

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L42 tool","93c80850:L109 agent","93c80850:L122 agent","93c80850:L463 agent"],"by":["claude-code"]} -->

## D-98201 Desk care hold: a flagged turn starts it; a medical note alone does not
Decision: a turn's care notice starts or renews the Mac desk's care hold only when it has a crisis category (self_harm, distress, harm_to_others). A care notice with only the medical note, or none, is a clear turn (DeskCareHold.turn). A failed turn with no verdict was never screened, so it does not end the hold.
Why: the screen flags on its categories (Crisis.swift, CrisisCategory); the medical note has none. The no-verdict rule is the agent's own reason in its code comment (L443). Why for the medical-note rule beyond that: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L375 tool","93c80850:L382 agent","93c80850:L387 agent","93c80850:L443 agent"],"by":["claude-code"]} -->

## D-98202 Desk checks: which switches decide what she looks at
Decision: for the desk's updates check (DeskChecks in AmikaCore), Mail, Messages and Updates have desk life's own switches, off until the person turns them on. Calendar and Reminders follow the switches that already exist: the iPhone's Calendar context and the `reminders` line of AGENT.md (the Bridge holds the check to it).
Why: the agent's stated reason is that Calendar and Reminders follow switches that already exist. Why Mail, Messages and Updates are off by default: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L499 agent","93c80850:L500 agent"],"by":["claude-code"]} -->

## F-build-98200 A 2^53 Int shift fails the Watch lint (check_guards)
Tried: `1 << 53` in AmikaCore/Sources/AmikaCore/DeskLife.swift. check_guards failed with `[no_int_that_overflows_on_the_watch] AmikaCore/Sources/AmikaCore/DeskLife.swift:570: 1 << 53 (an Int shifted past 32 bits on the Watch: name a 64-bit type)`. Worked: the Double literal `0x1p53`, as AliveRandom.unit does (its comment: `1 << 53` is an Int, and the Watch's Int is 32 bits, where it is 0). The fix was to reuse AliveRandom instead of a new RNG.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L213 tool","93c80850:L219 agent","93c80850:L234 tool","93c80850:L241 tool"],"by":["claude-code"]} -->

## F-process-98200 Ids cited by the desk-life brief are not in the notes
`node .context-librarian/cli.mjs show D-27801 D-27803 R-27800` printed `no entry D-27801`, `no entry D-27803` and `no entry R-27800`. docs/briefs/desk-life.md cites them ("saved as D-27803"), and grep found the wording only in the brief. Use the brief's text, not those ids, until they are in the notes.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L57 tool","93c80850:L63 tool"],"by":["claude-code"]} -->

## D-98203 Desk bubbles wait while the person is typing
Decision: a bubble is shown only when they are not typing (the tick checks !busy along with quiet and the hour's budget).
Why: the desk brief says bubbles wait while they type, but the engine let a bubble appear mid-typing; the test aBubbleWaitsWhileTheyType covers it.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1204 agent","93c80850:L1210 agent","93c80850:L1219 agent"],"by":["claude-code"]} -->

## D-98204 DeskLife wanderGapOverride, used only by the Mac CPU measurement
Decision: DeskLife has an optional wanderGapOverride (seconds between wanders) that replaces the pace's wander gap only when set; the Mac UI test sets it so a minute of wandering happens inside the test.
Why: the CPU measurement needs a minute of wandering, and the pace's gap is longer than that.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1472 agent","93c80850:L1484 agent","93c80850:L1493 agent"],"by":["claude-code"]} -->

## F-mac-ui-98200 Desk right-click and menu tests fail when her window overlaps the full window
On GitHub's Mac (mac-app.yml), the UI tests testRightClickingHerOpensHerMenu and the double-click/menu test failed in Mac run 50603124624 (da35da2) and again in run 50606139730 (f963d04): her menu never showed while the full Amika window overlapped her window. Tried first: the context menu opened from an NSMenu popup in the drag view; that did not show. Fix in progress (not yet verified by a run): her window goes behind the full window while in use (setAboveOtherWindows), and both menus open as context menus from the click.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1271 agent","93c80850:L1308 agent","93c80850:L1315 agent","93c80850:L1584 agent","93c80850:L1629 agent"],"by":["claude-code"]} -->

## F-tools-98200 Gate parse step checks nothing when the lead branch is not fetched
The gate's changed-app-file parse loop runs `git diff --name-only origin/claude/epic-brown-wgr4lg`. On a worker clone that has not fetched the lead branch it printed `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'` and then `parsed`, so nothing was checked. Fix: fetch the lead branch first with git fetch origin claude/epic-brown-wgr4lg:refs/remotes/origin/claude/epic-brown-wgr4lg (unverified), then parse each changed app file with /opt/swift/usr/bin/swiftc -parse.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1335 agent","93c80850:L1336 tool","93c80850:L1342 agent","93c80850:L1343 tool"],"by":["claude-code"]} -->

## F-ui-audit-98200 Crisis card caption on desk fails the Mac contrast audit
Mac run 50606139730 on f963d04: the contrast audit failed for the desk's crisis caption "I'm here with you." (deskCaption, frame 829.0, 385.0, 102.0, 21.0). The same test (testAFlaggedReplyShowsTheCrisisCardAndTheMedicalNote) passed on the last green Mac run 49885159953, so the new bubble over her window causes it. Not fixed yet.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1596 tool","93c80850:L1617 agent","93c80850:L1618 tool"],"by":["claude-code"]} -->

## F-mac-ui-tests-98200 Mac UI test runner is sandboxed: it cannot read another process's CPU; the app reports its own
On the hosted macos-15 runner the XCUITest runner gets 'Operation not permitted' for both Process(/bin/ps) and proc_pid_rusage on the app's pid. testDeskLifeCPUOverAMinuteStillAndAMinuteWandering reads the app's own getrusage through an accessibility value (MacCPUProbe, identifier deskCPU, only with -AmikaUITest -AmikaDeskCPUProbe), computed when read. Run 50618699392 measured 17.1 % of one core still and 16.7 % wandering over 60 s each.
Why: Mac UI runs 50610894495 and 50615791338 (claude/v15-desk-life)

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-crisis-98200 Mac Home: a new crisis card is scrolled to its top; it is taller than the conversation
On the hosted Mac the crisis card is about 401 pt tall, taller than Home's conversation. scrollTo(last line, .bottom) ran before the card laid out and left its lines under the soft edge (audit 1.82:1); anchoring the bottom hid its title. MacMainView now scrolls a new card to its top from the card's onAppear, and testAFlaggedReplyShowsTheCrisisCardAndTheMedicalNote requires its top and 120 pt in view, then audits only what is shown. Green in run 50618699392.
Why: Mac UI runs 50606139730, 50610894495, 50615791338

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-98205 Mac Home: a new crisis card scrolls to its top instead of anchoring the chat to the bottom
Decision: On Mac Home the conversation no longer anchors to the bottom when a crisis card appears. A new card scrolls to its top (title, then the talk-to-someone line, then the numbers). The UI test requires the card's top in view before it audits what is shown.
Why: The card is about 401 pt tall, taller than the conversation, so the bottom anchor left its title out of view. Mac UI run 50615791338 failed with "the crisis card is not wholly in view: (207.0, 190.0, 682.0, 401.0) outside"; runs 50606139730 and 50610894495 had found its last line at 1.82:1 under the soft edge. Run 50618699392 passed 23 of 23.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1845 tool","93c80850:L1859 agent","93c80850:L1869 tool","93c80850:L1993 tool","93c80850:L2021 agent","93c80850:L2031 agent","93c80850:L2088 agent"],"by":["claude-code"]} -->

## D-98206 Desk menus open from the click itself, not a SwiftUI Menu
Decision: Her desk menu and the glance bubble's menu open as context menus from the click itself (menu(for:) and NSMenu.popUpContextMenu in MacMenuArea), so a UI test and VoiceOver both see them.
Why: Stated in commit f191ad3's message: the menus must be seen by a UI test and VoiceOver. The earlier plain-button route is kept because an audit found a SwiftUI Menu with no description (run 47044805705).

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1708 agent","93c80850:L1714 agent","93c80850:L2006 tool"],"by":["claude-code"]} -->

## D-98207 Desk CPU is read through an in-app probe, not from outside the process
Decision: The desk-life CPU test reads the app's own CPU time, answered under the launch argument `-AmikaDeskCPUProbe` (UI tests only), instead of reading the process from the test runner.
Rejected: `ps -o time=` and `proc_pid_rusage` on the app's pid: the hosted Mac UI runner refuses both (finding F-mac-ui-tests-98200).
Why: The UI test runner could not read the app's CPU time on the hosted Mac (run 50610894495), so the app reports it. Result on run 50618699392: standing still 17.1 % of one core (10.25 s); wandering 16.7 % (10.02 s); the fail bar is 25 %. Not measured on an Intel Mac or on a phone.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L1873 agent","93c80850:L1884 agent","93c80850:L2046 agent","93c80850:L2088 agent","93c80850:L2130 agent"],"by":["claude-code"]} -->

## D-98208 Desk life: a flag takes a showing bubble at once (DeskLife.careBegan)
Decision: a flag that lands takes the showing desk bubble and anything waiting for it at once, not at the next frame. It runs for a flagged turn on the Mac, and when the Bridge's desk check answers `care` (a flagged Watch or iPhone turn, or a late flag). Implemented as DeskLife.careBegan() and MacDeskLife.careBegan(). Why: the lead's crisis-late ruling (D-67001, saved as D-27801): a late crisis flag undoes what its turn did, and the audit's hole 1 showed a stale alarm surviving it (docs/research/CRISIS_AUDIT_2026-12-20.md). Rejected: having the Bridge's `care` answer set the Mac's own care hold, because that hold would last until the next clear turn on the Mac.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L2192 tool","93c80850:L2237 agent","93c80850:L2254 agent","93c80850:L2267 agent","93c80850:L2277 agent","93c80850:L2413 agent"],"by":["claude-code"]} -->

## D-98209 Desk life: Hear it is silent during a care hold
Decision: the desk bubble's Hear it line says nothing while the care hold is on. Why: a menu opened before a flag can be chosen after the flag, so the line must not be spoken in a care episode (the agent's reason at L2413).

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L2413 agent","93c80850:L2267 agent"],"by":["claude-code"]} -->

## D-98210 Desk Reply only types a prefix; what is sent goes through /talk
Decision: on the Mac desk, Reply only types 'Reply to <name>: ' into the full window. What the person sends is a typed turn through /talk, with the same crisis screen and wait as any other turn. A message she sends still waits for their yes. Why: the lead asked that desk bubbles and Reply go through the crisis screen and a late flag (lead message at L2173).

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L2173 agent","93c80850:L2413 agent"],"by":["claude-code"]} -->

## D-98211 Lead merge: keep the lead's side of librarian note files
Decision: when a lead merge conflicts only on librarian note files (memory/REPORT.md and memory/branches/claude-v15-batch52.md), keep the lead's side with git checkout --theirs and let the librarian regenerate its report. Why: the agent's reason at L2180: the lead owns both files and the librarian regenerates the report.

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L2180 agent","93c80850:L2181 agent","93c80850:L2182 tool"],"by":["claude-code"]} -->

## F-ci-98200 AmikaMac builds and UI tests run in mac-app.yml, not Compile
Finding: the Mac app (AmikaMac) and its UI tests are built and run by `.github/workflows/mac-app.yml`. The Compile workflow (id 441901642) does not build AmikaMac. Dispatch with gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/mac-app.yml/dispatches -f ref=<branch> (unverified). Run 50679457519 on 3108158 succeeded with 23 of 23 UI tests (`** TEST BUILD SUCCEEDED **`).

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L2345 agent","93c80850:L2388 agent","93c80850:L2406 tool","93c80850:L2413 agent"],"by":["claude-code"]} -->

## F-mac-ui-tests-98201 Desk CPU UI test threshold and reading
Finding: the Mac desk CPU UI test fails above 25 % of one core over 60 s. On the hosted Mac (sandboxed) the app reports its own CPU through getrusage in UI-test mode, because another process's CPU cannot be read. Measured on 3108158: 15.6 % still (9.39 s of CPU) and 15.6 % wandering (9.38 s).

<!-- librarian {"since":"2026-12-20","evidence":["93c80850:L2406 tool","93c80850:L2413 agent"],"by":["claude-code"]} -->

## D-98212 A clip with ownhead: true (unverified) (optional, default false) draws no live head, face or mouth…
Decision: a clip with own_head: true (unverified) (optional, default false) draws no live head, face or mouth over it; her idle head and face fade out under the clip as it fades in. The desk mirrors a clip only when it is the walk clip and she faces left; her front-facing idle figure is never flipped, and her gaze is worked out in screen terms. While she listens, thinks or talks she stops her walk where she is (DeskWorld.speaking), and no new walk starts while she does.
Why: the lead asked for `own_head` so her v9 walk, which draws its own head, is not doubled by the live head; the agent found the app flipped her whenever she faced left, including the front-facing idle figure (its reading at L2514).
Rejected: letting her spoken lines wait until she stops. The lead left the choice open ('your choice'); the agent chose stop-first, and no reason beyond that is stated.

<!-- librarian {"since":"2026-12-21","evidence":["93c80850:L2475 agent","93c80850:L2514 agent","93c80850:L2586 agent","93c80850:L2844 agent"],"by":["claude-code"]} -->

## D-98213 Per-target art pack file cap raised from 256 to 512
Decision: the per-target file cap is 512 (manifest included), up from 256: `ArtPackIndex.maxFiles` in AmikaCore/Sources/AmikaCore/ArtPack.swift, the Bridge's MAX_FILES in amika-watch-bridge/bridge/art_pack.py, and docs/ALIVE.md. `ArtPackImport.maxFiles` (2,000 per zip) and the size limits stay as they are. The importer's error text should name the change so an older app says it needs a newer Amika.
Why: the sender's art pack v9 phone-full target is 314 files (250 plus a 64-frame walk), and the 256 cap refuses it. The sender asked for the change, with tests at 314 accepted and 513 refused with `.tooManyFiles`, and a check that frames stream per clip.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["93c80850:L2850 tool","93c80850:L2852 agent","93c80850:L2858 agent","93c80850:L2910 agent","93c80850:L2912 tool"],"by":["claude-code"]} -->

## F-art-98200 Clip and frame limits for art packs
BodyClip.maxFrames is 240 per clip (AmikaCore/Sources/AmikaCore/BodyClip.swift:149), so a target with several clips spreads its frames across them. The apps' ClipFrameCache (Shared/AliveBodyView.swift:235) keeps at most 64 MB of decoded frames, never a whole clip. The Bridge's hash cache holds 4096 entries, which is 8 targets times 512, so it fits the new cap.

<!-- librarian {"since":"2026-12-21","evidence":["93c80850:L2869 tool","93c80850:L2905 tool","93c80850:L2909 agent","93c80850:L2891 agent"],"by":["claude-code"]} -->

## F-build-98201 BodyClip name is a String; comparing it with a member like `.walk` does not compile
In AmikaCore tests, `$0.name == .walk` fails with "cannot infer contextual base in reference to member 'walk'" because BodyClip.name (unverified) (`clips[].name`) is a String. Compare with the string literal "walk" instead.

<!-- librarian {"since":"2026-12-21","evidence":["93c80850:L2996 tool","93c80850:L3002 tool","93c80850:L3008 agent"],"by":["claude-code"]} -->

## F-ci-98201 Mac dispatch waited about two hours behind Compile load
A loop that dispatched mac-app.yml only when Compile (workflow 441901642) had at most one run in progress or queued waited about two hours on 3169902 (2 to 4 Compile runs queued or in progress throughout). The Mac run started only on 973efbd (run 50708733085, 23 of 23 passed). Plan Mac builds around Compile's queue.

<!-- librarian {"since":"2026-12-21","evidence":["93c80850:L3073 agent","93c80850:L3087 tool","93c80850:L3121 tool","93c80850:L3145 tool","93c80850:L3161 agent"],"by":["claude-code"]} -->

## F-mac-ui-tests-98202 Desk CPU UI test on 973efbd
Mac run 50708733085 on 973efbd: 23 of 23 passed. Desk CPU read 16.6 % standing still and 16.1 % wandering.

<!-- librarian {"since":"2026-12-21","evidence":["93c80850:L3145 tool","93c80850:L3161 agent"],"by":["claude-code"]} -->
