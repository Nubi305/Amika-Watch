---
title: Merge
type: findings
---
# Merge

## F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
context-b (session_01E2FzviswUtVTqFypw9471A) built these locally but its auto-mode check refused the push (2026-12-02 18:53); not retried. If the user doesn't approve it there, the lead does them at the context merge: (1) bridge/moments.py morning_brief reads day_context.brief() (lines into the template, parts into her inject context with the UNTRUSTED rule), GET /moments/morning refreshes a stale forecast for at most 2 s, a claim's brief never calls Open-Meteo; (2) wipeThisWatch calls DayStore.clear() and sweeps App Group keys with DeleteAll.keysToRemove; (3) CalendarPush.isAccepted(storedAt:wipedAt:) drops a push made before the handled wipe (DeleteAll.handledAtKey); (4) wipeThisPhone calls DayContextRelay.shared.wipe(), and the relay re-checks the switch after its awaits.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
Streaming and crisis care each passed their own tests. Merged (2026-12-02), the Bridge sent care on a streamed turn's last event and no app showed it, because each side was tested against a stand-in of the other (tests/care_fakes.py). Found by writing one test with the real CrisisScreen on /talk, /talk/stream and /live (amika-watch-bridge/tests/test_care_on_every_path.py). Fixed in AmikaCore StreamRelay.careNotice (D-68). When two pieces meet through a stand-in, the lead writes the test with both real pieces before calling the merge done.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-merge-03 A merge with modified memory/ files aborts; committing first and taking the lead's memory/ side
`git merge --no-edit FETCH_HEAD` of origin/claude/epic-brown-wgr4lg aborted with `Aborting` and `Merge with strategy ort failed.` while memory/.field.jsonl, memory/.records.jsonl and memory/ARCHIVE.md were modified. Committing the memory/ files first and merging again gave conflicts only in memory/ (rules.md, STATE.md, decisions.md, findings/ci.md, findings/merge.md, findings/proactive.md, findings/setup.md, findings/voice.md, ARCHIVE.md). What worked: `git checkout --theirs` on those files (the lead's side during a merge), then commit. Commit or stash memory/ before any merge of the lead. Taking the lead's memory/ files in the merge of 5b9e5fa removed six Done lines from memory/STATE.md (restored in 4de2cbc with [skip ci]). After any memory/ merge, check the Done (recent) section of memory/STATE.md. Merge of the lead at fbfe57b (2026-12-03): conflicts in memory/STATE.md, memory/decisions.md, memory/findings/build.md and memory/findings/features.md. What worked: `git checkout --theirs` on memory/STATE.md, and `git merge-file --union` on the other three (keeps both sides' lines, so check each for duplicates). On 2026-12-03 (0f208ac) the lead's merge again conflicted in memory/STATE.md, decisions.md, findings/ci.md and findings/mac.md; both sides were kept by hand, and six of the agent's decisions (D-027, D-039, D-040, D-042, D-043, D-047) that the lead's side had dropped were restored from HEAD. A `git stash pop` that stops at a merge conflict keeps the stash; the two code fi…

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L977 agent","3fb22bc2:L978 tool","3fb22bc2:L981 agent","3fb22bc2:L982 tool","3fb22bc2:L984 agent","984b05f9:L3687 tool","984b05f9:L3689 agent","984b05f9:L3702 tool","984b05f9:L3705 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L977 agent","3fb22bc2:L978 tool","3fb22bc2:L981 agent","3fb22bc2:L982 tool","3fb22bc2:L984 agent","984b05f9:L3687 tool","984b05f9:L3689 agent","984b05f9:L3702 tool","984b05f9:L3705 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L977 agent","3fb22bc2:L978 tool","3fb22bc2:L981 agent","3fb22bc2:L982 tool","3fb22bc2:L984 agent"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-merge-05 Merging the lead's d801745 into claude/v15-art-proof dropped art-proof decisions from memory/decisions.md ag
The merge was clean, but memory/decisions.md has 39 entries and lacks D-027, D-039, D-040, D-042 and D-048 to D-051. They remain in memory/.field.jsonl and memory/.librarian/librarian.db. The ids collide with the lead's D-043, D-046 and D-047, and each re-render keeps one side. Not re-added by hand; flagged with `node .context-librarian/cli.mjs flag`.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2076 agent","e2f266b5:L2082 tool","e2f266b5:L2086 agent"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L977 agent","3fb22bc2:L978 tool","3fb22bc2:L981 agent","3fb22bc2:L982 tool","3fb22bc2:L984 agent"],"by":["person","claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2076 agent","e2f266b5:L2082 tool","e2f266b5:L2086 agent"],"by":["claude-code","person"]} -->

## F-merge-06 After the lead merge, STATE.md's Done lines were dropped by taking the lead's side
Taking the lead's memory/STATE.md during the merge dropped 8 done lines from this branch's memory/STATE.md (e.g. the honesty and persona shipped lines). Restored from the pre-merge version and pushed as 4bd35d2 [skip ci]. After any memory/ merge, check the Done (recent) section.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L766 agent","15d24ad3:L768 tool","15d24ad3:L772 agent","15d24ad3:L780 agent"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure"],"by":["claude-code"]} -->

