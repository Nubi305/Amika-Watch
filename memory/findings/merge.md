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

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L977 agent","3fb22bc2:L978 tool","3fb22bc2:L981 agent","3fb22bc2:L982 tool","3fb22bc2:L984 agent"],"by":["claude-code","person"]} -->

## F-merge-05 Merging the lead's d801745 into claude/v15-art-proof dropped art-proof decisions from memory/decisions.md ag
The merge was clean, but memory/decisions.md has 39 entries and lacks D-027, D-039, D-040, D-042 and D-048 to D-051. They remain in memory/.field.jsonl and memory/.librarian/librarian.db. The ids collide with the lead's D-043, D-046 and D-047, and each re-render keeps one side. Not re-added by hand; flagged with `node .context-librarian/cli.mjs flag`.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L2076 agent","e2f266b5:L2082 tool","e2f266b5:L2086 agent"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L977 agent","3fb22bc2:L978 tool","3fb22bc2:L981 agent","3fb22bc2:L982 tool","3fb22bc2:L984 agent"],"by":["person","claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["fc17cccc:L776 tool","fc17cccc:L779 agent","fc17cccc:L808 tool","fc17cccc:L811 agent","fc17cccc:L815 agent","fc17cccc:L816 tool"],"by":["claude-code","person"]} -->

## F-merge-06 After the lead merge, STATE.md's Done lines were dropped by taking the lead's side
Taking the lead's memory/STATE.md during the merge dropped 8 done lines from this branch's memory/STATE.md (e.g. the honesty and persona shipped lines). Restored from the pre-merge version and pushed as 4bd35d2 [skip ci]. After any memory/ merge, check the Done (recent) section.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L766 agent","15d24ad3:L768 tool","15d24ad3:L772 agent","15d24ad3:L780 agent"],"by":["claude-code"]} -->

## F-merge-07 Merging the lead into a branch with memory/ edits: conflict markers stripped, both sides kept
`git merge --no-edit origin/claude/epic-brown-wgr4lg` on claude/v15-presence-c (2026-12-03) conflicted in eight memory/ files: STATE.md, decisions.md, findings/art.md, build.md, ci.md, features.md, tools.md and voice.md. Memory/ was committed first (as F-merge-03 says), and the merge still conflicted. What worked: a script removed the lines starting with the conflict markers from each file, keeping both sides; git add, then commit gave 54662bc, and a grep found no markers left. Outcome: keeping both sides duplicated task ids in memory/STATE.md (T-033 was kept and a copy renumbered T-056). What worked next: take the lead's memory/STATE.md (`git show c2ea4c0:memory/STATE.md`) and add your own task line by hand, then check the duplicate ids with grep (commit 27b71c5).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["fc17cccc:L779 agent","fc17cccc:L808 tool","fc17cccc:L811 agent","fc17cccc:L815 agent","fc17cccc:L816 tool","fc17cccc:L835 tool","fc17cccc:L844 tool","fc17cccc:L895 tool","fc17cccc:L899 agent","fc17cccc:L903 agent"],"by":["claude-code"]} -->
