---
title: Merge
type: findings
---
# Merge

## F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
context-b (session_01E2FzviswUtVTqFypw9471A) built these locally but its auto-mode check refused the push (2026-12-02 18:53); not retried. If the user doesn't approve it there, the lead does them at the context merge: (1) bridge/moments.py morning_brief reads day_context.brief() (lines into the template, parts into her inject context with the UNTRUSTED rule), GET /moments/morning refreshes a stale forecast for at most 2 s, a claim's brief never calls Open-Meteo; (2) wipeThisWatch calls DayStore.clear() and sweeps App Group keys with DeleteAll.keysToRemove; (3) CalendarPush.isAccepted(storedAt:wipedAt:) drops a push made before the handled wipe (DeleteAll.handledAtKey); (4) wipeThisPhone calls DayContextRelay.shared.wipe(), and the relay re-checks the switch after its awaits.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
Streaming and crisis care each passed their own tests. Merged (2026-12-02), the Bridge sent care on a streamed turn's last event and no app showed it, because each side was tested against a stand-in of the other (tests/care_fakes.py). Found by writing one test with the real CrisisScreen on /talk, /talk/stream and /live (amika-watch-bridge/tests/test_care_on_every_path.py). Fixed in AmikaCore StreamRelay.careNotice (D-68). When two pieces meet through a stand-in, the lead writes the test with both real pieces before calling the merge done.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-merge-03 A merge is refused while memory/.records.jsonl has local changes
Finding: git merge of the lead branch failed with 'error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl'. The notes hook rewrites that file; commit it (git add memory, then commit) before merging.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L835 tool","a6386375:L837 agent"],"by":["claude-code"]} -->

## F-merge-04 Merging the lead into claude/v15-design conflicts on the memory/ notes files
Finding: git merge --no-edit FETCH_HEAD (unverified) of the lead (15685acc) into claude/v15-design stopped with 'Automatic merge failed; fix conflicts and then commit the result.' Conflicts were in memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md, memory/findings/ci.md and memory/findings/tools.md. Resolved by taking the lead's version of each (git checkout --theirs), then committing; the merge commit is a4fbd4fd.

<!-- librarian {"since":"2026-12-03","evidence":["a6386375:L2079 agent","a6386375:L2080 tool"],"by":["claude-code"]} -->