## F-merge-07 trust-care's crisis hold must join mac-brain's early-surface condition on merge
On claude/v15-mac-brain at 343c0f03, her first segment is released at its closing quote unless `asked` holds the reply. trust-care's commit e5c72dd (claude/v15-trust-care) adds `crisis = not proactive and crisis_care.flagged(context)` and the condition `... and not surfaced and not proactive and not asked and not crisis:`. When the branches merge, keep that line with both holds. Its test is tests/test_brain_protocol.py test_on_a_flagged_turn_she_stays_and_names_help_whatever_the_model_wrote.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L6055 agent","984b05f9:L6073 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L6055 agent","984b05f9:L6073 tool"],"by":["claude-code","person"]} -->

## F-merge-08 Merging a lead branch that also numbered notes gives duplicate note ids
After merging origin/claude/epic-brown-wgr4lg (b49bd71) into claude/v15-trust-care, both branches' librarians had numbered new notes independently. The union merge leaves D-097 to D-101, F-build-25 and F-character-16 to F-character-19 each naming two different notes. The merge kept both sides (88e345f); the ids need renumbering. Flagged with cli.mjs flag.

<!-- librarian {"since":"2026-12-03","evidence":["9ccb828d:L1939 tool","9ccb828d:L1943 agent","9ccb828d:L1944 tool"],"by":["claude-code"]} -->

## F-merge-09 Merging the lead's branch into claude/v15-mouth-everywhere: the first merge aborted and the second conflicted in memory/
Tried: `git merge -q --no-edit FETCH_HEAD` printed `Merge with strategy ort failed.` and aborted. After `git fetch origin claude/epic-brown-wgr4lg`, `git merge --no-edit origin/claude/epic-brown-wgr4lg` conflicted only in memory/STATE.md. Worked: `git checkout --theirs memory/STATE.md && git add memory/STATE.md && git commit -q --no-edit` gave merge d91cb8a.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L472 tool","2e57cfcb:L494 tool","2e57cfcb:L496 agent","2e57cfcb:L497 tool"],"by":["claude-code"]} -->

## F-merge-10 Merging origin/claude/epic-brown-wgr4lg while memory/ is modified aborts; committing memory/ first then merging gave con
Merge of origin/claude/epic-brown-wgr4lg at 5fa551c8 was run with memory/ modified: `Please commit your changes or stash them before you merge.` / `Aborting` / `Merge with strategy ort failed.` After `git add memory && git commit`, the merge conflicted in memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md, memory/findings/build.md and memory/findings/ci.md, and in brain.py and testkit/evals/tests/test_character.py. What worked for the notes: `git merge-file --union` on each file, keeping both sides, then check for duplicate lines. Code conflicts were resolved by hand.

<!-- librarian {"since":"2026-12-04","evidence":["7b272c4d:L1166 agent","7b272c4d:L1169 tool","7b272c4d:L1178 agent","7b272c4d:L1179 tool","7b272c4d:L1200 agent"],"by":["claude-code"]} -->

