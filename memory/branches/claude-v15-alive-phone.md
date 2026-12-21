---
title: Notes from branch claude/v15-alive-phone
type: branch-notes
branch: claude/v15-alive-phone
---
# Notes from branch `claude/v15-alive-phone`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-41700 alive-phone: Home's wander runs in both layouts; full body stays off by default; UI tests at rest unless -AmikaWander
alive-phone step 1 (d90e38d): HomeWander moves her along her band in the full-body layout (below her words) and the bust layout (behind the words over her lower part); no band when her words sit beside her or at the accessibility text sizes. FullBodySwitch.defaultOn stays false. Existing UI tests keep her at rest unless they pass -AmikaWander. Rejected: flipping the full-body default in this step.
Why: Turning the full body on by default would move PhoneHomeUITests' bust layout checks; that default is the lead's and the

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41701 alive-phone: the greeting on open is an answer, not an unprompted line
alive-phone step 2 (c0e4eba): OpenGreeting spends none of the proactive budget (D-27809). It is held by the care episode, quiet hours, a running turn and a 20-minute gap after her last greeting or the last Chat line. Her mind writes the line through its raw model stream on the aside chain, so nothing goes to her memory or history. The line is cleaned and phrase-screened; otherwise a rule-built line is used. Speaking is skipped under -AmikaUITest.
Why: The brief: opening the app counts as the person's prompt.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-41702 alive-phone: walk clip, own_head and the 512-file cap taken from desk-life; its Mac window code left out
Decision: take only the walk clip, `own_head` and the 512-file cap from origin/claude/v15-desk-life into claude/v15-alive-phone (step 1); leave desk-life's Mac window code out.
Why: the phone's Home wander needs the walk clip and its supporting pieces; the agent's stated reason at L155: "Pulling only the walk-clip pieces from desk-life (the `walk` clip, `own_head`, the 512-file cap); its Mac window code stays out."

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L155 agent","81242ab8:L169 agent","81242ab8:L739 agent","81242ab8:L745 agent"],"by":["claude-code"]} -->

## F-build-41700 AmikaCore full swift test on this Linux PC: 4350 tests, about 373 s
On this Linux PC, `PATH=/opt/swift/usr/bin:$PATH swift test` in AmikaCore/ ran 4350 tests in 774 suites and passed after 372.753 seconds with one known issue (alive-phone step 1, d90e38d). The full check_all.sh gate ran about 30 minutes in a detached worktree.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L756 tool","81242ab8:L763 agent","81242ab8:L770 agent"],"by":["claude-code"]} -->

## F-ci-41700 Compile runs from several branches queue at once; a new Compile can wait behind five
On 2026-12-21, Compile runs from several claude/v15-* branches were queued or in progress together: 4 at L829 and 6 at L841. Compile 50729899916 on claude/v15-alive-phone at b53ea6b was queued behind five other runs at L857. The wait loop for at most one running Compile timed out with 4 and then 6 active, and the push went ahead anyway.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L829 tool","81242ab8:L841 tool","81242ab8:L848 tool","81242ab8:L857 tool"],"by":["claude-code"]} -->