## F-merge-11 After merging the lead's notes, check memory/ for conflict markers before any push
A merge of the lead's branch can leave conflict markers in memory/ (seen with memory/findings/ci.md in merge 2f8feff on claude/v15-phone-amika). Check before committing or pushing: search memory/ for lines starting with `<<<<<<<` or `>>>>>>>`. The first merge commit 1867e5d was pushed with the markers still in place and was fixed in af21b7b.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L918 tool","01e77706:L922 agent","01e77706:L923 tool","01e77706:L936 tool","01e77706:L938 agent"],"by":["claude-code"]} -->

## F-merge-12 merging the lead's branch into claude/v15-honest-week conflicted in memory/decisions.md and memory/STATE.md
Merging origin/claude/epic-brown-wgr4lg (12aa76f) into claude/v15-honest-week conflicted in memory/decisions.md (at the D-209 and D-210 entries of this branch) and in memory/STATE.md. Resolved with `git checkout --theirs memory/decisions.md memory/STATE.md`, which took the lead's side and dropped honest-week's own D-209 and D-210 entries from the working copy; check those entries after any further merge.

<!-- librarian {"since":"2026-12-04","evidence":["a5fab8da:L782 tool","a5fab8da:L789 tool","a5fab8da:L803 agent"],"by":["claude-code"]} -->

## F-merge-13 Merging the lead's notes into a branch can give two decisions one number
Merging origin/claude/epic-brown-wgr4lg (4223b52) into claude/v15-her-day: memory/decisions.md conflicted. The conflict script kept both sides of every conflict, which left two entries numbered D-246 (her day_care cut and the lead's iPhone Home note). Check the highest decision number on the merged branch and renumber before pushing. A merge with modified memory/ files aborted first (`Aborting`, 'Merge with strategy ort failed'); committing the memory/ files first, then merging, worked.

<!-- librarian {"since":"2026-12-04","evidence":["3ac173c4:L606 tool","3ac173c4:L609 tool","3ac173c4:L615 agent","3ac173c4:L616 tool"],"by":["claude-code"]} -->

## F-merge-14 Lead merges into claude/v15-phone-amika conflict in memory/decisions.md when both sides add decision numbers
Merging the lead's 3141563 (from claude/epic-brown-wgr4lg, 31 commits ahead) into claude/v15-phone-amika (merge a8b7095) conflicted only in memory/decisions.md and memory/STATE.md. Both sides had added new D-numbers (lead D-265 to D-259 region, agent D-265 to D-256 region). Resolved by keeping both sides' entries; memory/STATE.md was kept as the agent's own version (git checkout --ours). Then `node .context-librarian/cli.mjs sync` was run.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L2270 agent","01e77706:L2274 tool","01e77706:L2281 agent","01e77706:L2282 tool","01e77706:L2285 agent","01e77706:L2286 agent","01e77706:L2287 tool"],"by":["claude-code"]} -->

## F-merge-15 Merging the lead branch gave two note ids each for F-build-49 and F-tools-44
After merging origin/claude/epic-brown-wgr4lg into claude/v15-fast-mind (b712a52): F-build-49 and F-tools-44 each name two different notes (this branch's exclude_if contract finding and the lead's M2 Swift finding; this branch's artifact-zip proxy finding and the lead's weekly usage limit). Both kept, not renumbered; flagged with context-librarian flag_problem (id 483). Conflicts in memory/ notes were resolved by removing the markers; STATE.md was taken from the lead and its dropped Done lines restored.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L1803 tool","f42112dc:L1806 agent","f42112dc:L1810 agent","f42112dc:L1813 agent","f42112dc:L1826 agent"],"by":["claude-code"]} -->

## F-merge-16 Decision ids D-271 to D-273 are saved on three branches
phone-memory saved D-271..D-273, phone-mind saved D-271..D-274, and claude/v15-phone-turn saved D-273 ("Phone turn: her turn and context line ported to Swift, proved equal by recorded vectors"). The ids were not renumbered; the lead sorts them when the branches are joined.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L806 tool","722d2df1:L844 agent"],"by":["claude-code"]} -->

## F-merge-17 Lead merge into claude/v15-crisis-reach conflicts in intel-mac.yml and its workflow test when both add a skip input
Merging the lead's 0cc0727 conflicted in `.github/workflows/intel-mac.yml` (the main job's `if:` line) and in `.github/scripts/test_intel_mac_workflow.py` (the jobs list and skip asserts), because both sides added a skip input (`crisis_screen` and `listen_ahead`). Resolved by keeping both inputs in the `if:` and both job names in the list; the workflow tests then passed (12). Merge commit c27d030.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1488 tool","169e526f:L1496 tool","169e526f:L1498 agent","169e526f:L1502 tool","169e526f:L1504 agent","169e526f:L1514 tool"],"by":["claude-code"]} -->

## F-merge-18 Merging origin/claude/epic-brown-wgr4lg into claude/v15-crisis-reach conflicts on note ids in memory/
Merging the lead's branch (5800f0f) into claude/v15-crisis-reach conflicts in memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md and memory/findings/build.md when both sides use the same note ids (here F-build-56 and F-build-57 were used by both). Resolved by `git checkout --theirs` on memory/ (the lead's side), then re-saving the agent's build findings with `node .context-librarian/cli.mjs save --kind finding --topic build` (saved as F-build-74 and D-332).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2144 tool","169e526f:L2148 agent","169e526f:L2187 tool"],"by":["claude-code"]} -->

## F-merge-20 phone-mind into phone-pocket: PhoneModel.swift wipeThisPhone conflict
Merging origin/claude/v15-phone-mind into claude/v15-phone-pocket conflicts in AmikaPhone/Models/PhoneModel.swift at wipeThisPhone: one side has `PhonePocket.shared.deleteAll()`, the other `PhoneMindFiles.deleteAll()`. Both lines stay. The merge also conflicts in memory/findings/phone.md, memory/decisions.md, memory/findings/build.md and memory/STATE.md (notes only).

<!-- librarian {"since":"2026-12-05","evidence":["58cc6f4e:L733 tool","58cc6f4e:L743 tool","58cc6f4e:L746 agent"]} -->

## F-merge-19 After git merge-file --union of memory/decisions.md on the merge with claude/epic-brown-wgr4lg,…
After `git merge-file --union` of memory/decisions.md on the merge with claude/epic-brown-wgr4lg, the file has two `## D-326` headings: one for 'Delete All stops a running pocket day and clears it from memory' and one for 'iPhone Settings is a root list of 7 groups'. The note ids need renumbering before the notes are pushed.

<!-- librarian {"since":"2026-12-05","evidence":["58cc6f4e:L1090 tool"],"by":["claude-code"]} -->

## F-merge-21 Merging crisis-reach into claude/v15-phone-ship conflicted in four memory files; markers were removed keeping both sides
Merging origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship conflicted in memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md and memory/findings/build.md. The agent removed the conflict markers keeping both sides (commit ce62d53, [skip ci]). Check the memory files after such a merge.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"],"by":["claude-code"]} -->

## F-merge-22 Merging the lead's a5ca8056 conflicted in four memory/ files, and both sides used the same note ids
Merge of origin/claude/epic-brown-wgr4lg (a5ca8056) into claude/v15-phone-eval conflicted in memory/ARCHIVE.md, memory/decisions.md, memory/findings/ci.md and memory/findings/tools.md. Both sides had used the same ids for different notes (D-325 to D-330, F-ci-89, F-tools-54). What worked: delete the conflict markers with sed (keeping both sides), then run `node .context-librarian/cli.mjs sync`, which imported the hand edits and re-rendered the files. Check the ids afterwards: the local branch's decisions were then changed from D-328 to D-335 by hand.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L1899 tool","8072da25:L1906 tool","8072da25:L1912 tool","8072da25:L1936 agent","8072da25:L1937 tool","8072da25:L1952 agent"]} -->

## F-merge-23 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"],"by":["claude-code"]} -->

## F-merge-17700 Merging lead 807c0e4f and true-word 6fc0ace conflicts in brain.py's import block
Merging true-word's 6fc0ace into claude/v15-phone-turn gave 'CONFLICT (content): Merge conflict in amika-brain/amika_brain/brain.py' at the from . import line: HEAD had nothing_done, true-word had deed_care. Worked: one import line importing both deed_care and nothing_done (commit 109a0aa8).

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L13521 tool","722d2df1:L13524 tool","722d2df1:L13526 agent","722d2df1:L13527 tool"],"by":["claude-code"]} -->

## F-merge-17701 Worker branch merge sequence (lead merges the worker's branch whole) and a 'never merge this branch' rule that the trans
As of 2026-12-07 the lead had picked the worker's three round-32 commits onto the lead's local branch as one commit, and its gate was running. The lead pushes once its gate passes and the Mac compile 47717857259 is green (still running at that line). The deed rule has passed its blind re-run and the lead merges it in its next gate. The worker then merges the lead into its own branch and reports anything its branch still has that the lead lacks. After that the lead merges the worker's branch whole. The worker's message says the 'never merge this branch' rule ends at that point. The words of that rule, and who set it, are not in this transcript, so nothing here says what the rule required before. Seen in the lines, not confirmed beyond them.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L15441 agent"],"by":["claude-code"]} -->

## F-merge-17702 git merge of the lead branch aborts when memory/ has uncommitted notes changes
A `git merge --no-edit FETCH_HEAD` on claude/v15-phone-turn failed with "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl. Please commit your changes or stash them before you merge." Worked: commit the memory/ notes first (`git add memory && git commit`), then merge; the merge of 0803f6c3 then went through cleanly.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L17455 tool","722d2df1:L17458 agent","722d2df1:L17459 tool"],"by":["claude-code"]} -->

## F-merge-1600 A merge is refused while memory/.records.jsonl has local changes
Tried: git merge --no-edit FETCH_HEAD failed with: error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl. Please commit your changes or stash them before you merge. What worked: commit memory (git add memory; git commit -m 'Notes [skip ci]') first, then merge.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4570 tool","5e21f526:L4574 agent"],"by":["claude-code"]} -->

## F-merge-1601 Merging a lead commit can stop with an unmerged memory/REPORT.md; abort, then merge the newer lead head
Merging the lead's b3734078 into claude/v15-phone-ship stopped with `You have unmerged paths` on memory/REPORT.md. Checks run on that half-merged tree are not valid. What worked: `git merge --abort`, then `git merge --no-edit` of the lead's newer head 3fde9b16, which merged cleanly. Run check_all again after the clean merge.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L6429 tool","5e21f526:L6437 agent","5e21f526:L6438 agent","5e21f526:L6439 tool"],"by":["claude-code"]} -->

## F-merge-1602 Merging the lead when the lead deleted a branch note gives a modify/delete conflict
Merging origin/claude/epic-brown-wgr4lg (35a8ad6e) into claude/v15-phone-ship failed with 'CONFLICT (modify/delete): memory/branches/claude-v15-phone-ship.md deleted in origin/claude/epic-brown-wgr4lg and modified in HEAD.' The fix was to keep the HEAD copy with git add, then commit the merge (1c34b034). An earlier merge attempt had not completed.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6648 tool","5e21f526:L6654 agent","5e21f526:L6646 agent"],"by":["claude-code"]} -->

## F-merge-48000 memory/REPORT.md conflicts on every lead merge; take the lead's copy
Merging the lead (b3734078) into claude/v15-phone-eval conflicted only in `memory/REPORT.md`, a file the notes tool generates. Worked: `git checkout --theirs memory/REPORT.md && git add memory/REPORT.md memory && git commit`. Expect the same conflict on later lead merges.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L12703 tool","8072da25:L12710 tool","8072da25:L12718 agent"],"by":["claude-code"]} -->

## F-merge-17703 Merging the lead's branch into claude/v15-phone-turn can hit an add/add conflict in memory/REPORT.md
Merging origin/claude/epic-brown-wgr4lg (lead b3734078) into claude/v15-phone-turn gave `CONFLICT (add/add): Merge conflict in memory/REPORT.md`, with `Automatic merge failed`. Resolved with `git checkout --theirs memory/REPORT.md` (the lead's copy), then `git add` and git commit --no-edit (unverified); the merge is 7297fe9d.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L17881 tool","722d2df1:L17885 agent","722d2df1:L17887 tool"],"by":["claude-code"]} -->

## F-merge-2600 A git merge is refused while memory/.records.jsonl has local changes
Tried: git merge --no-edit FETCH_HEAD on claude/v15-needs-you failed with "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting". What worked: commit the local changes first (git add -A && git commit as "Notes [skip ci]"), then merge; the merge then went through with no conflicts (8effcf56).

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L1714 tool","1417de36:L1720 agent","1417de36:L1728 tool"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-merge-23600 Crisis-reach's head carries phone-meaning's unreviewed rounds; merging the head brings 35 files
The branch claude/v15-crisis-reach carries phone-meaning's rounds 1 and 1b (gate hook 6615ff5e, journal commit 23875d5e). Per the lead's message, a merge of the branch head would bring 35 non-notes files of phone-meaning's unreviewed work into the lead, with conflicts in docs/CRISIS.md and docs/KNOWN_ISSUES.md. The journal sha merges right after phone-meaning's merge; do not rebase.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12412 tool"],"by":["claude-code"]} -->

## F-merge-63900 Merging the lead's b438e069 into phone-memory conflicts on the memory branch note; keep the local copy
Merging the lead's b438e069 into claude/v15-phone-memory gave: `CONFLICT (modify/delete): memory/branches/claude-v15-phone-memory.md deleted in b438e069 and modified in HEAD.` The file was left in the tree as HEAD's version. Resolved with `git add memory/branches/claude-v15-phone-memory.md` and a commit; the conflicted file is kept, not deleted (Why: not stated). The other files merged automatically.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L7414 tool","2b5c70e6:L7424 agent","2b5c70e6:L7425 tool"],"by":["claude-code"]} -->

## F-merge-17704 Merging the lead's fdfd29cb conflicts on memory/branches/claude-v15-phone-turn.md (modify/delete)
Merging the lead's fdfd29cb into claude/v15-phone-turn gave `CONFLICT (modify/delete): memory/branches/claude-v15-phone-turn.md deleted in fdfd29cb and modified in HEAD`. Resolved by keeping this branch's version (git add, then commit as 1bd8d78a with `[skip ci]`). No source file conflicted, including BrainTurn.swift and PhoneModel.swift.

<!-- librarian {"since":"2026-12-13","evidence":["722d2df1:L20874 tool","722d2df1:L20878 agent","722d2df1:L20879 tool"],"by":["claude-code"]} -->

## F-merge-1800 Merging the lead's 90dcb22e: the notes file was deleted upstream and modified locally
git merge FETCH_HEAD of the lead's 90dcb22e first failed with 'Your local changes to the following files would be overwritten by merge: memory/.records.jsonl'; committing the notes first let the merge start. It then stopped with CONFLICT (modify/delete): memory/branches/claude-v15-his-life.md deleted in 90dcb22e and modified in HEAD; the local version was kept (git add then git commit --no-edit, merge 670f91dc).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13200 tool","3534add4:L13204 tool","3534add4:L13209 tool"],"by":["claude-code"]} -->

## F-merge-24 Worker merges conflict in memory/ notes files almost every time
Merging a worker branch into the lead conflicts in memory/ files (findings, rules, ARCHIVE.md, STATE.md) almost every time. Resolve by keeping both sides of each conflict, then run `node .context-librarian/cli.mjs sync`, then check for conflict markers before any push. A worker's restatement of the lead's push rule also landed in memory/rules.md as R-008 after the device-day-c merge; it was flagged.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L12711 tool","ca86516d:L12716 tool","ca86516d:L12717 agent","ca86516d:L12830 tool","ca86516d:L12838 agent"],"by":["claude-code"]} -->

## F-merge-25 A notes sync after a merge can retire live notes as merged into unrelated decisions
After merging claude/v15-own-voice into the lead, `node .context-librarian/cli.mjs sync` moved F-build-14 ("A new RAM store changes the /debug contract fixture") to the archive as merged into D-053, an unrelated decision (art-proof stage 2). It also retired live D-064 as merged into D-060 and revived archived D-060. Worked instead: F-build-14 was restored by hand, and the tool was flagged with `node .context-librarian/cli.mjs flag`. After a merge, check the git diff of memory/ before committing.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L15153 agent","ca86516d:L15160 agent","ca86516d:L15164 agent","ca86516d:L15180 agent","ca86516d:L15181 tool","ca86516d:L15184 agent"],"by":["claude-code"]} -->

## F-merge-26 Notes merges: sync can drop or renumber merged entries
Merging a branch whose memory/ notes lack an entry made `node .context-librarian/cli.mjs sync` import the absence as a hand deletion: F-ci-12 was retired by a merge twice. Taking one side of a conflicted memory/findings/apps.md dropped that branch's six new entries (F-apps-05, 06, 09 to 12), though memory/.records.jsonl held them; they were restored by hand, then sync. Parallel branches also allocated the same new ids (D-083 to D-087, D-097 to D-101, F-build-19 to 21, F-ci-20), renumbered on merge (D-103 to D-107, F-build-26 to 28, F-ci-25). Check ids and missing entries after each notes merge.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L15838 tool","ca86516d:L15842 agent","ca86516d:L16292 agent","ca86516d:L16265 tool"],"by":["claude-code"]} -->

## F-merge-2900 claude/v15-mac-hands and the lead diverge on batch43
Finding: claude/v15-mac-hands carries batch43 (soul 91a5eb32 with review fixes 1-3, errands 4e5d5f1d steps 1-7) but the lead branch claude/epic-brown-wgr4lg at 6ebcc1d does not. Merging the lead into mac-hands gave 7 conflicted files (brain.py, conftest.py, bridge app.py, crisis.py, openamika_live.py, docs/CRISIS.md, docs/compile/REQUEST.md; 21 unmerged entries). Resolved keeping both sides; git merge-base was c539989983b8dcbb5602f9e4a4d35ebc234dc1f6. Gate exit 0 after resolution (74accd6).

<!-- librarian {"since":"2026-12-18","evidence":["610063b1:L1693 tool","610063b1:L1699 tool","610063b1:L1711 tool","610063b1:L1839 tool","610063b1:L1847 tool"],"by":["claude-code"]} -->

## F-merge-3000 Merging origin/claude/v15-mac-hands into a branch that added tool lists conflicts in six files
Merging `origin/claude/v15-mac-hands` into `claude/v15-web-eyes` conflicted in AmikaCore/Sources/AmikaCore/AgentPolicy.swift, AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/agent_cases.json, amika-brain/amika_brain/agent_policy.py, amika-brain/tests/test_soul.py, amika-watch-bridge/bridge/agent_gate.py and amika-watch-bridge/tests/test_agent_gate.py. Both sides' tool entries were kept (web-eyes and mac-hands); the fixture was regenerated with `../tools/soul_fixtures.py` run from amika-watch-bridge. The conflict is in the tool lists, not the logic, so check the defaults after the merge (mac-hands tools ask first).

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L872 tool","f1e513cd:L876 tool","f1e513cd:L884 tool","f1e513cd:L939 agent","f1e513cd:L945 tool","f1e513cd:L1337 tool"],"by":["claude-code"]} -->

## F-merge-2800 Merging batch48 into hands-more: seven conflicts, union resolution
Merging the lead (batch48, then e53dd4cf) into claude/v15-hands-more conflicted in AgentPolicy.swift, agent_cases.json, RouteMirrorTests.swift, PhoneHands.swift, agent_policy.py, test_soul.py and agent_gate.py. Resolved as a union of both sides' rows: Mac enforced list is the lead's plus contacts.read; the phone's list is ours. A Python replace missed the last DEFAULTS row (news.today) in agent_gate.py; check the DEFAULTS by grep after resolving.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4048 tool","5a4b1d65:L4155 tool","5a4b1d65:L4168 agent","5a4b1d65:L4179 agent","5a4b1d65:L4180 agent"],"by":["claude-code"]} -->

## F-merge-41700 Lead's docs/compile/REQUEST.md merge conflict: keep both sides
Merging lead 26b92e056 into claude/v15-alive-phone conflicted only in docs/compile/REQUEST.md, a list where each branch adds its own line. Both sides were kept (the lead's line first, then the branch's line) with a small Python rewrite of the conflict block, then `git add`. The other lead changes (AmikaCore BodyClip.swift, AmikaPhone/AmikaPhoneApp.swift, AmikaPhone/Models/PhoneModel.swift) merged without conflict.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L945 tool","81242ab8:L955 tool","81242ab8:L960 agent"],"by":["claude-code"]} -->

## F-merge-52700 git merge refuses when memory notes have uncommitted changes
`git merge --no-ff --no-commit 26b92e056` failed with: "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl". Fix: commit the memory/ changes first ("Notes: checkup notes [skip ci]"), then the merge ran and gave three conflicts (DeleteAll.swift, PhoneModel.swift, docs/compile/REQUEST.md).

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1090 tool","47456756:L1095 agent","47456756:L1096 tool"],"by":["claude-code"]} -->

## F-merge-40000 Git merge --no-edit 26b92e056 with a modified memory/.records.jsonl
Tried: git merge --no-edit 26b92e056 with a modified memory/.records.jsonl. Error: 'error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting'. Worked: commit memory/ first ('crash-intake: librarian notes [skip ci]'), then merge.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L894 tool","cd54363b:L898 agent"],"by":["claude-code"]} -->

## F-merge-33600 Lead merge conflicts in docs/compile/REQUEST.md
Merging origin/claude/epic-brown-wgr4lg into claude/v15-crash-shield conflicted in docs/compile/REQUEST.md: both sides append status lines at the same place. Resolved by keeping both sides' lines with no conflict markers left; merge committed as 40c840b9f.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L2203 tool","f944ee1c:L2208 tool","f944ee1c:L2217 agent","f944ee1c:L2218 tool"],"by":["claude-code"]} -->

## F-merge-3600 Merging the lead at 4c259e679 into real tasks: two conflicts, three Swift test failures
Merging claude/epic-brown-wgr4lg at 4c259e679 into claude/v15-real-tasks gave conflicts in AmikaCore/Sources/AmikaCore/Hands.swift and docs/compile/REQUEST.md; both sides were kept with sed. The Swift run then failed three tests: talkIsNotTaken with 'remind me to call mum when I get home' (now a place reminder), everyPhoneToolHasOneSentence (places.remind had no sentence) and fromTheDefaultsItSetsExactlyTheIntendedSwitches (places.remind was turned on). Fixed in c15832d10; the filter run passed 77 tests in 21 suites.

<!-- librarian {"since":"2026-12-20","evidence":["47c2c803:L6006 tool","47c2c803:L6021 tool","47c2c803:L6028 tool","47c2c803:L6070 tool"],"by":["claude-code"]} -->

## F-merge-4000 Merging the lead fails when memory/.records.jsonl has local edits
Tried: git merge --no-edit origin/claude/epic-brown-wgr4lg with a local change to memory/.records.jsonl. Error: 'Aborting' then 'Merge with strategy ort failed.' What worked: git stash -q, git merge -q --ff-only origin/claude/v15-voice-turns, git merge --no-edit origin/claude/epic-brown-wgr4lg, then git stash pop.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3109 tool","e1102fb4:L3115 agent","e1102fb4:L3116 tool"],"by":["claude-code"]} -->

## F-merge-31200 Merging the lead fails while memory/.records.jsonl has uncommitted changes
Finding: `git merge --no-edit 26b92e056` aborted with "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge." Fix that worked: commit the notes (`git add memory && git commit`) first, then merge; the merge then completed with no conflicts (891dd10).

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1747 tool","9e13c75c:L1752 tool"],"by":["claude-code"]} -->

## F-merge-2400 A merge stops when memory notes are uncommitted
`git merge --no-commit --no-ff origin/claude/epic-brown-wgr4lg` aborted with `error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl`. Fix that worked: commit the notes first (`git add memory && git commit`), then merge. The merge then conflicted in AmikaPhone/Models/PhoneModel.swift and docs/compile/REQUEST.md; both were resolved keeping both sides.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3124 tool","93275b4f:L3128 agent","93275b4f:L3129 tool"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->
