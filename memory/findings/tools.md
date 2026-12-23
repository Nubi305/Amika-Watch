---
title: Tools
type: findings
---
# Tools

## F-tools-01 A foreground sleep chained with a command is blocked
The harness blocked `sleep 240` chained with a gh api call: "Blocked: sleep 240 followed by". Waits longer than a short sleep have to be started with run_in_background, not chained.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-02 known_failure"],"by":["claude-code","person"]} -->
<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-02 known_failure","2026-12-02 known_failure"],"by":["claude-code","person"]} -->
<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-02 known_failure","2026-12-02 known_failure"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L557 tool","984b05f9:L559 agent"],"missed":["2026-12-05 known_failure","2026-12-04 known_failure","2026-12-04 known_failure","2026-12-04 known_failure","2026-12-04 known_failure"],"by":["claude-code","person"]} -->

## F-git-01 The session stop hook refuses to end a turn with unpushed commits
This session's stop hook requires unpushed commits to be pushed before a turn may end, so a push cannot be held to a set time. The agent's planned 20:15 UTC push went at 19:42 UTC instead.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["984b05f9:L929 agent"],"by":["claude-code"]} -->

## F-tools-04 Sandbox network: api.github.com returns 403 and the Swift Docker image cannot be pulled; git clone of GitHub repos works
From the sandbox, api.github.com returned 403 (release lookup), and a raw.githubusercontent.com path for Ollama's cache.go returned 404. `git clone` of https://github.com/ollama/ollama.git and https://github.com/ggml-org/llama.cpp.git (depth-limited, no blobs) worked, so source is read from a clone in the scratchpad. `docker pull -q swift:6.2-noble` from Docker Hub failed with "request to https://registry-1.docker.io/v2/library/swift/manifests/6.2-noble: 429 Too Many Requests"; the public.ecr.aws mirror's layer download returned "Forbidden (agent proxy: no rule or network setting allows this host)". Swift code therefore runs only in CI (amika-brain.yml honesty-swift job), not in the sandbox.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2604 agent","984b05f9:L2605 tool","984b05f9:L2616 agent","984b05f9:L2636 agent"],"missed":["2026-12-19 known_failure","2026-12-04 known_failure"],"by":["claude-code","person"]} -->

## F-tools-08 sync --allow-deletions applied held deletions the agent had not checked
Running `node .context-librarian/cli.mjs sync --allow-deletions` to drop four duplicated STATE.md task lines (T-042..T-045) also removed decisions D-039..D-043 from memory/decisions.md, which other sessions had written (design's D-041 among them). The agent restored memory/decisions.md from the previous commit (41 entries). Flagged with `cli.mjs flag`. Check the held deletions before using sync --allow-deletions.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1430 agent","e2f266b5:L1431 tool","e2f266b5:L1448 tool","e2f266b5:L1465 tool","e2f266b5:L1469 agent","e2f266b5:L1519 agent","e2f266b5:L1520 tool"],"by":["claude-code"]} -->

## F-tools-09 Fable usage limit reached 2026-12-02 ~23:12 UTC (resets Dec 5 01:00 UTC); workers continued on Opus
Every Fable worker that took a turn after about 23:12 UTC on 2026-12-02 stopped with 'You've hit your Fable limit · resets Dec 5, 1am (UTC)' (seen in presence's session events). Work a stopped session had not pushed stays in that session until it can run again (presence lost its whole first pass). On 2026-12-03 02:42 the lead restarted watch-ui-green (new), mac-setup-c, device-day-c, desktop-c, character-c and presence-c on claude-opus-5-5 with handoff --continue. Lesson: workers should push early and often.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-tools-13 GitHub artifact downloads are refused in this sandbox; job logs are readable
`gh api repos/nubi305/amika-watch/actions/artifacts/$id/zip` failed with `Forbidden (agent proxy: no rule or network setting allows this host)` for `productionresultssa30.blob.core.windows.net` and `productionresultssa10.blob.core.windows.net`. Job logs work: `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs` returned the full step output of a finished job; the shard logs of runs 46988554721 and 46989686815 (78 shard jobs) were read that way.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L99 agent","15d24ad3:L100 tool","15d24ad3:L103 agent","15d24ad3:L110 tool","15d24ad3:L114 agent","15d24ad3:L142 tool"],"missed":["2026-12-03 misled","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure"]} -->

## F-tools-14 save re-renders memory/STATE.md and can drop sections written by others
The notes tool's save re-renders memory/STATE.md from the current session's view and can drop sections another session wrote, such as the lead's 'Tasks (the agent's own list)' section (14 lines). That went into commit d116187 unnoticed. Before committing memory/ files, check `git diff HEAD~1 HEAD -- memory/STATE.md`. Restore with `git checkout HEAD~1 -- memory/STATE.md` and commit with [skip ci] (done as 625821b). Flagged with cli.mjs flag.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-tools-16 check_all.sh piped to tail hides its failure: gate the push on check_all's own exit code
On 2026-12-03 (character-c) a push chained after `check_all.sh 2>&1 | tail -1` went out (7237548) although check_all printed `FAILED: amika-brain pytest`: a pipe's exit code is the last command's (tail's). Save the output to a file, take `rc=$?` from check_all itself, and push only when it is 0 (or `set -o pipefail`).

<!-- librarian {"since":"2026-12-03","evidence":[],"missed":["2026-12-04 known_failure"]} -->

## F-tools-17 Note IDs saved on a branch collide with the lead's IDs on merge; saved notes vanish from lookup
Note IDs saved on a branch collide with the lead's IDs on merge, and saved notes vanish from lookup. `node .context-librarian/cli.mjs save --kind decision` saved amika-brain's decision as D-023, which the setup-mac decision already uses (on the mac-setup branch), so the lead must renumber. On claude/v15-character-c, F-tools-10, F-tools-11 and D-050 were saved before merging the lead (c2ea4c0), and the lead had used the same IDs. After taking the lead's memory/ copies and running `node .context-librarian/cli.mjs sync`, the lead's notes answered to those IDs (for example F-tools-10 showed 'Research sandbox blocks some hosts for the iOS 27 install research'). The notes were re-saved as F-tools-12, F-tools-13 and D-053, and a missing_note problem was flagged. Check IDs with `node .context-librarian/cli.mjs show` after each merge.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L612 tool","15d24ad3:L616 agent","15d24ad3:L617 tool","15d24ad3:L620 agent","15d24ad3:L628 agent","15d24ad3:L633 tool"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure"],"by":["person"]} -->

## F-tools-18 Two similar IDs: --replaces D-041 superseded the wrong note
Tried: saving the lead's Talk-timers decision with --replaces D-041. D-041 in the notes is the Watch Home decision, so that note was superseded and moved to ARCHIVE. The Talk-timers decision is the D-41 row in docs/DECISIONS.md, which has no note of its own. Worked: moved the D-041 block back by hand into memory/decisions.md and ran sync (it printed Imported hand edits: D-041, D-107); show D-041 then lists it active. Check an ID with show before using --replaces.

<!-- librarian {"since":"2026-12-03","evidence":["a80d0bf1:L521 agent","a80d0bf1:L525 agent","a80d0bf1:L531 agent","a80d0bf1:L539 agent","a80d0bf1:L540 tool"],"by":["claude-code"]} -->

## F-tools-19 A sandbox container restart stops background watchers; the git commits survive
A container restart during the wait for macOS run 47125971976 stopped the background CI watcher (bcg5y3l6n). The local commits were still there after the restart. The watcher was re-armed as background task be3ib8m75 with an until-loop on the run's status, sleep 120 between checks.

<!-- librarian {"since":"2026-12-03","evidence":["d20d5b29:L1318 agent","d20d5b29:L1321 agent","d20d5b29:L1329 agent"],"by":["claude-code"]} -->

## F-tools-20 check_all.sh can run on one commit in a git worktree while the working tree has other edits
Run check_all on a commit while the working tree has other uncommitted edits: `git worktree add -q --detach $W HEAD` in the scratchpad, symlink the Bridge venv into the worktree as `amika-watch-bridge/.venv`, then run `.github/scripts/check_all.sh` in the background, writing its output to a log file. Read the log's rc line for the result.

<!-- librarian {"since":"2026-12-03","evidence":["5104b33b:L243 agent","5104b33b:L244 agent","5104b33b:L250 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L612 tool","15d24ad3:L616 agent","15d24ad3:L617 tool","15d24ad3:L620 agent","15d24ad3:L628 agent","15d24ad3:L633 tool"],"missed":["2026-12-03 known_failure"],"by":["person"]} -->

## F-tools-21 Restoring memory/STATE.md from a pre-merge commit by shell redirect was refused by the auto-mode classifier
Overwriting memory/STATE.md with this branch's pre-merge copy (a shell redirect from git show) was denied: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." What worked instead: moving the 8 misplaced done task lines from Changed by the checks to Done (recent) with a short script, then committing with [skip ci]. The lead's lines remain under Changed by the checks until the file is fixed by hand.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1232 agent","351b4f2f:L1233 tool","351b4f2f:L1236 agent","351b4f2f:L1239 agent"],"by":["claude-code"]} -->

## F-tools-22 The gh runs listing key is workflow_runs, not runs
Filtering the gh API runs listing with jq `.runs[]` failed with 'cannot iterate over: null' in a background loop, which was then stopped. The listing's array is under `workflow_runs`; the same listing with `.workflow_runs[]` worked.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L2230 tool","351b4f2f:L2237 tool","351b4f2f:L2240 tool","351b4f2f:L2241 agent"],"by":["claude-code"]} -->

## F-tools-23 check_all.sh did not run the Character workflow's eval tests, so a merge broke one unseen
check_all.sh now has an 'evals pytest' step (testkit/evals/tests and test_character_workflow.py, about 4 s), pinned by test_check_all.py. The stale assertion became test_the_shipped_moment_block_is_the_now_settled_variant. The same gap hid a merge effect: mac-brain's read-ahead (preread, on by default) added model calls to the memory-long eval, so memory_long.py builds her brain with preread=False.
Why: The mac-brain merge (343c0f03) shipped the now-settled moment block (D-100), and testkit/evals/tests/test_character.py s

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-tools-24 gh api workflow dispatch: one -f field per input
Dispatching character.yml with gh api works with one -f field per input: -f ref=claude/v15-trust-care, -f "inputs[set]=tune", -f "inputs[variants]=shipped,trust", -f "inputs[seeds]=1,2", -f "inputs[shards]=6". Passing the input name through a variable and then the value in a separate -f (inputs[$1 then the value) failed with: unexpected override existing field under "inputs". The one-field-per-input form dispatched runs 47174738708 and 47176565424 and the memory-long run 47174724244.

<!-- librarian {"since":"2026-12-03","evidence":["9ccb828d:L1998 tool","9ccb828d:L2000 agent","9ccb828d:L2001 tool","9ccb828d:L2037 tool","9ccb828d:L2030 tool"],"by":["claude-code"]} -->

## F-tools-25 Saving a decision after merging the lead's branch can reuse a number the lead's archived note already has
After merging origin/claude/epic-brown-wgr4lg at 665b91b, the save command gave the new decision D-145, because this branch's counter was behind. The merge of memory/ARCHIVE.md then dropped the lead's archived note 'D-145 Recall repair: her reply to a made-up shared memory is replaced in her brain'. Worked: flagged the collision with the librarian, re-saved the decision as D-177, and left the lead's entry on the lead's branch (not restored here). Check the highest decision number on the merged branch before saving.

<!-- librarian {"since":"2026-12-04","evidence":["f81e0230:L569 agent","f81e0230:L570 tool","f81e0230:L593 tool","f81e0230:L599 tool","f81e0230:L605 agent","f81e0230:L608 tool"],"by":["claude-code"]} -->

## F-tools-26 Sleep chained with a tail command is blocked in the foreground
Running 'sleep 240' followed by 'tail -5' on the crisis-guard log was blocked by the harness; the agent then waited for the background task's notification instead. Use the background-task notification or Monitor with an until-loop, not a chained sleep.

<!-- librarian {"since":"2026-12-03","evidence":["35baa18e:L340 agent","35baa18e:L341 tool","35baa18e:L343 agent"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-04","evidence":["35baa18e:L340 agent","35baa18e:L341 tool","35baa18e:L343 agent"],"missed":["2026-12-05 known_failure","2026-12-05 known_failure","2026-12-04 known_failure","2026-12-04 known_failure","2026-12-04 known_failure"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-05","evidence":["35baa18e:L340 agent","35baa18e:L341 tool","35baa18e:L343 agent"],"missed":["2026-12-05 known_failure","2026-12-05 known_failure","2026-12-04 known_failure","2026-12-04 known_failure","2026-12-04 known_failure"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-05","evidence":["35baa18e:L340 agent","35baa18e:L341 tool","35baa18e:L343 agent"],"missed":["2026-12-05 known_failure","2026-12-05 known_failure","2026-12-04 known_failure","2026-12-04 known_failure","2026-12-04 known_failure"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-05","evidence":["35baa18e:L340 agent","35baa18e:L341 tool","35baa18e:L343 agent"],"missed":["2026-12-05 known_failure","2026-12-05 known_failure","2026-12-04 known_failure","2026-12-04 known_failure","2026-12-04 known_failure"],"by":["claude-code"]} -->

## F-tools-27 A git tag push is denied when chained with a branch push in the same Bash call
In the device-truth session, `git push -u origin claude/v15-device-truth 2>&1 | tail -2 && git tag unwired-1 6e72c29 && git push origin refs/tags/unwired-1 2>&1 | tail -2` was denied: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight]." The branch-only push `git push -u origin claude/v15-device-truth` succeeded.

<!-- librarian {"since":"2026-12-04","updated":"2026-12-04","evidence":["57109e68:L448 tool","57109e68:L457 tool"],"by":["claude-code","person"]} -->

## F-tools-29 GitHub artifact zip download is blocked by the agent proxy; job logs work
Tried: gh api for the run's artifact zip (follow-up-s1 and follow-up-s2). Error: 'Get "https://productionresultssa19.blob.core.windows.net/...": Forbidden (agent proxy: no rule or network setting allows this host)', with connect_rejected HTTP 403 from the proxy. Worked: gh api repos/nubi305/amika-watch/actions/jobs/$J/logs with the job id, then grep the FOLLOW-UP line and the per-thread rows.

<!-- librarian {"since":"2026-12-04","evidence":["ddec2ac7:L557 tool","ddec2ac7:L560 agent","ddec2ac7:L561 agent"],"by":["claude-code"]} -->

## F-tools-28 ollama.com is blocked here, so no model can run on this PC
Tried: curl -sS -o /dev/null -w "%{http_code}\n" https://ollama.com/install.sh. Error: 'curl: (56) CONNECT tunnel failed, response 403'; the code was 000. The PC has 4 cores and 15 GB RAM. Model evals run only on the GitHub runner.

<!-- librarian {"since":"2026-12-04","evidence":["ddec2ac7:L571 agent","ddec2ac7:L572 tool"],"by":["claude-code"]} -->

## F-tools-30 Job logs via gh api; ci_summary.py --run does not print the audit lines
`python3 .github/scripts/ci_summary.py --run 47296620287` lists failed steps and test names but not the AUDIT, AUDIT-DT-CLIPPED or HOME- lines. Those are in the full job log: gh api repos/Nubi305/Amika-Watch/actions/jobs/144917786400/logs > <file> (unverified) (7684 lines), then grep -a. Job ids come from gh api "repos/Nubi305/Amika-Watch/actions/runs/<run>/jobs?per_page=100" --jq '.jobs[] | "\(.id) \(.name) \(.conclusion)"' (unverified). This worked where the artifact zip download did not (see F-tools-29).

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L523 tool","01e77706:L533 agent","01e77706:L534 tool","01e77706:L541 agent","01e77706:L542 agent","01e77706:L546 agent"],"by":["claude-code"]} -->

## F-tools-32 Monitor tool needs description and timeout_ms; load its schema first
A Monitor call without description failed: "The required parameter `description` is missing". The schema was not loaded, so the call was rejected. Fix: call ToolSearch with query select:Monitor first, then call Monitor with description and timeout_ms (the required fields) and command or ws.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L680 tool","2e57cfcb:L686 agent","2e57cfcb:L687 tool"],"missed":["2026-12-05 known_failure"],"by":["claude-code"]} -->

## F-tools-34 A lead merge can renumber this session's decision ids; check with show
The lead merged af21b7b (1e23a4de) and filed this session's D-226 (Our Story card style) and D-227 (Home clipped-text audit prints) as D-229 and D-230. F-ci-74 kept its id. After a lead merge, check each id with `node .context-librarian/cli.mjs show` before citing it.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L973 tool"],"by":["claude-code"]} -->

## F-tools-35 screens_from_log.py turns a job log's screenshots into files
python3 -I .github/scripts/screens_from_log.py <job log> <out dir> (unverified) writes one .jpg per SCREENSHOT-BEGIN/SCREENSHOT-END block and prints the count: 66 screenshots from run 47352586384 and 70 from run 47329011475. Files are named screens-ios_<name>_0_<uuid>.jpg; the full-resolution Home screenshot is screens-ios_fullres-home-ax5-homeinput_0_<uuid>.jpg.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L1034 agent","01e77706:L1038 tool","01e77706:L1079 agent"],"by":["claude-code"]} -->

## F-tools-36 git fetch with a short commit id fails; use the full hash from git log
`git fetch -q origin 12aa76fe 1e23a4de` failed with `fatal: couldn't find remote ref 12aa76fe`, and `git diff --stat 12aa76fe 1e23a4de` failed with `fatal: bad revision '1e23a4de'`. What worked: `git fetch -q origin claude/epic-brown-wgr4lg`, then `git log --format=%H origin/claude/epic-brown-wgr4lg | grep ^12aa76f` to get the full hash.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L1072 agent","01e77706:L1075 agent","01e77706:L1076 tool"],"by":["claude-code"]} -->

## F-tools-37 A git push can print a 'repository moved' notice and fail the next rev-parse; confirm the remote head with ls-remote
git push -u origin claude/v15-honest-week (unverified) printed `remote: This repository moved. Please use the new location:` with https://github.com/Nubi305/Amika-Watch.git, and the chained command exited 128. The push had landed: `git ls-remote origin claude/v15-honest-week` showed a31d346. `git rev-parse --short HEAD origin/claude/v15-honest-week` failed with `fatal: Needed a single revision`. Use ls-remote to confirm a push.

<!-- librarian {"since":"2026-12-04","evidence":["a5fab8da:L1707 tool","a5fab8da:L1709 agent","a5fab8da:L1710 tool","a5fab8da:L1712 agent","a5fab8da:L1713 tool"],"by":["claude-code"]} -->

## F-tools-38 sync refuses to read STATE.md when many open tasks vanish at once
After restoring memory/STATE.md from commit 9327779, `node .context-librarian/cli.mjs sync` printed: `Warning: memory/STATE.md had 38 of its 54 open tasks gone at once, so it was not read in: the notes kept the state as it was (no task dropped) and wrote the file again whole.` It offered `sync --allow-deletions`, which would remove 38 task lines; that was not used. What worked: a short Python script put the Done (recent) lines back under the heading, then sync imported them as hand edits and the Done lines stayed.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L1530 agent","01e77706:L1531 tool","01e77706:L1541 agent","01e77706:L1542 tool"],"by":["claude-code"]} -->

## F-tools-40 A removal with a wildcard (`rm -rf *.zip */`) is refused by the safety check
Running `rm -rf *.zip */` to clear downloaded artifact zips and extracted folders was refused: "Dangerous rm operation detected: '*/'". Removals through a glob like `*/` are not run; name the exact files or leave the removal to the user.

<!-- librarian {"since":"2026-12-04","evidence":["3ac173c4:L70 tool"]} -->

## F-tools-41 A librarian save can file a second copy of an existing decision; retire it with retire_note
`node .context-librarian/cli.mjs save --kind decision` filed D-257 as a second copy of D-255 (the same day_care decision), taken from the session summary. Retire the copy with `mcp__context-librarian__retire_note` (load it first with ToolSearch `select:mcp__context-librarian__retire_note`); it archives the note to ARCHIVE.md. Check the decisions file for an existing title before saving a decision.

<!-- librarian {"since":"2026-12-05","evidence":["3ac173c4:L1245 agent","3ac173c4:L1250 tool","3ac173c4:L1263 agent","3ac173c4:L1268 tool"],"by":["claude-code"]} -->

## F-tools-43 character report log carries per-reply lines; read them with the `lines` subcommand
testkit/evals/amika_evals/character/__main__.py `lines` prints one REPLY JSON per reply of a merged report (run, id, turn, score, broke, tokens, fired flags, user, raw, spoken). The character report job's log carries these lines, so per-reply scores can be read from the job log (gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs (unverified)) when the run's files cannot be fetched. Used on crisis run 47448473085. The report log also has # her brain: <model> (unverified) and ### <model> against the first model, <variant>, seed <n> (unverified) sections with a `| overall |` row.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L443 agent","f42112dc:L446 agent","f42112dc:L447 tool","f42112dc:L453 agent"],"by":["claude-code"]} -->

## F-tools-44 Account weekly usage limit reached 2026-12-02; resets Dec 5 01:00 UTC
Reached about 17:40 UTC on 2026-12-02. Six sessions failed mid-work and three reviewers died. The lead alone kept merging (heart, design, pairing, installer, lab) until the reset.

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tools-45 Cancelling stale queued CI runs is refused by the permission check
Tried: cancelling stale queued CI runs on the repo. The permission check refused it, so the cancellation was left to the user. Worked: nothing; the user must cancel the stale queued runs themselves.

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tools-46 Artifact zip download of a GitHub Actions run is refused by the agent proxy
gh api repos/nubi305/amika-watch/actions/artifacts/<id>/zip > a.zip (unverified) for run 47448429000 failed: `Forbidden (agent proxy: no rule or network setting allows this host)` for productionresultssa9.blob.core.windows.net (HTTP 403 from the egress proxy). The artifact list itself (gh api .../runs/<id>/artifacts (unverified)) works. Use the job logs already saved in the scratchpad (for example fm-145443807085.log) to read run results.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L863 tool"],"missed":["2026-12-05 known_failure","2026-12-05 known_failure","2026-12-05 known_failure"]} -->

## F-tools-47 A foreground wait longer than 600 s is moved to the background
A Bash call with until grep -qE "^exit [0-9]+" ...; do sleep 15; done (unverified) and a timeout of 1500000 ms did not finish in 600 s. The tool said: "Command did not complete within its 600s timeout and was moved to the background (ID: bgfd6c0ov)." Use a Monitor or a background run and wait for the notice.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L1855 agent","f42112dc:L1856 tool"],"missed":["2026-12-17 known_failure","2026-12-13 known_failure","2026-12-12 known_failure","2026-12-12 known_failure","2026-12-05 known_failure"],"by":["claude-code"]} -->

## F-tools-48 A foreground wait killed with exit 137 when the container restarted; a background wait survived
A foreground Bash `until` loop waiting for an intel-mac run (timeout 600000 ms) returned `Bash error: Exit code 137` (L2094). The container restarted (L2117). The run had kept going, and a background `until` wait (run_in_background, timeout 7200000 ms) read its result when it completed. Cause of the 137 not stated. For waits of several minutes, use a background wait and read its output file.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L2094 tool","f42112dc:L2116 tool","f42112dc:L2117 agent"],"by":["claude-code"]} -->

## F-tools-49 SendMessage to the lead is refused: use mcp__claude-code-remote__send_message
SendMessage({"to":"@parent",...}) failed with: `to must be a bare teammate name — there is only one team per session`. The error text says to message that session with mcp__claude-code-remote__send_message and the session_id instead.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L712 agent","722d2df1:L713 tool"],"by":["claude-code"]} -->

## F-tools-50 A foreground until-loop wait with a 600000 ms timeout is moved to the background
Bash until grep -q "^exit" <task output file>; do sleep 15; done (unverified) with timeout 600000 did not finish in 600 s. The tool said: "Command did not complete within its 600s timeout and was moved to the background (ID: bdezaveb3)." Use a background wait (run_in_background) and read its output file, as F-tools-47 says.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L2178 agent","f42112dc:L2179 tool"],"missed":["2026-12-21 known_failure","2026-12-21 known_failure","2026-12-21 known_failure","2026-12-20 known_failure","2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tools-51 GitHub API for ggml-org/llama.cpp is refused; git and public downloads work
`gh api repos/ggml-org/llama.cpp/releases/latest` returned `GitHub access to this repository is not enabled for this session` (HTTP 403). Tags can still be read with `git ls-remote --tags https://github.com/ggml-org/llama.cpp`, the release zip downloads with curl (HTTP 200), and git clone --depth 1 --branch b13004 (unverified) works. ollama.com and registry.ollama.ai returned 000 (unreachable); huggingface.co returned 200.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L60 agent","fa7f166a:L61 tool","fa7f166a:L64 agent","fa7f166a:L65 tool","fa7f166a:L67 agent","fa7f166a:L71 tool","fa7f166a:L105 agent"],"by":["claude-code"]} -->

## F-tools-52 GitHub is unreachable from this session
`gh api repos/ggml-org/llama.cpp/releases/latest` answered: "GitHub access to this repository is not enabled for this session". curl to https://github.com/ggml-org/llama.cpp/releases/latest and https://api.github.com/repos/ggml-org/llama.cpp/releases/latest both returned 403. So llama.cpp release assets and digests cannot be fetched from this session.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L375 tool","8072da25:L379 tool"],"by":["claude-code"]} -->

## F-tools-53 Hugging Face rate-limits some repos from this container; GitHub API reaches only the Amika repo
Hugging Face API answered 'We had to rate limit your IP ... make sure you pass a HF_TOKEN' for google/gemma-3-4b-it-qat-q4_0-gguf and bartowski/google_gemma-3-4b-it-GGUF; ggml-org and unsloth repos answered. `curl -sI` on a resolve URL returned the X-Linked-Etag and size. `gh api repos/ggml-org/llama.cpp/releases/tags/b13004` returned 403 'GitHub access to this repository is not enabled for this session'. gh api repos/nubi305/amika-watch/... (unverified) works. `git ls-remote --tags https://github.com/ggml-org/llama.cpp` works for tag and commit checks.

<!-- librarian {"since":"2026-12-05","evidence":["5426e97a:L62 tool","5426e97a:L286 tool","5426e97a:L289 tool","5426e97a:L400 tool","5426e97a:L408 agent"],"by":["claude-code"]} -->

## F-tools-54 Decoding the token file from a job log: shell pipeline fails; Python with the BEGIN sha works
Decoding the Ollama token file with awk to strip the log's prefix, then `base64 -d | gunzip`, failed with `base64: invalid input` and `gzip: stdin: unexpected end of file`, because each log line carries a timestamp field before the text. A python3 -I script that splits each line at its first space, takes the text between the OLLAMA-TOKENS-BEGIN and OLLAMA-TOKENS-END markers, and checks the BEGIN sha256 decoded the file correctly.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1432 agent","fa7f166a:L1436 tool","fa7f166a:L1440 agent","fa7f166a:L1441 tool"],"by":["claude-code"]} -->

## F-tools-55 A swift test --filter "Pocket" in AmikaCore/ returned /bin/bash: line 1: swift: command not found
A `swift test --filter "Pocket"` in AmikaCore/ returned `/bin/bash: line 1: swift: command not found`. Use `export PATH=/opt/swift/usr/bin:$PATH` first, as the existing note says.

<!-- librarian {"since":"2026-12-05","evidence":["58cc6f4e:L1055 agent","58cc6f4e:L1056 tool"],"missed":["2026-12-19 known_failure","2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tools-56 Foreground until-loop with a 600000 ms timeout is moved to the background again
A foreground until grep -q "rc=" <task output file>; do sleep 30; done; cat <file> (unverified) with timeout 600000 was moved to the background each time (IDs by3vbjvyw, baruwko95, bh54chvhc). The tool said: "Command did not complete within its 600s timeout and was moved to the background". Use run_in_background for the wait, as F-tools-50 says.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"],"by":["claude-code"]} -->

## F-tools-57 Note save: the first attempt with --reason after the title did not save; the retry with --reason before the title saved
node .context-librarian/cli.mjs save --kind decision --topic phone --title ... "body" (unverified) with --reason placed after the title did not save the note (reply was usage text). Retrying with --reason "..." (unverified) before `--title` saved the decision.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L1616 agent","722d2df1:L1620 agent","722d2df1:L1621 agent","722d2df1:L1622 tool"]} -->

## F-tools-58 A foreground until-wait with a 600 s timeout is moved to the background again (repeat of F-tools-50)
Waiting for a check_all output with a foreground until grep -q '^exit=' <output file>; do sleep 20; done (unverified) and timeout 600000 was moved to the background: "Command did not complete within its 600s timeout and was moved to the background (ID: bw54sxnny)." The same happened at L1872. Read the output file or wait for the notice instead of a foreground wait.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L1705 agent","8072da25:L1706 tool","8072da25:L1871 agent","8072da25:L1872 tool"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1432 agent","fa7f166a:L1436 tool","fa7f166a:L1440 agent","fa7f166a:L1441 tool"]} -->

## F-tools-60 A check's exit code read through a pipe is tail's, not the check's
Reading a check's output with cat <output file> | tail -5 (unverified) printed `[exited with code 0]` even though the check's log said `FAILED: AmikaCore swift test` (run bx7grjcak, 1706 tests in 281 suites, 2 issues). The 0 is tail's exit code. Read the result line (`FAILED:` or `ALL PASSED`) from the output file, or grep the log, before counting the run as passed.

<!-- librarian {"since":"2026-12-05","evidence":["58cc6f4e:L1325 agent","58cc6f4e:L1326 tool"],"by":["claude-code"]} -->

## F-tools-2100 Notes tool stopped filing notes over its weekly budget
The context-librarian notes tool stopped filing new notes on 2026-12-06 because its weekly spending budget was exceeded; it asks to run context-librarian doctor. Do not change the tool from this project (R-005); record its mistakes with its flag command.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L713 agent"],"by":["claude-code"]} -->

## F-tools-2101 Foreground until-loop wait with 600000 ms timeout moved to background again
A foreground until grep -q '^EXIT' ...; do sleep 10; done (unverified) with timeout 600000 did not finish in 600 s. The tool said: "Command did not complete within its 600s timeout and was moved to the background (ID: byt6153ix)." Use run_in_background for waits of several minutes and read its output file.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L2105 agent","89d01067:L2110 tool"],"by":["claude-code"]} -->

## F-tools-17700 A foreground until-wait with a 600000 ms timeout is moved to the background (again)
Bash until grep -q "^done" ...; do sleep 5; done with timeout 600000 returned: Command did not complete within its 600s timeout and was moved to the background. The same wait ran again at L4537. Use a background wait and read its output file.
Unsure (self-check): The timed-out wait with a 600000 ms timeout was an until-loop on "^exit=" (L4485, L4486), and the "^done" wait at L4425 used 400000 ms and completed, so the note misquotes which command was moved to the background. The transcript: "Command did not complete within its 600s timeout and was moved to the background." (L4485, L4486, L4425).

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L4485 agent","722d2df1:L4486 tool","722d2df1:L4537 agent","722d2df1:L4538 tool","722d2df1:L4425 agent"],"missed":["2026-12-12 known_failure"],"by":["claude-code"]} -->

## F-tools-17702 git worktree add fails when the path is registered but missing; prune first
git worktree add -q --detach <path> origin/claude/epic-brown-wgr4lg (unverified) failed with fatal: '<path>' is a missing but already registered worktree; use 'add -f' to override, or 'prune' or 'remove' to clear (unverified) (exit 128). What worked: `git worktree prune`, then the same add.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L8575 tool","722d2df1:L8577 agent"],"by":["claude-code"]} -->

## F-tools-17703 Auto-mode classifier refused a Bash heredoc that read the eval's sets
A Bash heredoc that wrote the route sets to the scratchpad (including the missed set) was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight]." A narrower version that read only the held-out and week sets was allowed.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L12006 tool","722d2df1:L12010 agent"],"by":["claude-code"]} -->

## F-tools-17704 send_message rejects a made-up session id
`mcp__claude-code-remote__send_message` with a placeholder session_id failed: "message not sent: session_id is not a valid session id, so sending with the same value will fail the same way. Use an id that starts wi...", and the error text names "@parent" as the way to reach the parent. The lead's id was found with mcp__claude-code-remote__list_sessions (mine:true): session_01E2Fzvjg9MPV57DYBrUApSA.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L14964 tool","722d2df1:L14966 tool","722d2df1:L14970 agent","722d2df1:L14977 agent"],"by":["claude-code"]} -->

## F-tools-1600 A Python heredoc whose text has a line EOF closes early and the rest runs as shell
Tried: a python3 heredoc marked <<'EOF' with an EOF line inside the script text. The heredoc ended at that line and the rest ran as shell, which failed with exit code 2, File "<stdin>", line 24 and a syntax error near unexpected token }. Worked: use a different delimiter (<<'PYEOF') or write the script to a file in the scratchpad.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2870 agent","5e21f526:L2875 tool","5e21f526:L2878 agent","5e21f526:L2883 agent"],"by":["claude-code"]} -->

## F-tools-1601 A run: line in a workflow with a colon and space must be a block scalar
Tried: testflight.yml line 141 had a run: line with grep -E "error:|..." build/archive.log | head -80 || true in plain form. yaml.safe_load failed with yaml.scanner.ScannerError: mapping values are not allowed here at line 141, column 37. Worked: run: | with the command on the next line (L3632); the YAML then loads.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3626 tool","5e21f526:L3630 tool","5e21f526:L3632 agent","5e21f526:L3633 tool"],"by":["claude-code"]} -->

## F-tools-1602 A foreground until-wait past 600 s is moved to the background (again)
Replaces F-tools-59.

A foreground until-wait past 600 s is moved to the background, again and in every session (F-tools-50, F-tools-58 and F-tools-59 record this). Use a background wait (run_in_background) and read its output file, as F-tools-47 says. Seen again: 'Command did not complete within its 600s timeout and was moved to the background'.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4251 tool","5e21f526:L4253 tool","5e21f526:L4473 tool","5e21f526:L4475 tool","5e21f526:L4499 tool","5e21f526:L4502 tool","5e21f526:L4910 tool"],"by":["claude-code"]} -->

## F-tools-1603 ai.google.dev is blocked from this session; GitHub API for llama.cpp contents is not enabled
Tried: curl -sS -m 30 -o gemma_terms.html https://ai.google.dev/gemma/terms; error: curl: (56) CONNECT tunnel failed, response 403. Also gh api repos/ggml-org/llama.cpp/contents/LICENSE returned {"message":"GitHub access to this repository is not enabled for this session..."}. What worked: curl to raw.githubusercontent.com for ggml-org/llama.cpp at b13004 and FluidInference/FluidAudio at v0.18.5. Gemma Terms of Use and Prohibited Use Policy are therefore not read; say so in notices.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4704 tool","5e21f526:L4706 tool","5e21f526:L4739 agent","5e21f526:L4740 tool"],"by":["claude-code"]} -->

## F-tools-1604 rm -rf on a command-substitution glob is denied by the safety check
Tried: an rm -rf on a $(ls ...) substitution was denied: 'Permission for this command was denied by a built-in Claude Code safety check'. What worked: list the paths with ls first, then rm -rf the literal paths printed (for example the debug folders under AmikaCore/.build/debug).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4261 tool","5e21f526:L4263 agent","5e21f526:L4270 agent"],"by":["claude-code"]} -->

## F-tools-1500 A pytest run in a plain git worktree with system python fails on aiohttp
Running `python3 -m pytest -q tests/test_brain_swift.py::test_turn_vectors_are_current` in a fresh worktree failed at collection with `ModuleNotFoundError: No module named 'aiohttp'` (tests/conftest.py imports aiohttp). Run amika-brain tests with the gate's own interpreter ($PY in check_all.sh) instead.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1121 tool"],"by":["claude-code"]} -->

## F-tools-1501 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-42.

sleep 400; tail -5 <task output file> (unverified) was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done (unverified), run_in_background: true), or read the output file with Read.
Unsure (self-check): The note's title and body say a chained sleep is blocked because it is longer than the Bash limit and cite a sleep 400 refusal, but the transcript shows the block was on sleep 240, which is shorter than the 600 s limit; the trigger is the chained sleep itself, not its length. The transcript: "Blocked: sleep 240 followed by: tail -5" (L5822).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L5822 tool"],"missed":["2026-12-12 known_failure"],"by":["claude-code"]} -->

## F-tools-1800 context-librarian notes filing is paused on the weekly budget
The notes tool reported: 'The project notes have stopped updating: filing is paused because the last 7 days cost $17.79 against a $0.28 weekly budget. Run context-librarian doctor to see why.' Notes written after that point are not filed until the budget allows it.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L686 agent"],"by":["claude-code"]} -->

## F-tools-1801 Two check_all runs at once on one log give an unreliable result
Starting a second check_all.sh while the first was still running wrote both to the same log; the result read exit=1 and was not trusted. Rerun alone to a fresh log. Read the log with grep -a: plain grep printed 'binary file matches' because the log has binary bytes.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2264 agent","3534add4:L2265 tool","3534add4:L2271 tool","3534add4:L2280 agent"],"by":["claude-code"]} -->

## F-tools-1802 A subagent's task output file is a link to its transcript; read the JSON from the transcript
Reading the stranger subagent's .output task file with python failed: Bash error: Exit code 1 'not found', then json.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0). The .output path is a symlink to a jsonl under /root/.claude/projects/. What worked: walk the subagent's jsonl and take the string that contains the json block.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2488 tool","3534add4:L2491 tool","3534add4:L2494 tool","3534add4:L2495 agent"],"by":["claude-code"]} -->

## F-tools-1803 A foreground check_all run with a 590 s timeout wrapper is killed at exit=124; run it in the background
A foreground check_all.sh run wrapped in a 590 s timeout printed test counts of about 575, 2228 and 405 tests and then ended with exit=124, with no ALL PASSED line. Run it in the background with output to a log, and poll the log for the exit= line. The background rerun ended with ALL PASSED and exit=0, with 2789 Swift tests passed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7205 agent","3534add4:L7206 tool","3534add4:L7210 agent","3534add4:L7223 tool"],"by":["claude-code"]} -->

## F-tools-1804 amika-brain pytest needs the bridge venv
Running `python -m pytest` in amika-brain/ with the system python3 fails: `ModuleNotFoundError: No module named 'aiohttp'` (from tests/conftest.py line 15). Run `source ../amika-watch-bridge/.venv/bin/activate` first; then `python tools/record_turns.py` and pytest work.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7600 agent","3534add4:L7604 agent"],"by":["claude-code"]} -->

## F-tools-1805 memory vectors check reports out of date after recall changes
`python3 tools/memory_vectors.py --check` (from the repo root) printed `memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors`. `python tools/deed_vectors.py --check` (in amika-brain/) printed that deed_care.json is current. Run the memory script and commit the vectors before a push.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7637 agent","3534add4:L7642 tool"],"by":["claude-code"]} -->

## F-tools-1900 check_all.sh runs past 600 s; a timeout 600 wrapper kills it with exit=124
Running `timeout 600 bash .github/scripts/check_all.sh` in the background ended with exit=124 at the 600 s cap, after passing every stage it reached. Run it without that wrapper, in the background, with a long timeout; read its output file afterwards.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L2294 agent","1636f301:L2359 agent","1636f301:L2360 tool","1636f301:L2364 agent"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tools-1901 Editing files while check_all runs invalidates its result
A check_all started at L4990 kept running while the deed_care.py and Swift port files were edited. At L5483 it was at 85% on a mixed tree, so it was stopped (TaskStop on bk7ce0hf2, L5493) and must be rerun on the final tree. Do not edit files while check_all runs.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L4990 agent","1636f301:L5483 tool","1636f301:L5485 agent","1636f301:L5493 tool"],"by":["claude-code"]} -->

## F-tools-1902 Editing deed_care.py while check_all ran made its result unusable
During the merge check_all (ca_merge) the agent edited amika_brain/deed_care.py, reasoning that the Swift stage reads only Swift sources. The run was stopped with pkill (L6525) and restarted later. Do not edit files until check_all has finished; a Python edit during the run invalidates it.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L6489 agent","1636f301:L6490 agent","1636f301:L6500 agent","1636f301:L6525 agent"],"by":["claude-code"]} -->

## F-tools-1903 A chained sleep longer than the Bash limit is blocked (again)
In this session sleep 100; grep -E ... <task output file> (unverified) was refused: "Blocked: sleep 100 followed by:". Use a background wait with an until-loop, or a timeout-bound until-loop as in timeout 580 bash -c "until grep -qE ... ; do sleep 5; done" (unverified), with timeout 600000, which worked.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L7011 agent","1636f301:L7012 tool","1636f301:L7013 agent"],"by":["claude-code"]} -->

## F-tools-1904 From amika-brain/, git archive HEAD amika-brain piped to tar fails; use git -C ..
Extracting a HEAD copy with git archive HEAD amika-brain | tar -x -C ... (unverified) run from amika-brain/ failed with 'tar: This does not look like a tar archive'. git -C .. archive HEAD amika-brain | tar -x -C ... (unverified) worked and gave a usable HEAD copy for the parity check.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L7871 agent","1636f301:L7876 tool"],"by":["claude-code"]} -->

## F-tools-1905 git merge refuses while memory/ has uncommitted changes
Merging the lead's branch with memory/ files modified failed: "Please commit your changes or stash them before you merge." with "Aborting" and "Merge with strategy ort failed." Committing memory/ first (notes commit) let the merge of e57f47fa go through cleanly.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L8053 tool","1636f301:L8056 agent"],"missed":["2026-12-12 known_failure"],"by":["claude-code"]} -->

## F-tools-1906 Full amika-brain pytest takes about 170 s
Full amika-brain pytest run from amika-brain/ with /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python -m pytest -q tests/ -p no:cacheprovider: 2096 passed, 1 skipped, 1 xfailed, 1 warning in 168.20s. Run it in the background and read its output file.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L8048 tool"],"by":["claude-code"]} -->

## F-tools-1907 context-librarian checkpoint needs a summary argument
A call to mcp__context-librarian__checkpoint with no arguments failed: "Input validation error: Invalid arguments for tool checkpoint: summary: Invalid input: expected string, received undefined". What worked: passing a summary string (it is required, 1 to 20000 characters).

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L8409 agent","1636f301:L8411 tool","1636f301:L8415 agent"],"by":["claude-code"]} -->

## F-tools-2400 git revert refuses to run while memory/ notes are uncommitted
Finding: 'git revert -m 1 --no-edit 739da20' failed with 'Please commit your changes or stash them before you merge.' 'Aborting' 'fatal: revert failed' because memory/.records.jsonl was modified. Fix: commit the memory/ notes first, then run the revert.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L726 tool","8bf8fdb8:L728 agent","8bf8fdb8:L801 tool","8bf8fdb8:L804 agent"],"by":["claude-code"]} -->

## F-tools-2401 screens_from_log.py finds no screenshots in a raw gh run log; cut the job's lines first
Running `python3 .github/scripts/screens_from_log.py` on the raw gh run view --log (unverified) output of run 47768291697 printed "0 screenshots". Each line carries the job prefix (apple, then UNKNOWN STEP, then a timestamp). Cutting the apple lines to their text (grep "^apple" then cut -f3- then sed to drop the timestamp) and running the script on that file printed "3 screenshots".

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2047 tool","8bf8fdb8:L2081 agent","8bf8fdb8:L2082 tool"],"by":["claude-code"]} -->

## F-tools-1806 A chained sleep is blocked even at 60 s
Running sleep 60; ls -la ... (unverified) in one Bash call was blocked with the error 'Blocked: sleep 60 followed by: ls -la ... To wait for a condition, use Monitor with an until-loop'. Use Monitor with an until-loop, or run_in_background, to wait for a background output file.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8240 tool"],"by":["claude-code"]} -->

## F-tools-1908 Python heredoc edit of amika-brain files fails when the anchor text has escaped quotes
A Python heredoc s.index(...) (unverified)/`assert s.count(old)==1` edit of `amika_brain/honesty.py` failed with `ValueError: substring not found`, and a later edit returned "[This command modified 1 file you've previously read: amika_brain/honesty.py. Call Read before editing.]". What worked: replace the block by line range with sed (after `grep -n` for the line numbers), or write the new block to a file and splice it in.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L9449 tool","1636f301:L9453 agent","1636f301:L9455 tool","1636f301:L9469 agent","1636f301:L9512 tool"],"by":["claude-code"]} -->

## F-tools-1909 Installing llama-cpp-python or the project's Linux llama.cpp build through Bash was refused by the auto-mode check
Installing llama-cpp-python through Bash was refused by the auto-mode check. Tried: pip install llama-cpp-python (unverified) into a scratch venv (`llvenv`, CMAKE_ARGS=-DGGML_NATIVE=ON), run in the background via Bash. Error: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight]." The same refusal came for `bash tools/mind/build_llama_linux.sh` (project's pinned Linux llama.cpp build, TAG=b13004) (L10471). Worked instead: the pinned GGUF downloads through `tools/gguf_model.py fetch` (huggingface.co reachable, sha256 checked). Running the model needs the user's permission.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L10394 agent","1636f301:L10395 tool","1636f301:L10396 tool","1636f301:L10471 tool"],"by":["claude-code"]} -->

## F-tools-1910 ollama.com is not reachable from this session
Checked with curl: https://ollama.com/install.sh returned 000 and https://github.com/ollama/ollama/releases/latest returned 403; the agent-proxy reported ollama.com:443 connect_rejected, HTTP 403. huggingface.co returned 200 for the pinned gemma-3-4b-it Q4_K_M file. So Ollama cannot be installed here; the GGUF route through a llama.cpp runtime is the only local option, and it needs a permitted install.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L10389 tool"],"by":["claude-code"]} -->

## F-tools-1911 Re-dump a JSON fixture with the original formatting to keep the git diff small
honesty.json was first rewritten by json.dumps with default settings: the git diff was 4812 lines (3092 insertions, 1720 deletions). Re-dumping with json.dumps(d, indent=2, ensure_ascii=False) + "\n" (unverified) (the format the file already used) gave 1374 lines changed (1373 insertions, 1 deletion). Use that format for fixture edits.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L12084 tool","1636f301:L12088 tool","1636f301:L12092 agent","1636f301:L12093 tool"],"by":["claude-code"]} -->

## F-tools-1912 Git index error when building a tree from a branch with uncommitted memory/ changes
Tried: git read-tree 2140168a into a temporary index after git add memory, then git rm -r -q --cached memory. It failed with: error: the following files have staged content different from both the file and the HEAD, listing memory/ files (use -f to force removal).
Worked: git write-tree --prefix=memory/ to get the memory tree, then in the temporary index git rm -r -q -f --cached memory, git read-tree --prefix=memory/ with that tree, and git write-tree for the commit tree.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13221 tool","1636f301:L13225 agent","1636f301:L13226 tool"],"by":["claude-code"]} -->

## F-tools-1913 context-librarian save takes --kind, not --type
node .context-librarian/cli.mjs save --type ... (unverified) fails with `unknown flag --type for save`. Use `--kind rule|decision|finding` (see `node .context-librarian/cli.mjs save --help`).

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13674 tool","1636f301:L13675 tool","1636f301:L13678 agent"],"by":["claude-code"]} -->

## F-tools-97201 A foreground until-wait with a 590000 or 600000 ms timeout is moved to the background (repeat)
Bash until-loops that wait for a check file with timeout 590000 or 600000 were moved to the background: 'Command did not complete within its 600s timeout and was moved to the background'. Use a background wait (run_in_background) and read its output file, as F-tools-17700 and F-tools-50 say.

<!-- librarian {"since":"2026-12-13","evidence":["01e77706:L6736 tool","01e77706:L6758 tool","01e77706:L6904 tool","01e77706:L6988 tool"],"missed":["2026-12-21 known_failure","2026-12-20 known_failure","2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tools-97202 context-librarian stopped saving notes over its weekly budget
context-librarian has not saved notes since 09:48 UTC because it is over its weekly cost budget. Running `context-librarian doctor` shows why. Until it is resolved, notes can only be committed by hand (memory/ files).

<!-- librarian {"since":"2026-12-13","evidence":["01e77706:L7012 agent"],"by":["claude-code"]} -->

## F-tools-48000 Bash heredoc edits to amika-brain files can be denied by the auto-mode check
Running a Python heredoc through Bash to edit amika_brain/hardware.py, amika_brain/config.py and amika_brain/onnx_voice.py was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." No file was changed. A Bash heredoc edit to amika-brain/amika_brain/ollama.py was refused the same way (L3762). The Edit tool made the edits to amika-brain/amika_brain/ollama.py and AmikaCore/Sources/AmikaCore/MemoryLearnCall.swift without refusal (L4443 to L4453). Later Bash heredoc edits to amika-brain/amika_brain/ollama.py went through (L5235, L5236), so the auto-mode check can refuse a Bash edit at one point and allow similar ones later.
Corrected 2026-12-12 by the self-check (L5235, L5236); it said: "Replaces F-tools-33. Running a Python heredoc through Bash to edit amika_brain/hardware.py, amika_brain/config.py and amika_brain/onnx_voice.py was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Re…"

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L3761 agent","8072da25:L3762 tool","8072da25:L4443 agent","8072da25:L4452 agent","8072da25:L5235 agent","8072da25:L5236 tool"],"by":["claude-code"]} -->

## F-tools-48001 Librarian sync repeats a branch's merged decisions under new ids
After the merge of the lead's 3da3deaa into claude/v15-phone-eval, decisions.md had D-368 to D-377 twice (conflict resolved as the union). Each sync then wrote another copy of the same 14 decisions into memory/branches/claude-v15-phone-eval.md under new ids: D-40300 to D-40313, then D-40328 to D-40341, then D-40342 to D-40355. Four copies at L3894; 84 entries, six copies, at L3937. Flagged under R-005, not changed; the lead should keep one copy when renumbering.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L3894 agent","8072da25:L3895 agent","8072da25:L3937 agent"],"by":["claude-code"]} -->

## F-tools-48002 Run artifact zips cannot be downloaded from this session; job logs can
`gh api repos/nubi305/amika-watch/actions/artifacts/16650453576/zip` failed with 'Forbidden (agent proxy: no rule or network setting allows this host)' for productionresultssa19.blob.core.windows.net (HTTP 403). Job logs work: gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs (unverified). The week log has one WEEK-REPLY JSON line per turn with raw, spoken, spliced and invented flags, so use the job log instead of the artifact.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L14038 agent","8072da25:L14041 agent","8072da25:L14042 tool","8072da25:L14048 agent","8072da25:L14053 tool"],"by":["claude-code"]} -->

## F-tools-2600 check_all's AmikaCore step keeps only the last three lines of a failing swift test
When AmikaCore's swift test aborts, the gate log keeps only the last three lines (Exited with unexpected signal code 6 and FAILED: AmikaCore swift test), so the crashing test is not named. Find it by running the full swift test with its output saved to a file and reading the backtrace (the crash was in HandsLedger.add, via RouteMirrorTests).
Unsure (self-check): The note says the crash was in HandsLedger.add via RouteMirrorTests, but that was a first reading; the backtrace shown (L611) has UploadFormatTests and ReviewFindingsInTheLab frames, and the later clean rebuild passing points to a stale incremental build (L663), which the transcript never proves was The transcript: "The crash is mine: `HandsLedger.add` (my new fired-keeping code), hit from `RouteMirrorTests`." (L614, L663).

<!-- librarian {"since":"2026-12-12","evidence":["1417de36:L564 agent","1417de36:L566 tool","1417de36:L570 agent","1417de36:L610 agent","1417de36:L616 tool","1417de36:L614 agent","1417de36:L663 agent"],"by":["claude-code"]} -->

## F-tools-2601 screens_from_log.py decodes the screenshots in a job log
python3 .github/scripts/screens_from_log.py <log> <outdir> (unverified) writes the screenshots found in a job log (5 for Compile 49053342535). Called with no arguments it raises IndexError; it needs both the log and the output directory.

<!-- librarian {"since":"2026-12-13","evidence":["1417de36:L2130 agent","1417de36:L2131 tool"],"by":["claude-code"]} -->

## F-tools-2500 Meaning vectors: recovered bge-small finds 75/80 same-fact rows on a stranger's set (words 40/80)
phone-meaning round 1 (2026-12-12). On `amika-watch-bridge/tests/data/meaning_set2.json` (blind writer, 40 groups, 1,050 unrelated rows, never tuned on), same-fact rows in the nearest 8 / 12 of 80: words 40/43, base bge-small mean-pooled 75/77, the screen file as it is (adapter merged) 53/56, recovered (screen file + meaning factors) 75/77. Factors file `meaning-factors-3ad3fbaa-fp16.bin`: 2,669,440 bytes, sha256 `377cdf72e25745b5…` (pinned in `MeaningEncoder.swift`). Swift against Python on the real files: lowest cosine 0.99999976 on 222 made-up texts. Swift on Linux, release, one thread: 51 ms a row, 2,000 rows in 103.7 s; the encoder adds 5.5 MB. Floor table: `docs/MEANING.md`. iPhone: not measured.
Why: The judge's numbers for phone-meaning; the lead picks the floor from docs/MEANING.md.

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-tools-2501 Meaning set 3 (stranger's, no-shared-word class): recovered 68/80 in the nearest 8, the same as base
`amika-watch-bridge/tests/data/meaning_set3.json` was written blind by a subagent on 2026-12-12. It has 40 groups: 12 `no_shared_word` and 4 for each other class, plus 1,050 unrelated rows, 759 of them diary lines built from templates. Nothing was tuned on it.

`tools/meaning_probe.py --set tests/data/meaning_set3.json --classes-12 --floors` gives, in the nearest 8 / nearest 12:
- words: 39 / 41
- base: 68 / 72
- merged: 45 / 48
- recovered: 68 / 72

For `no_shared_word` (24 rows), words find 0 and recovered finds 15. Recovered finds 53 of the 56 rows in the other classes.

That is below the 72/80 bar on this set. On set 2 (the judge's set) recovered is 75. Set 3 is reported, never tuned on.

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-tools-2505 Monitor timeout_ms is capped at 3600000
A Monitor call with timeout_ms 7200000 was refused: "timeout_ms must be ≤ 3600000" (InputValidationError). Worked: a Bash call with timeout 7200000 and run_in_background true, which ran and reported its output file.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L2741 tool","119471bb:L2743 agent","119471bb:L2744 tool"],"by":["claude-code"]} -->

## F-tools-2506 column is not installed on this Linux PC
`column` is not installed on this Linux PC: `/bin/bash: line 1: column: command not found`. Format sorted timing tables with awk instead.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L2982 tool","119471bb:L2985 agent"],"by":["claude-code"]} -->

## F-tools-23600 Pause a background training job while a check runs
Pause the training process with `kill -STOP` so the check has the CPU, and resume with `kill -CONT` (found with pgrep -f on train_crisis_screen.py, piped to xargs).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4838 agent","169e526f:L5200 agent"],"by":["claude-code"]} -->

## F-tools-23601 A machine restart stops background training
The sandbox machine restarted (uptime 57 minutes at L5413) and the training run c2 was gone (ps showed no train_crisis_screen process). The scratchpad files survived that restart and the run was restarted from scratch. Scratchpad files do not always survive: after a later container restart the real phone crisis file in the scratchpad was gone (L10469) and had to be rebuilt with the export tool (see the phone finding on phone-meaning's files).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5409 agent","169e526f:L5413 agent","169e526f:L10469 agent"],"by":["claude-code"]} -->

## F-tools-23602 check_all.sh runs past the Bash tool's 600 s timeout; it moves to the background
Replaces F-tools-31.

Running .github/scripts/check_all.sh > <log> 2>&1; echo EXIT $? (unverified) in the foreground hit the 600000 ms Bash timeout; the tool moved it to background task blysg3acv and said not to start a second copy. Read its output file with Read, or wait for the notice, rather than starting another run. Also: a foreground run wrapped as `timeout 590` or `timeout 595` ended with exit 124 and was cut off (L9141, L9363). A run started in the background with nohup and polled from its log in a loop under 600 s finished (L9366, L9368).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9141 agent","169e526f:L9143 tool","169e526f:L9363 agent","169e526f:L9364 tool","169e526f:L9366 agent","169e526f:L9368 agent"],"by":["claude-code"]} -->

## F-tools-23603 context-librarian cli save has no --type flag; use the save_note tool
node .context-librarian/cli.mjs save --type finding ... (unverified) failed with unknown flag --type for save; see \ (unverified)node .context-librarian/cli.mjs save --help\``. What worked: the context-librarian save_note tool with kind, topic, title and body.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10215 tool","169e526f:L10225 tool"],"by":["claude-code"]} -->

## F-tools-1914 Python heredoc string replace fails silently on a mismatch
A Python heredoc that replaced a regex line in amika_brain/honesty.py failed with `AssertionError: so`, because the old text did not match. Writing the edit as a script file (tune.py) and running it worked.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13920 agent","1636f301:L13921 tool","1636f301:L13929 agent"],"by":["claude-code"]} -->

## F-tools-1915 Re-dumping honesty.json with indent=1 rewrote the whole file; indent=2 keeps the diff to the changed rows
Tried: json.dump(d, ..., indent=1) after changing the backstop 'said' values in AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json. Result: git diff --stat showed '2147 insertions(+), 2147 deletions(-)' because the original formatting differs. Worked: json.dumps(d, ensure_ascii=False, indent=2) plus a trailing newline gave '19 insertions(+), 19 deletions(-)'.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L14110 tool","1636f301:L14121 tool","1636f301:L14126 tool"],"by":["claude-code"]} -->

## F-tools-1916 Bash heredoc edits to amika-brain files can be denied by the auto-mode check
Replaces F-tools-33.

Running a Python heredoc through Bash to edit amika_brain/hardware.py, amika_brain/config.py and amika_brain/onnx_voice.py was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." No file was changed. The user must allow Bash edits, or the edit must be made another way.

&lt;!-- librarian {"since":"2026-12-04","evidence":["fc50b39d:L1024 tool"],"by":["claude-code"]} -->
Unsure (self-check): The note says the user must allow Bash edits to amika-brain files, but later Bash heredoc edits to amika_brain/deed_care.py ran and changed the file, so the refusal was specific to hardware.py, config.py and onnx_voice.py rather than a rule for all Bash edits. The transcript: "cat > /tmp/claude-0/s/628008581067/scratchpad/r56t/shapes.py <<'PYEOF'
p='amika_brain/deed_care.py'" (L14454, L14600).
Unsure (self-check): The note says the user must allow Bash edits to amika-brain files, but Bash heredoc Python edits to amika_brain/honesty.py and amika_brain/deed_care.py ran and changed those files, so the refusal does not show a rule covering all such edits. The transcript: "p='amika_brain/honesty.py'; s=open(p).read()" (L14947, L14958, L15211).

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L14454 agent","1636f301:L14600 agent","1636f301:L14947 agent","1636f301:L14958 tool","1636f301:L15211 agent"],"by":["claude-code"]} -->

## F-tools-63900 The auto-mode classifier refuses memory.py edits even after the user approved them
A Bash Python heredoc editing amika-brain/amika_brain/memory.py was denied: 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight].' The user's 'Yes to all' (D-88727) was relayed through the lead and did not satisfy it. Work on the file is held until the user allows edits to it in this session's permission settings or approves the prompt. The agent stopped and reported rather than trying another route.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1218 tool","2b5c70e6:L1228 agent","2b5c70e6:L1503 agent"],"by":["claude-code"]} -->

## F-tools-17707 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other……

<!-- librarian {"since":"2026-12-13","updated":"2026-12-05","evidence":["722d2df1:L20949 agent","722d2df1:L20950 tool","ca86516d:L26286 agent","ca86516d:L26292 tool","ca86516d:L28306 agent","ca86516d:L28307 tool"],"by":["claude-code"]} -->

## F-tools-23604 check_all.sh hides a failing Swift suite's name
check_all.sh's Swift step keeps output in a mktemp file and removes it after tail -3, so a failing suite's name is lost. The lead is adding a print of the last 40 lines and the crashed thread on failure.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12861 agent","169e526f:L12905 tool"],"by":["claude-code"]} -->

## F-tools-2000 Apple support pages cannot be fetched from this container; WebSearch with an allowed domain works
A web-fetch agent asked to read support.apple.com/en-us/105093 and support.apple.com/en-us/guide/watch/apda1bf1a95b/watchos could not read either page: the container's allowed network domains do not include them. WebSearch with allowed_domains set to support.apple.com returned results with quoted Apple wording, which is what the device script used. Say in any doc that the page was not opened.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2554 subagent","3258b9fc:L2542 tool","3258b9fc:L2598 tool","3258b9fc:L3010 tool"],"by":["claude-code"]} -->

## F-tools-2001 git merge refuses while memory/.records.jsonl has local changes
Running git merge with a modified memory/.records.jsonl stopped with: error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl. Please commit your changes or stash them before you merge. Fix that worked: commit memory/ first (git add memory && git commit), then merge.

<!-- librarian {"since":"2026-12-12","evidence":["3258b9fc:L2671 tool","3258b9fc:L2673 agent"],"by":["claude-code"]} -->

## F-tools-2300 Lead branch fetch: origin/claude/epic-brown-wgr4lg is not in the local refs until fetched
check_all's output showed: fatal: bad revision 'origin/claude/epic-brown-wgr4lg'. Worked: git fetch -q origin claude/epic-brown-wgr4lg, then git merge --no-edit FETCH_HEAD. The merge was refused until memory/.records.jsonl was committed, because it was modified.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L1081 tool","4bb13d23:L1109 agent","4bb13d23:L1113 tool","4bb13d23:L1115 agent"],"missed":["2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-tools-2301 git merge is refused while memory/.records.jsonl is modified; commit memory/ first
Running `git merge --no-edit 0803f6c3` on claude/v15-memory-see failed with 'error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl' (and 'Aborting'), because the notes file was modified. What worked: commit memory/ first (git add memory/, then commit with [skip ci]); the merge then completed with no conflicts.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3921 tool","4bb13d23:L3925 tool","4bb13d23:L3928 agent","4bb13d23:L3929 tool"],"by":["claude-code"]} -->

## F-tools-2302 Subagent result file: the assistant text is not where the code looked; walking the JSON finds the stores
Reading a helper's output file (tasks/<id>.output) by taking the last assistant text that starts with '[' gave `TypeError: the JSON object must be str, bytes or bytearray, not NoneType`: no text matched. Walking every JSON string in the file for one that starts with `[{"id":1` recovered the 20 stores (print(len(found)) (unverified) gave 20). Use that method for helper outputs of this shape.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4001 agent","4bb13d23:L4002 tool","4bb13d23:L4007 agent","4bb13d23:L4008 tool"],"by":["claude-code"]} -->

## F-tools-2303 A Bash call that chains sleep 60 with other commands is refused
Refused: 'Blocked: sleep 60 followed by: cat ... ps aux ...'. Use a background until-loop (run_in_background: true) or Read the output file, as F-tools-42 says.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4775 tool"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-tools-2304 Agent launched with the placeholder prompt $(cat) got that literal text, not the file
Tried: an Agent call with prompt "$(cat)" meant to read the writer prompt from a file. The subagent received the literal placeholder, so it had nothing to write. Worked: TaskStop on the subagent (a8ab51daff7c2a860), then the prompt text was read from /tmp/claude-0/s/401074821031/scratchpad/stranger_prompt.txt and passed as the Agent call's own prompt text (agent a13f82859e4949b23).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5842 agent","4bb13d23:L5846 agent","4bb13d23:L5852 tool","4bb13d23:L5863 agent"],"by":["claude-code"]} -->

## F-tools-2305 context-librarian checkpoint needs a summary string
Calling `mcp__context-librarian__checkpoint` with no arguments failed with: Input validation error: Invalid arguments for tool checkpoint: summary: Invalid input: expected string, received undefined. Calling it again with a `summary` string (and next_steps) worked.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7430 tool","4bb13d23:L7432 agent"],"by":["claude-code"]} -->

## F-tools-2306 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Replaces F-tools-61.

Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' A later single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] ran fine (pushed fbf6e0e2) and started compile.yml as Compile 49053438121.
Corrected 2026-12-13 by the self-check (L7460, L7461); it said: "Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted…"

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7460 agent","4bb13d23:L7461 tool"],"by":["claude-code"]} -->

## F-tools-2309 git stash and git checkout of older commits to compare test results were refused by the auto-mode classifier
Tried: a Bash command that ran git stash, then swift test on older commits (95cbac8d, 05e41f4c) after git checkout -q <sha> -- Sources, to see whether a test failed before the edits. Error: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." The agent's reading: it would overwrite uncommitted work. Later, git -C .. checkout -q 99335f9a -- AmikaCore/Sources ran without refusal to time older code, and the tree was restored with git checkout HEAD afterwards, so the refusal is not a blanket block on checking out older Sources. Debugging in place on the working tree also works.
Corrected 2026-12-06 by the self-check (L37015, L37062); it said: "Tried: a Bash command that ran git stash, then swift test on older commits (95cbac8d, 05e41f4c) after git checkout -q <sha> -- Sources, to see whether a test failed before the edits. Error: "Permission for this action was denied by the Cla…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-06","evidence":["4bb13d23:L9138 tool","4bb13d23:L9141 agent","ca86516d:L37015 agent","ca86516d:L37062 agent"],"by":["claude-code"]} -->

## F-tools-2200 check_all.sh run overlapping edits fails on files half-written at the time
A background `bash .github/scripts/check_all.sh` run (task b50719r1z) was started, and edits were made to AmikaCore and testkit while it ran. Its swift test step compiled half-changed tests and its evals pytest step failed on test_every_entry_point_puts_the_eval_in_utc_first. Rerunning test_utc.py alone passed 6 of 6 and test_brains passed 15, so the failure was from the overlap. Run check_all on a tree nobody edits.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L954 agent","e16b16d4:L959 tool","e16b16d4:L961 tool","e16b16d4:L963 agent"],"by":["claude-code"]} -->

## F-tools-2201 Python testkit tests need the bridge venv, not the system python3
python3 -m pytest testkit/evals/tests/test_brains.py (unverified) fails at collection with `ModuleNotFoundError: No module named 'aiohttp'`. Use `amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider testkit/evals/tests/test_brains.py`, which gives 15 passed.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L730 tool","e16b16d4:L735 agent","e16b16d4:L736 tool"],"missed":["2026-12-12 known_failure"],"by":["claude-code"]} -->

## F-tools-2202 A foreground until-wait past 600 s is moved to the background (again)
A foreground until grep -q "^rc=" ...; do sleep 10; done (unverified) with timeout 600000 was moved to the background: "Command did not complete within its 600s timeout and was moved to the background". Use run_in_background for the wait and read its output file, as F-tools-50 says.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L2661 agent","e16b16d4:L2662 tool"],"missed":["2026-12-18 known_failure","2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tools-2203 Saving a decision note through mcp__context-librarian__save_note can be refused by the auto-mode check
A call to mcp__context-librarian__save_note (kind decision, the lead's ruling on the held-out file) was refused with: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight]." The agent did not retry by another route; it reported the ruling in its reply and told the user the note could be saved if the save_note permission is allowed.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L5791 tool","e16b16d4:L5798 agent"],"by":["claude-code"]} -->

## F-tools-62 context-librarian save drops --reason and flags shared-word duplicates
Tried: `save --kind decision --reason TEXT` on 2026-12-02. The reason text was silently dropped, and the saved decision then reported that it lacks a 'Why'. Separately, `save --kind rule` reported unrelated rules as near-duplicates because they share words such as 'tests' and 'push'. Both were recorded with `flag --kind wrong_note`. Worked: add the Why line by hand in memory/decisions.md, then run `sync`.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L134 agent","ca86516d:L368 agent","ca86516d:L369 tool","ca86516d:L500 agent"],"by":["claude-code"]} -->

## F-tools-63 git push through this proxy prints a 'fatal' line but still pushes
A push to origin printed `fatal: expected 'acknowledgments', received 'packfile'` and `warning: push negotiation failed; proceeding anyway with push`. The push itself succeeded. Verify with `git ls-remote origin` rather than trusting the error line; the retry loop with grep -v on that warning worked.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L112 tool","ca86516d:L383 agent","ca86516d:L384 tool"],"by":["claude-code"]} -->

## F-tools-64 Librarian save drops --reason
`save --kind decision --reason TEXT` saved the entry without its Why line three times (D-016, D-018, D-019 as the assistant recorded them). The Why line had to be added by hand in memory/decisions.md, then `sync` run. Flagged with the flag command.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L4587 agent","ca86516d:L4588 agent","ca86516d:L5202 tool","ca86516d:L5207 agent","ca86516d:L5211 tool"],"by":["claude-code"]} -->

## F-tools-65 The Agent tool accepts only sonnet, opus, haiku or fable for model; create_session takes the full id
Calling the Agent tool with model "claude-fable-5-2" fails: InputValidationError, "Invalid option: expected one of \"sonnet\"|\"opus\"|\"haiku\"|\"fable\"". Worked: model "fable" on Agent. For mcp__claude-code-remote__create_session the model "claude-fable-5-2" was accepted.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L6774 tool","ca86516d:L6779 agent","ca86516d:L6543 agent"],"by":["claude-code"]} -->

## F-tools-66 Proxy blocks the OpenAmika Mac install hosts (403)
In the sandbox, download.pytorch.org, ollama.com and registry.ollama.ai return 403 from the agent proxy, so the "--cpu on a Mac" path and Ollama model sizes could not be checked. Hugging Face (MekaHime/MekaHime_Amika voice weights) was reachable. Study result is in docs/OPENAMIKA_ON_MAC.md; not measured on a Mac.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L6930 subagent","ca86516d:L6944 agent"],"by":["claude-code"]} -->

## F-tools-67 Finding ids are allocated per branch, so two branches can save different findings under one id
Two branches saved different findings as F-ci-07 (lead: 'A macOS job cut off by its own time limit keeps no log'; claude/v15-phone-brain: 'The apple job is skipped on claude/** pushes'). When the branches merged, memory/.records.jsonl kept one record and the other finding was lost; the sync after the merge did not report the collision. Check for duplicate ids after each merge of notes.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L11517 agent"],"by":["claude-code"]} -->

## F-tools-68 The notes tool rewrote user rule R-001 in a merge; its words were restored by hand
After merging phone-brain (9a4428e5), the notes tool rewrote rule R-001 from the user's words 'No paid models, only free models.' to 'Free models only (model choice overridden by opus)', which weakens it. The lead restored the user's words and flagged the rewrite. Check rule text against the user's own words after each notes merge.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L11817 tool","ca86516d:L11834 agent","ca86516d:L11845 agent","ca86516d:L11846 tool"],"by":["claude-code"]} -->

## F-tools-69 Fable usage limit stopped ten workers for about 3.5 hours unnoticed
The Fable usage limit was reached 2026-12-02 about 23:12 UTC and resets Dec 5 01:00 UTC. Ten workers stopped mid-task and nobody noticed until the user asked. Work they had already pushed was safe. Workers continued on Opus. A notes entry F-tools-09 was saved by the notes tool in memory/findings/tools.md.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L12310 tool","ca86516d:L12312 agent"],"by":["claude-code"]} -->

## F-tools-70 A notes sync after a merge can retire a finding whose id collides with an unrelated decision
After merging claude/v15-motion, the notes sync archived F-ci-12 as merged into D-039. D-039 is an unrelated decision (Bridge Ollama options) and was itself archived, so the point was lost. F-ci-12 was restored by hand into memory/findings/ci.md and flagged with node .context-librarian/cli.mjs flag. The presence-c merge also renumbered colliding ids (its D-027, D-045 and D-046 became D-070, D-071 and D-072). After each merge, check the notes for retired or renumbered ids (F-ci-12, F-merge-01 and F-merge-02, R-001) before pushing.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L13284 tool","ca86516d:L13299 agent","ca86516d:L13305 agent","ca86516d:L13727 agent"],"by":["claude-code"]} -->

## F-tools-71 The auto-mode classifier refused installing shellcheck-py 0.9.0.6 locally, so CI's lint is the only check of shell scrip
Tried: `pip install -q "shellcheck-py==0.9.0.6"` to lint locally with the same shellcheck version as CI's Ubuntu image. Error: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight]." Worked instead: wait for CI's bridge job, which runs test_setup_mac_sh.py::test_shellcheck_clean, before dispatching macOS CI on a branch that changed a shell script.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L15118 agent","ca86516d:L15119 tool","ca86516d:L15122 agent"],"by":["claude-code"]} -->

## F-tools-72 The auto-mode classifier refused cancelling a CI run with gh api
Tried: `gh api -X POST repos/nubi305/amika-watch/actions/runs/47123461781/cancel` to free a macOS runner from a run bound to fail. Error: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." Worked instead: the lead ruled to leave the run to finish; its failing job was then read with ci_summary.py.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L15041 agent","ca86516d:L15042 tool","ca86516d:L15044 agent","ca86516d:L15060 agent"],"by":["claude-code"]} -->

## F-tools-73 A worker branch's notes file can hold two entries under one id after a git union merge
After merging claude/v15-look-her, the agent picked a notes entry by id and took the wrong one; sync then imported 10 duplicates of existing entries. Fixed by hand edits that keep the new ids. The librarian could refuse or warn on duplicate ids in a rendered notes file at sync.

<!-- librarian {"since":"2026-12-03","evidence":["ca86516d:L16669 agent","ca86516d:L16606 agent","ca86516d:L16611 tool"],"by":["claude-code"]} -->

## F-tools-74 context-librarian sync archives an entry when a merge checkout of memory/ is read as a deletion
When a merge was resolved by running git checkout HEAD on memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md, memory/INDEX.md, memory/rules.md and memory/findings/, the next sync read the checkout as a hand deletion and archived F-tools-27 (memory/ARCHIVE.md). Sync warned that 4 of the 174 entries of memory/decisions.md were gone at once and protected only that file.
Fix: put the entry back in memory/findings/tools.md and sync again. Stage memory/ before committing a merge, so the notes commit holds what was intended.

<!-- librarian {"since":"2026-12-04","evidence":["ca86516d:L20299 agent","ca86516d:L20300 tool","ca86516d:L20312 agent","ca86516d:L20316 agent","ca86516d:L20317 agent","ca86516d:L20318 tool","ca86516d:L20327 agent"],"by":["claude-code"]} -->

## F-tools-75 A fresh git worktree makes the librarian log every entry as a hand edit
In a fresh git worktree (librarian.db missing), `sync` rebuilt the db from the markdown, then treated every entry as a hand edit and wrote task events into memory/.records.jsonl: T-007..T-011 reopened, T-004..T-006 moved to held, about 2,800 changed lines, none of them real changes. Rebuilding the db from the markdown should not log task events or count as edits. Flagged to the librarian.

<!-- librarian {"since":"2026-12-04","evidence":["ca86516d:L22026 agent","ca86516d:L22027 tool","ca86516d:L22063 tool","ca86516d:L22070 agent"],"by":["claude-code"]} -->

## F-tools-76 Bridge scorer needs the Bridge venv: system python3 lacks httpx
Running python3 tools/score_heldout.py (unverified) from amika-watch-bridge/ fails with `ModuleNotFoundError: No module named 'httpx'` (raised from amika-watch-bridge/bridge/crisis.py). Run `.venv/bin/python tools/score_heldout.py` from amika-watch-bridge/ instead; it prints the card and false-card counts.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L23633 tool","ca86516d:L23643 tool","ca86516d:L23645 agent","ca86516d:L23646 tool"],"by":["claude-code"]} -->

## F-tools-2205 Two-dot diff against the lead's branch shows lines that are not this branch's
A two-dot `git diff` against origin/claude/epic-brown-wgr4lg listed lines that were not this branch's own, so the first pronoun check was wrong. Diff against the merge base instead (90dcb22e2717b0ced841f2c6adbb9b8d64bfedab for HEAD); that also covers uncommitted edits.

<!-- librarian {"since":"2026-12-15","evidence":["e16b16d4:L7539 agent","e16b16d4:L7540 agent","e16b16d4:L7541 tool"],"by":["claude-code"]} -->

## F-tools-77 developer.apple.com documentation JSON can be read with curl
Apple's developer documentation can be read with curl from https://developer.apple.com/tutorials/data/documentation/<path>.json. AlarmKit's declarations were read this way (alarmkit/alarmmanager/alarmconfiguration and alarmkit/alarmpresentation/alert). Apple support pages are a different case (F-tools-2000).

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L24903 agent","ca86516d:L24909 agent","ca86516d:L24926 tool"],"by":["claude-code"]} -->

## F-tools-78 Research helpers in this environment cannot reach several hosts
Blocked for the research helpers: docs.github.com, browser.geekbench.com, firebase.google.com, docs.pytorch.org, dev.to, arxiv.org, moonshine-voice.readthedocs.io, repos.ecosyste.ms. Use other sources for those topics.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L24264 subagent","ca86516d:L24297 subagent","ca86516d:L24316 subagent"],"by":["claude-code"]} -->

## F-tools-26800 A foreground until-wait with a 600000 ms timeout is moved to the background again
Foreground until grep -q ... ; do sleep 15; done (unverified) waits with timeout 600000 were moved to the background: 'Command did not complete within its 600s timeout and was moved to the background'. Use a background wait (run_in_background) and read its output file, as F-tools-50 says.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L995 tool","812182fb:L1097 tool","812182fb:L1319 tool","812182fb:L1328 tool"],"by":["claude-code"]} -->

## F-tools-26802 context-librarian notes stopped filing: over its weekly budget
The notes tool stopped saving notes because it is over its weekly budget, so project notes fell behind the work from about L1866. Run context-librarian doctor to see why.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L1866 agent","812182fb:L2294 agent"],"by":["claude-code"]} -->

## F-tools-26803 Python heredoc with nested escaped strings fails with SyntaxError
A python3 heredoc (python3 - <<'EOF') that held nested escaped triple-quoted strings failed with 'SyntaxError: invalid syntax'. Writing the script to a file in the scratchpad with the Write tool and running it with python3 worked.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3723 tool","812182fb:L3730 agent","812182fb:L3732 agent"],"by":["claude-code"]} -->

## F-tools-26805 memory/REPORT.md add/add merge conflict on the lead's merge
Merging origin/claude/epic-brown-wgr4lg into claude/v15-phone-hands gave `CONFLICT (add/add): Merge conflict in memory/REPORT.md`. Resolved by taking the lead's copy (git checkout --theirs), since the notes tool regenerates REPORT.md. Merge commit 89c0c0ad.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10492 tool","812182fb:L10497 agent","812182fb:L10502 tool"],"by":["claude-code"]} -->

## F-tools-79 context-librarian stopped filing notes after its $15 weekly budget was passed
`context-librarian doctor` reported a cost warning: $17.79 in the last 7 days over 1350 calls, against a $15 weekly budget. Filing stopped after 14:26 UTC on 2026-12-05. The tool's settings are not changed by the agent (R-005); the user decides whether to raise the budget.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L32066 tool","ca86516d:L32069 agent","ca86516d:L32705 agent"],"by":["claude-code"]} -->

## F-tools-80 The notes tool's sync --allow-deletions applied deletions it had been holding, archiving D-188..D-191
Running `node .context-librarian/cli.mjs sync --allow-deletions` after removing a duplicate note also applied deletions held for decisions.md and STATE.md, archiving D-188..D-191 (D-188 is the no-third-party-crash-SDK rule). Fix: git checkout HEAD -- memory/decisions.md memory/STATE.md, remove the four entries from memory/ARCHIVE.md, then `sync` again; all four are active again. How to apply: read what sync would remove before using --allow-deletions.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L33503 agent","ca86516d:L33504 tool","ca86516d:L33508 agent","ca86516d:L33528 agent","ca86516d:L33529 tool"],"by":["claude-code"]} -->

## F-tools-81 git rev-parse --short takes one revision; two revisions fail
`git rev-parse --short HEAD origin/claude/epic-brown-wgr4lg` failed with exit 128 and "fatal: Needed a single revision". Use git log --oneline -1 on each ref instead.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L40506 agent","ca86516d:L40512 tool"],"by":["claude-code"]} -->

## F-tools-82 A background Swift release run of the crisis sets was killed at 10 minutes
A background swift test -c release run over the four crisis blind sets printed [killed] after the background limit of 10 minutes, before any set ran. Rerun with a one-hour timeout (3600000 ms) and the sets all finished. Use a long timeout for release builds of the Swift tests.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L43329 tool","ca86516d:L43340 agent","ca86516d:L43341 agent","ca86516d:L43496 tool"],"by":["claude-code"]} -->

## F-tools-83 faketime needs --exclude-monotonic for a shifted-clock test run
`faketime -f "+60d" swift test --skip-build` (from AmikaCore/, PATH=/opt/swift/usr/bin:$PATH) stuck at `[0/1] Planning build` with no output. `faketime --exclude-monotonic -f "+60d" swift test --skip-build` ran the suite: about 2,783 tests printed as passed before it was stopped; `staleStagedFilesAreDiscardedAndFreshOnesKept` (ArtPackTests.swift:262) failed on the tool's own file-time faking.

<!-- librarian {"since":"2026-12-12","evidence":["ca86516d:L51070 agent","ca86516d:L51073 tool","ca86516d:L51088 tool","ca86516d:L51125 tool","ca86516d:L51136 tool"],"by":["claude-code"]} -->

## F-tools-84 context-librarian brief's waiting list is a week behind after the 0.2.0+ef00e06530 update
After the update to 0.2.0+ef00e06530 (2026-12-13), `doctor` reported the last librarian run as 2026-12-05 14:13, with no librarian jobs and 0 model calls in the last 7 days. `brief` still lists 'Waiting on' items from 2-3 December that were settled long ago (T-032, T-063, T-030, T-026, T-087). Notes saved by hand are current. Flagged to the tool as wrong_note.

<!-- librarian {"since":"2026-12-13","evidence":["ca86516d:L55613 agent","ca86516d:L55614 tool","ca86516d:L55628 agent","ca86516d:L55684 agent","ca86516d:L55685 tool"],"by":["claude-code"]} -->

## F-tools-85 Notes merged from a worker branch can add a rule that duplicates an existing one
R-23600 (a restatement of the lead's test-wait rule, from crisis-reach's branch) duplicates R-48000 (from phone-eval's branch). The content was right; the duplicate is the problem. Flagged with the notes tool and removed. Check a worker's new rule against the existing rules before filing it.

<!-- librarian {"since":"2026-12-13","evidence":["ca86516d:L58771 tool","ca86516d:L58780 agent"],"by":["claude-code"]} -->

## F-tools-86 A session started above the project folder gets no context-librarian hooks; attach fixes it
A session started in /home/user, not the project folder, got no hooks: `node .context-librarian/cli.mjs brief` printed 'no hook of this project has run for this Claude Code session (ca86516d, 326 h old), so it gets no brief, no recall beside a message and no focus'. `attach` ties the session to /home/user/Amika-Watch, with its hooks in /home/user/.claude/settings.json; `detach` undoes it. In a fresh container, run attach again.

<!-- librarian {"since":"2026-12-15","evidence":["ca86516d:L61833 tool","ca86516d:L62237 agent","ca86516d:L62243 tool"],"by":["claude-code"]} -->

## F-tools-2700 `swift test --filter "Alive body"` runs no tests; filter by the type name
Tried: `swift test --filter "Alive body"` (the suite's display name with a space). Result: `Test run with 0 tests in 0 suites passed after 0.001 seconds.` Worked: `swift test --filter AliveBodyTests` (type name) ran the suite.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L217 tool","f14b39fe:L226 tool"],"by":["claude-code"]} -->

## F-tools-2701 Messages to other sessions are refused from a cloud session attached to an owner's computer
Tried: mcp__claude-code-remote__send_message to tell the lead session the alive-body Step 1 result. Error: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... this one may not." Nothing was sent. Worked instead: the result went into the commit subject and into the final reply to the person, who can forward it.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L568 tool","f14b39fe:L578 agent"],"missed":["2026-12-18 known_failure","2026-12-18 known_failure","2026-12-17 known_failure","2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tools-23605 git rev-parse on two origin refs failed with exit 128 after a fetch
Tried: `git fetch -q origin claude/v15-crisis-reach claude/epic-brown-wgr4lg` then `git rev-parse --short origin/claude/v15-crisis-reach origin/claude/epic-brown-wgr4lg`. Error: `fatal: Needed a single revision` (Bash exit code 128). Worked: `git ls-remote origin claude/v15-crisis-reach claude/epic-brown-wgr4lg` returned both heads.

<!-- librarian {"since":"2026-12-15","evidence":["169e526f:L13136 tool","169e526f:L13141 agent","169e526f:L13142 tool"],"by":["claude-code"]} -->

## F-tools-23606 send_message to the lead is refused from a cloud session
Tried: mcp__claude-code-remote__send_message to session @parent with the crisis-reach report. Error: `non-retryable (elevated_session_untrusted_device)`: a message from a cloud session into one that has or had one of its owner's computers attached is allowed only for a session that may reach its owner's other sessions. Nothing was sent. Worked instead: wrote the report to /tmp/claude-0/s/578307323653/scratchpad/to_lead_carry.md and asked the user to forward it.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14690 tool","169e526f:L14695 agent","169e526f:L14702 agent"],"by":["claude-code"]} -->

## F-tools-2702 Art Python tests run with the bridge venv
Run the art renderer tests with `amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider art/test_bodyrig.py` from the repo root (result: 15 passed in 2.55s).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1800 tool","f14b39fe:L1794 agent"],"by":["claude-code"]} -->

## F-tools-2703 A merge of the lead branch is refused while memory/.records.jsonl has local changes
Tried: `git merge --no-edit origin/claude/epic-brown-wgr4lg` on the worker branch. Error: "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting. Merge with strategy ort failed." Worked: commit the memory/ folder first (git add memory && git commit -m "Notes: alive-body [skip ci]" (unverified)), then run the merge; it completed cleanly.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3210 tool","f14b39fe:L3215 agent","f14b39fe:L3216 tool"],"by":["claude-code"]} -->

## F-tools-3200 A foreground Bash call over 600 s is moved to the background
A Bash call that runs past 600 s is moved to the background and keeps running (`b0k0csczj`, output under the session's tasks folder). It reports: 'the maximum for a foreground command'. Do not start a second copy while it runs; read its output file.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L822 tool"],"missed":["2026-12-21 known_failure","2026-12-21 known_failure","2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tools-3201 update_note takes only id, title and body
Calling update_note with a `reason` key was refused: Input validation error: Unrecognized key: "reason". Only id, title and body are accepted. The update result for F-general-97201 also reported the id F-general-3200 (changed true, version 1), so check the entry after an update.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L2032 agent","4d16afd1:L2048 tool","4d16afd1:L2057 tool"],"by":["claude-code"]} -->

## F-tools-28900 handoff refuses a branch that is checked out in this session
Tried: `node .context-librarian/cli.mjs handoff claude/v15-errands --task docs/briefs/errands.md` from the checkout of claude/v15-errands. Output: "`claude/v15-errands` is the branch checked out here: a handoff is for the branch another session will work on. Make the worker's branch, then hand that one over." Worked: read docs/briefs/errands.md directly with cat.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L31 agent","4cb2a130:L32 tool","4cb2a130:L45 agent"],"by":["claude-code"]} -->

## F-tools-28901 A cloud session's send to the lead is refused
Tried: mcp__claude-code-remote__send_message to the lead session from a cloud session. Error: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... is allowed only for a session that may reach its owner's other sessions". Nothing was sent. A send to the soul worker's session was delivered. Worked: nothing automatic; the plan text was written for the user to paste from a trusted device.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L92 agent","4cb2a130:L93 tool","4cb2a130:L94 agent","4cb2a130:L96 tool","4cb2a130:L109 agent","4cb2a130:L362 agent"],"by":["claude-code"]} -->

## F-tools-2900 Bridge tests need the bridge venv; system python3 lacks fastapi
Running `python -m pytest` from amika-watch-bridge/ with the system interpreter fails at conftest import: ImportError while loading conftest ... ModuleNotFoundError: No module named 'fastapi' (unverified). Use amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider ... (unverified), which ran 129 passed on the hands suites.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1143 tool","610063b1:L1151 agent"],"by":["claude-code"]} -->

## F-tools-2901 Messages from a worker session to the lead's session are refused from a cloud session
send_message to the lead's session failed first with a pending approval that was closed: "an approval request was still unanswered when the message that follows arrived and was closed", then with "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... Nothing was sent." The owner can send it from the Claude app on a trusted device. Use WrapUp to hand the report to the user and put the report text in the final message.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1375 tool","610063b1:L1628 tool","610063b1:L1632 agent"],"by":["claude-code"]} -->

## F-tools-75400 handoff refuses a branch checked out in the worker's own folder
Running `node .context-librarian/cli.mjs handoff claude/v15-soul --task docs/briefs/soul.md` from the soul worker's checkout printed: "`claude/v15-soul` is the branch checked out here: a handoff is for the branch another session will work on. Make the worker's branch, then hand that one over." Worked instead: read docs/briefs/soul.md and run `brief --topic` by hand.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L32 tool","7cf8833f:L39 agent"],"by":["claude-code"]} -->

## F-tools-75401 Cross-session messages from a cloud session to the lead are refused
mcp__claude-code-remote__send_message from the soul session to the lead session failed with: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers". The message did not arrive. The soul worker went on building and reported in its own session.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L147 tool","7cf8833f:L151 agent"],"missed":["2026-12-19 known_failure","2026-12-18 known_failure","2026-12-17 known_failure","2026-12-16 known_failure"],"by":["claude-code"]} -->

## F-tools-3000 Cloud session cannot send messages to the lead's session
A send_message from the web-eyes cloud session to the lead's session is refused: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... is allowed only for a session that may reach its owner's other sessions, and this one may not." Nothing is sent. The owner must send it from the Claude app on a trusted device. Seen twice (L1455 and L1864).

<!-- librarian {"since":"2026-12-18","evidence":["f1e513cd:L1455 tool","f1e513cd:L1864 tool"],"missed":["2026-12-21 known_failure","2026-12-21 known_failure","2026-12-21 known_failure","2026-12-21 known_failure","2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-tools-3001 Background Bash tasks are stopped after 30 minutes
A background Bash task is stopped after 30 minutes by default: "If it is still running after 30m in the background, it will be stopped". The first full gate run was stopped this way at about 30 minutes (L1757). The gate needs a timeout of 7200000 ms when run with run_in_background; the rerun with that timeout finished with EXIT 0 (L1803 to L1826).

<!-- librarian {"since":"2026-12-18","evidence":["f1e513cd:L1757 agent","f1e513cd:L1803 agent","f1e513cd:L1826 tool"],"by":["claude-code"]} -->

## F-tools-2704 Retiring a note: the retire CLI is refused; the retire_note tool works; hand-deleting lines does not stick
Tried: node .context-librarian/cli.mjs retire D-2718 --reason "..." (unverified), refused with output: "doesn't take is refused; "--" ends the flags." Tried: deleting the note's lines from memory/branches/claude-v15-alive-body.md, then `node .context-librarian/cli.mjs sync --allow-deletions`; D-2718 was still in the file (grep count 1). Worked: mcp__context-librarian__retire_note with id and reason returned "Retired 2026-12-19" and wrote ARCHIVE.md.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L4846 tool","f14b39fe:L4861 tool","f14b39fe:L4872 agent","f14b39fe:L4920 tool"],"by":["claude-code"]} -->

## F-tools-2705 A sleep chained with tail ran in this session, against the blocked-sleep notes
sleep 60; tail -5 <task output file> (unverified) returned its output (L6857), and sleep 590; tail -3 <file> (unverified) with a 600000 ms timeout ran three times and returned output (L6892, L6896, L6901). The blocked-sleep findings (F-tools-2503, F-tools-2504) say such chains are refused, so the refusal may depend on the call's timeout or on the sleep's length; not confirmed.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6857 agent","f14b39fe:L6892 agent","f14b39fe:L6896 agent","f14b39fe:L6901 agent"],"by":["claude-code"]} -->

## F-tools-2800 New AGENT.md tools must also go in the Bridge's agent_gate.py DEFAULTS
A new AGENT.md tool added to the Python and Swift tables fails `amika-watch-bridge/tests/test_agent_gate.py` (`test_the_bridges_reader_gives_what_both_brains_give`, `test_the_bridges_enforced_tools_are_the_brains`) until it is also in `DEFAULTS` in `amika-watch-bridge/bridge/agent_gate.py`. Seen with shortcuts.run, health.read, contacts.read; fixed by adding them there as ASK.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L528 agent","5a4b1d65:L542 agent","5a4b1d65:L546 agent","5a4b1d65:L556 tool"],"by":["claude-code"]} -->

## F-tools-2801 Python policy tests need the gate's venvs; bare python3 lacks aiohttp and fastapi
`python3 -m pytest -q tests/test_soul.py` in amika-brain/ failed with `ModuleNotFoundError: No module named 'aiohttp'`; the bridge's agent tests failed with `from fastapi.testclient import TestClient` / `ModuleNotFoundError: No module named 'fastapi'`. The .github/scripts tests (test_appstore_check.py, test_check_guards.py) and `python3 tools/soul_fixtures.py --check` do run outside the venvs (164 passed in 127.05s for the script tests). Let the gate cover the venv suites.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L1155 tool"],"missed":["2026-12-18 known_failure"],"by":["claude-code"]} -->

## F-tools-2802 check_all.sh took about 30 minutes in a background run
The full gate was run in the background with a 7200000 ms timeout and read in 10-minute sleeps. It finished with exit 0 after about 30 minutes: AmikaCore swift test 3649 tests in 660 suites (1 known issue), Bridge pytest 4304 passed, amika-brain 4511 passed.

<!-- librarian {"since":"2026-12-19","evidence":["5a4b1d65:L4232 agent","5a4b1d65:L4240 agent","5a4b1d65:L4245 tool","5a4b1d65:L4262 tool"],"by":["claude-code"]} -->

## F-tools-41700 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

A chained sleep usually runs: sleep 598; gh api ... (unverified) (timeout 600000) and sleep 60; tail ... (unverified) ran normally in this session (L2380, L2794, L2799). A foreground call past 120 s is moved to the background (F-tools-26804). Earlier sessions recorded refusals: `sleep 400; tail -5 <task output file>` and sleep 240 followed by tail -2 (unverified) were blocked ('Blocked: sleep 240 followed by: tail -2'). Whether the block depends on the sleep length or on the command after it is not settled. Background until-loops (run_in_background: true) and Read of the output file always work.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L2116 agent","81242ab8:L2380 agent","81242ab8:L2794 agent","81242ab8:L2799 agent"],"by":["claude-code"]} -->

## F-tools-41701 git filter-branch over origin..HEAD also rewrote a lead commit that was already merged; exclude it with ^<sha>
Rewording 'gate pending' subjects with git filter-branch --msg-filter (unverified) over `origin/claude/v15-alive-phone..HEAD` also rewrote the lead's merged commit 26b92e056 (its signature dropped; `git merge-base --is-ancestor 26b92e05623eccc1074b11d18d86f1353e5d7e95 HEAD` then failed). The fix that worked: git reset --hard (unverified) to the lead's sha 6ac09b0a0, then filter-branch with the lead's sha excluded (`-- origin/claude/v15-alive-phone..HEAD ^26b92e05623eccc1074b11d18d86f1353e5d7e95`); the lead commit kept its sha. Check with merge-base --is-ancestor before any push. Note that the reset dropped the local notes commit 98a3f7dc6 and it had to be cherry-picked back.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L2701 agent","81242ab8:L2711 agent","81242ab8:L2717 agent","81242ab8:L2728 agent","81242ab8:L2729 tool","81242ab8:L2734 agent"],"by":["claude-code"]} -->

## F-tools-41703 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

A Bash call with no timeout parameter is moved to the background after 120 s ("Command did not complete within its 120s timeout and was moved to the background (ID: ...)"). A call that sets timeout 600000 can run up to 600 s before it is moved. Either way, read the output file with Read or wait for the notice; do not start a second copy while it runs.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L3527 tool","81242ab8:L3690 tool","81242ab8:L3790 tool","81242ab8:L3785 agent"],"by":["claude-code"]} -->

## F-tools-56400 context-librarian save refuses identifiers that are not in the session transcript
`node .context-librarian/cli.mjs save` returned 'Not saved: `diedInFront || hasReducedLevel` isn't in this session's transcript or the project's files, so it may be mistyped.' Running the same command again with the identifiers verified saves the note with them marked (unverified). Quote only identifiers you have read in the session.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2782 agent","b6165ddf:L2786 tool","b6165ddf:L2789 agent"],"by":["claude-code"]} -->

## F-tools-56401 Known failure: swift not on PATH in the AmikaCore build
Tried: `swift build --build-tests` in AmikaCore/ without the PATH export. Error: `/bin/bash: line 1: swift: command not found`. Worked: `export PATH=/opt/swift/usr/bin:$PATH` first (see F-build-65).

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L2349 agent","b6165ddf:L2350 tool","b6165ddf:L2357 agent"],"by":["claude-code"]} -->

## F-tools-56402 The notes tool reports that F-mind-32 (MindBench on the iOS simulator) is also F-mind-80401 in…
The notes tool reports that F-mind-32 (MindBench on the iOS simulator) is also F-mind-80401 in memory/branches/claude-v15-phone-mind.md: 'This id was given to more than one note'. Check which note an F-mind-32 citation means before using it.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3435 tool"],"by":["claude-code"]} -->

## F-tools-40000 A heredoc replacement writing r"/\x01/<name" into crashwatch.py
Tried: a heredoc replacement writing r"/\x01/<name>" into crash_watch.py. The file then held a raw 0x01 byte in the regex group, and the test output was wrong. Worked: write r"/\\1/<name>" and check with grep -nP '[\x01-\x08]' on the files before running tests.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L966 agent","cd54363b:L971 tool","cd54363b:L974 agent"],"by":["claude-code"]} -->

## F-tools-33600 A reviewer agent can be resumed by SendMessage to its agent id
SendMessage to the finished Fable reviewer's agent id (ad309a46de59faea0) returned 'Resuming agent ad309a4' and it re-reviewed the new commits in the same context. Used three times for crash-shield.

<!-- librarian {"since":"2026-12-21","evidence":["f944ee1c:L1226 tool","f944ee1c:L1285 tool"],"by":["claude-code"]} -->

## F-tools-33601 AmikaCore suites can run from a scratch copy outside the repo build folder
Run `git archive <sha> AmikaCore Shared AmikaPhone/Services AmikaPhone/Views | tar -x -C <scratch>`, then `swift test --filter …` in AmikaCore; the first build takes about 6 min. Without the AmikaPhone files in that copy, three source-reading tests fail with "file doesn't exist"; that is the copy, not the code. `aCraftedNameIsReadInNoTime` would hang rather than fail on a regex regression.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3897 subagent"],"by":["claude-code"]} -->

## F-tools-33602 A container restart during the gate's last step loses the run's exit code
On 2026-12-22 the container restarted while the full gate (check_all.sh) was on its last step (live3d springcheck). The run had no GATE EXIT line, so it was rerun from the start. The Swift tests in that run had already passed (4,756 tests, 1 known issue) but that does not count as a gate pass.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3992 agent","f944ee1c:L4006 agent","f944ee1c:L4007 agent","f944ee1c:L4011 agent"],"by":["claude-code"]} -->

## F-tools-57100 The librarian commits notes to the branch after each turn, so the remote head moves before a push
After each turn the context-librarian commits notes to the worker's branch ("Notes filed by context-librarian after the last turn of session 18cd707e [skip ci]"). A push of crisis-late step 4 went from 7c7506e, not from the worker's own dd70090, so `git push` reported `7c7506e..5cd6182`. Run `git log --oneline -6` before a push and expect the librarian's commit under your own.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L1755 tool","18cd707e:L1759 agent","18cd707e:L1761 tool"],"by":["claude-code"]} -->

## F-tools-57101 Librarian weekly report: notes are mostly near-duplicates
memory/REPORT.md for 2026-12-13 to 2026-12-20: the librarian filed 177 times ($18.69); agents looked things up 210 times; 4 problems were flagged; agents went against a note 28 times; 89 self-corrections. Near-duplicates are the weakest part: 1,680 of 3,190 notes look like another note, where under 5% is good.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2686 agent"],"by":["claude-code"]} -->

## F-tools-57102 A background check_all gate was cut off when the container restarted (exit 137); edits survived and the gate reran clean
A foreground wait on the gate log returned `Exit code 137` with the note that the command was killed while Claude Code was shutting down. The gate was not finished. `git status` showed every edit still present, and `gate12.log` was no longer visible when first polled (it appeared after a poll race). Rerunning from a clean build (`rm -rf AmikaCore/.build`, then check_all in the background with a new log) finished with GATE EXIT 0.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L3572 tool","18cd707e:L3595 agent","18cd707e:L3601 tool","18cd707e:L3609 agent","18cd707e:L3642 tool"],"by":["claude-code"]} -->

## F-tools-92700 Merging with uncommitted changes in memory/.records.jsonl is refused
`git merge --no-edit 26b92e056` failed with "Please commit your changes or stash them before you merge. Aborting" (memory/.records.jsonl was modified). Fix that worked: `git stash -q`, merge, resolve conflicts, commit, then git stash apply -q <sha> (unverified) to restore the uncommitted notes.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L645 tool","383d3e74:L648 agent","383d3e74:L674 agent"],"by":["claude-code"]} -->

## F-tools-35000 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

A foreground Bash command is moved to the background when it runs past its limit. With no timeout set, the limit was 120 s: sleep 150; tail -3 ... (unverified) (L500) and sleep 240; grep ... (unverified) (L554) each returned 'Command did not complete within its 120s timeout and was moved to the background (ID: ...)' and said to read the output file rather than start a second copy. A call that sets a timeout runs to that timeout (a 600000 ms timeout was the earlier notice; not re-checked here). Wait with a background until-loop (run_in_background: true) or Read the output file.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L500 tool","7e56e26e:L554 tool"],"by":["claude-code"]} -->

## F-tools-3400 glTF validator checks only core glTF for a VRM file
`npm install gltf-validator@2` in a scratch directory left the module missing: `Error: Cannot find module 'gltf-validator'`. A plain `npm install gltf-validator` worked. Validating `art/placeholder3d/TestHumanoid.vrm` gives 0 errors, 0 warnings, 8 infos, but the validator reports `VRMC_vrm`, `VRMC_springBone` and `VRMC_materials_mtoon` as UNSUPPORTED_EXTENSION, so the VRM parts are not checked by it.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L232 agent","a9a9b8c5:L233 tool","a9a9b8c5:L236 agent","a9a9b8c5:L237 tool"],"by":["claude-code"]} -->

## F-tools-3401 matplotlib is missing on this PC; preview with a scratch venv
Tried: `import matplotlib, numpy` with the bridge venv and with system `python3` both failed with `ModuleNotFoundError: No module named 'matplotlib'`. A preview image was made instead in a scratch venv (`python3 -m venv pv`) with numpy and pillow installed.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L242 agent","a9a9b8c5:L246 tool","a9a9b8c5:L250 agent"],"by":["claude-code"]} -->

## F-tools-3402 Swift can be built in a copy of AmikaCore while check_all runs
A copy of AmikaCore's Sources with a Package.swift in the scratch directory (`/tmp/claude-0/s/311401631289/scratchpad/corecopy`) builds on Linux (`Build complete! (40.98s)`) and runs `swift test` without touching the repo that check_all is testing. Editing repo sources while check_all runs makes its result invalid (F-tests-2701).

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L454 agent","a9a9b8c5:L504 agent","a9a9b8c5:L512 tool"],"by":["claude-code"]} -->

## F-tools-3403 check_all reads the working tree while it runs: an edit mid-run voids its result
Editing a file while `.github/scripts/check_all.sh` runs means the gate tests a tree that changed under it, so its result does not cover the final tree. Found in live-3d gate 2, where step-2 Live3DStage edits were moved out and the run was stopped. Gate 3 then ran on the final tree and passed (exit 0, 3603 Swift tests). Move edits out, or wait for the gate to finish.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L861 agent","a9a9b8c5:L1089 agent","a9a9b8c5:L1097 tool","a9a9b8c5:L1128 tool"],"by":["claude-code"]} -->

## F-tools-3404 A chained sleep is sometimes refused by the Bash tool
Replaces F-tools-2503.

A chained sleep is sometimes refused: `sleep 400; tail -5 <task output file>` was refused in another session with "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block.", and `sleep 240` followed by `tail -2` was refused the same way. It is not every chained sleep: in session a9a9b8c5, `sleep 400; tail -5` (L2190), `sleep 540; grep` (L2201), `sleep 580; grep` (L2205), `sleep 590; gh api` (L2309) and `sleep 595; gh api` (L2315, L2325) all ran normally. When one is refused, wait with a background until-loop (`until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done`, run_in_background: true) or Read the output file.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2190 agent","a9a9b8c5:L2201 agent","a9a9b8c5:L2205 agent","a9a9b8c5:L2254 agent","a9a9b8c5:L2258 agent","a9a9b8c5:L2262 agent","a9a9b8c5:L2309 agent","a9a9b8c5:L2315 agent","a9a9b8c5:L2325 agent"],"by":["claude-code"]} -->

## F-tools-3405 A background gate run given a 600000 ms timeout is killed at 10 minutes
Running `bash .github/scripts/check_all.sh` with run_in_background and timeout 600000 stopped at 10 minutes, not on a failure. The gate takes about 38 to 42 minutes (real 42m18s and 38m40s on d1e0764). Relaunch it with timeout 5400000 and poll the log for `^real`, bounded.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6086 agent","a9a9b8c5:L6129 agent","a9a9b8c5:L6168 tool","a9a9b8c5:L6255 tool"],"by":["claude-code"]} -->

## F-tools-4100 Chained sleep with tail or grep ran fine in this session
In this session sleep 240; tail -5 ... (unverified) (L853), sleep 420; tail ... (unverified) (L901), sleep 480; grep ... (unverified) (L920), sleep 590; grep ... (unverified) (L1641), sleep 595; grep ... (unverified) (L1651, L1655) and sleep 540; grep ... (unverified) (L1659) all returned output, with timeouts up to 600000 ms. This does not match the blanket block in F-tools-2503; the refusals recorded there were other cases. Not resolved.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L853 agent","f14121cb:L855 tool","f14121cb:L901 agent","f14121cb:L920 agent","f14121cb:L1641 agent","f14121cb:L1651 agent","f14121cb:L1659 agent","f14121cb:L1661 tool"],"by":["claude-code"]} -->

## F-tools-4101 check_all.sh in a background run finished at about 35 minutes; the 30-minute stop is not confirmed here
Background `check_all.sh` runs (gate-s3 `real 35m7.828s`, `exit 1`; gate-s35 `exit 0` after about 35 minutes) ran to completion. An earlier gate (gate-s12) was reported to hit the 30-minute background limit in its last step (AmikaCore swift test, L928). So F-tools-3001's 'stopped after 30 minutes' is not confirmed by these runs; the last step was re-run on its own in the background with a 3600000 ms timeout.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L928 agent","f14121cb:L935 agent","f14121cb:L1557 tool","f14121cb:L1661 tool"],"by":["claude-code"]} -->

## F-tools-20600 A check_all gate and a 12B llama-server together got a process OOM-killed
Running check_all.sh while the 12B bench's llama-server was running: 'the kernel killed at least one process for lack of memory', and the bench failed with `http.client.RemoteDisconnected: Remote end closed connection without response`. Run them one after the other on this 15 GB box.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1431 tool","7eb367e1:L1437 agent"],"by":["claude-code"]} -->

## F-tools-20601 Chained sleeps of 200 to 1700 s ran in the mind-up session; the chained-sleep block did not apply here
In this session sleep 200; tail -c 300 <file> (unverified) (L1819), sleep 580; tail -c 200 <file> (unverified) (L1953), sleep 590; tail -c 200 <file> (unverified) (L1958) and sleep 595; tail -c 200 <file> (unverified) (L1979) all returned normal output. A sleep 1700; tail -c 300 <file> (unverified) ran as a background Bash task (L1867). The chained-sleep notes (F-tools-2504 and related) say chained sleeps are blocked; this session did not see that block for these sleeps.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1819 agent","7eb367e1:L1953 agent","7eb367e1:L1958 agent","7eb367e1:L1979 agent","7eb367e1:L1867 agent"],"by":["claude-code"]} -->

## F-tools-3900 checkpoint takes a summary and --next; --now is refused
node .context-librarian/cli.mjs checkpoint --now ... (unverified) fails with "unknown flag --now for checkpoint; see node .context-librarian/cli.mjs checkpoint --help". Usage is checkpoint [--next STEP]... [--session ID] [--file FILE] [--json] <summary...|->: the summary is the positional words and --next adds a next step.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1244 tool","28e86897:L1250 tool","28e86897:L1253 agent"],"by":["claude-code"]} -->

## F-tools-3600 A chained sleep was refused in some sessions; in session 47c2c803 chained waits ran
Replaces F-tools-2504.

A chained sleep was refused in earlier sessions: `sleep 400; tail -5 <task output file>` returned "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop", and `sleep 240` followed by `tail -2` was refused too. In session 47c2c803, chained waits ran: sleep 240; cat <task output>; ps aux | grep -c ... (unverified) returned output (L480), and for i in $(seq 1 19); do ... sleep 30; done; tail ... (unverified) loops ran with timeout 600000 (L608, L628, L633, L656). So the block is not reliable. Try the chained wait; if it is refused, use a background until-loop (run_in_background: true) or Read the output file.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L480 agent","47c2c803:L608 agent","47c2c803:L628 agent","47c2c803:L633 agent","47c2c803:L656 agent"],"by":["claude-code"]} -->

## F-tools-3601 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2204.

A chained sleep is sometimes refused by the Bash tool: `sleep 400; tail -5 <task output file>` was refused with "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." and a `sleep 240` followed by `tail -2` was refused ("Blocked: sleep 240 followed by: tail -2"). But chained sleeps also ran without refusal in session 47c2c803: sleep 420; grep -E ... gate5m.log (unverified) (L2194), `sleep 500; grep` (L2236), `sleep 300; grep` (L2372), `sleep 240; grep` (L2419). Safe pattern: wait in a background Bash call running an until-loop (until grep -q "gate rc=" <log>; do sleep 20; done (unverified), run_in_background: true), or Read the output file.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L2194 agent","47c2c803:L2236 agent","47c2c803:L2372 agent","47c2c803:L2419 agent","47c2c803:L14762"],"by":["claude-code"]} -->

## F-tools-3602 check_all.sh quick can exceed a 590 s foreground timeout
`timeout 590 bash .github/scripts/check_all.sh quick` returned rc=124 (the timeout hit) while still running; running it in the background (run_in_background) and reading its output file finished with rc=0 and 'ALL PASSED'.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L4436 agent","47c2c803:L4437 tool","47c2c803:L4441 agent","47c2c803:L4458 tool"],"by":["claude-code"]} -->

## F-tools-3603 A container restart kills a running check_all gate; restart it from scratch
A foreground wait loop (19 x `sleep 30`, timeout 600000) was cut off with `Exit code 137` ('it was killed while Claude Code was shutting down'). The container restarted mid-gate and the gate log stopped at 'Working copy of https://github.com/apple/swift-crypto.git resolved at 4.5.2' with no `gate rc=` line, and no process was running. Fix: amend the notes in, `rm -rf AmikaCore/.build`, and restart `check_all.sh` in the background; the re-run exited `gate rc=0` (AmikaCore 3957 tests, 1 known issue) after about 50 minutes.

<!-- librarian {"since":"2026-12-20","evidence":["47c2c803:L6458 tool","47c2c803:L6474 agent","47c2c803:L6475 agent","47c2c803:L6480 agent","47c2c803:L6514 tool"],"by":["claude-code"]} -->

## F-tools-3700 A chained sleep longer than the Bash limit is blocked (not every chained sleep)
Replaces F-tools-2502.

Some chained sleeps are refused by the Bash tool: `sleep 400; tail -5 <task output file>` was refused with "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." But chained sleeps of 60, 110, 115, 240, 280, 290 and 295 s followed by tail or grep ran normally in the remind-me session (L324, L501 to L528). The 240 s call at L490 was moved to the background after the 120 s timeout. So the block is not for every chained sleep. Safe way to wait: a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L324 agent","9c526a77:L490 tool","9c526a77:L501 agent","9c526a77:L528 agent"],"by":["claude-code"]} -->

## F-tools-3701 Full check_all.sh run takes about 30 minutes on this Linux PC
check_all.sh ran from about L458 to its EXIT line at L530 (its AmikaCore swift test step was about 140 s of that). Waits were chained sleeps of 60 to 295 s with grep or tail. Final lines in the log: "FAILED: AmikaCore swift test" on the first run (RouteMirrorTests source pin, see the tests finding); the second run on the fix passed 3627 tests with 1 known issue.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L458 agent","9c526a77:L530 tool","9c526a77:L534 agent","9c526a77:L866 agent"],"by":["claude-code"]} -->

## F-tools-3704 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

Bash calls with no timeout are moved to the background after 120 s: "Command did not complete within its 120s timeout and was moved to the background (ID: bdwl1mw8a)" (L1072; the same happened at L1149 and L1206). A call with an explicit timeout of 600000 ms was moved at 600 s: "Command did not complete within its 600s timeout and was moved to the background (ID: blq9x8wns)" (L1219). Read the output file with Read, or wait for the notice. Do not start a second copy while it runs.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1072 tool","9c526a77:L1149 tool","9c526a77:L1206 tool","9c526a77:L1219 tool"],"by":["claude-code"]} -->

## F-tools-3705 context-librarian save reused D-3703, already used by D-3703
`node .context-librarian/cli.mjs save --kind decision` with the title for remind-me item 4 printed `Saved D-3703` in memory/branches/claude-v15-remind-me.md. D-3703 already holds D-3703 with the same title. Check the store for a duplicate or a number collision before citing D-3703 again. Unverified which entry is correct.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1197 agent","9c526a77:L1198 tool"],"by":["claude-code"]} -->

## F-tools-3706 git stash with a pathspec on one Sources file ran without refusal for the fix-before-fix check
To show the new tests fail before the fix, git stash -q -- AmikaCore/Sources/AmikaCore/HerNotes.swift (unverified) ran, then `swift build --build-tests` and `swift test --skip-build --filter HerNotes` showed the new tests failing (7 issues). `git stash pop -q` restored the fix. This did not hit the refusal in F-tools-2309, which was for a stash of the wider tree. Whether a stash on a single path is always allowed is not checked.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6580 agent","9c526a77:L6581 tool","9c526a77:L6585 agent","9c526a77:L6586 agent"],"by":["claude-code"]} -->

## F-tools-4200 A chained sleep can be refused by the Bash tool, but not every time
Replaces F-tools-2504.

Some chained sleeps are refused by the Bash tool, not all. Refused: sleep 240; tail -2 (unverified) ("Blocked: sleep 240 followed by: tail -2") and `sleep 400; tail -5 <task output file>` ("Blocked: sleep 400 followed by: tail -5 ..."). Ran normally in session e43d8c98: sleep 240; tail -5 <gate.log> (unverified) (L791), sleep 580; tail -6 <gate.log> (unverified) (L849), sleep 400; tail -3 <quick.log> (unverified) (L904). The cause is not known. Safe pattern: a background Bash call running an until-loop (until grep -q "ALL PASSED|FAILED:" <file>; do sleep 5; done, run_in_background: true), or Read on the output file.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L791 agent","e43d8c98:L849 agent","e43d8c98:L904 agent"],"by":["claude-code"]} -->

## F-tools-75402 A Python edit anchored on '_LEADS = (' hits NOT_NAME_LEADS and breaks the file
A Python heredoc edit of amika_brain/soul.py that cut from a `PERSON = "person"` anchor failed with `SyntaxError: from __future__ imports must occur at the beginning of the file`. The anchor '_LEADS = (' also matches inside 'NOT_NAME_LEADS = ('. What worked: git checkout the file, then splice using anchors that start at a line break ('\n_LEADS = (') and asserting a < b.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3769 tool","7cf8833f:L3775 agent","7cf8833f:L3782 agent"],"by":["claude-code"]} -->

## F-tools-32900 context-librarian save refuses a number that is not in the transcript
node .context-librarian/cli.mjs save --kind finding ... (unverified) with the number 503.7 returned "Not saved: 503.7 isn't in this session's transcript or the project's files, so it may be mistyped." The tool output had 503.667. Saving with the exact value worked (F-ci-32900 in `memory/branches/claude-v15-watch-alive.md`).

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L701 agent","065c717f:L702 tool","065c717f:L708 agent","065c717f:L709 tool"],"by":["claude-code"]} -->

## F-tools-32901 A checkpoint from a worker branch stays on that branch
`node .context-librarian/cli.mjs checkpoint` on `claude/v15-watch-alive` saved the last step for this session's own brief on that branch. `memory/STATE.md`'s place and Next stay on the home branch `claude/epic-brown-wgr4lg`.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L764 agent","065c717f:L766 tool"],"by":["claude-code"]} -->

## F-tools-31200 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

A Bash call that chains a sleep with other commands is sometimes refused. Refused, from another session: `sleep 400; tail -5 <task output file>` returned "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Not every chained sleep is refused: in session 9e13c75c, sleep 240; grep ... (unverified) (L440), sleep 540; grep ... (unverified) (L507) and sleep 500; grep ... (unverified) (L519) all ran and returned output, each with a timeout set. Safe wait: a background Bash until-loop (run_in_background: true), or Read the output file.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L440 agent","9e13c75c:L507 agent","9e13c75c:L519 agent"],"by":["claude-code"]} -->

## F-tools-31201 A gate in a git worktree needs a copy of the Swift build folder
A check_all run in a fresh git worktree add --detach <dir> <sha> (unverified) has no AmikaCore/.build. Its Swift build then starts from zero (about 5 minutes). AmikaCore/.build was 1.3G. The runner scratchpad/gate_wt.sh copies it (cp -a) and symlinks the bridge .venv. It was run for step 2 as background task bu55xb79w.

<!-- librarian {"since":"2026-12-20","evidence":["9e13c75c:L592 agent","9e13c75c:L600 tool","9e13c75c:L603 agent","9e13c75c:L613 agent"],"by":["claude-code"]} -->

## F-tools-2404 A wildcard rm after cd is refused by the safety check
`rm -f ways-in-screens/*` (after a cd) was denied: "Dangerous rm operation detected: 'ways-in-screens/*'". The check cannot follow the cd, and it says only a person can approve. Working fix: copy the files into a new folder (ways-in-screens-final) and leave the old one.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1609 tool","93275b4f:L1613 agent"],"by":["claude-code"]} -->

## F-tools-2405 Cloud worker cannot send_message into the lead session
A send_message from a worker (cloud) session into the lead session `session_01E2Fzvjg9MPV57DYBrUApSA` is refused: `non-retryable (elevated_session_untrusted_device)`. Nothing is sent. The worker's report has to go to the user as its final message, and the user or the lead has to pass the sha on.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4676 agent","93275b4f:L4682 tool"],"by":["claude-code"]} -->

## F-tools-2406 A for-loop wait with sleep 10 inside was not refused
A wait written as for i in $(seq 58); do grep -q GATE_EXIT <file> && break; sleep 10; done; cat <file> (unverified) with timeout 600000 ran to its end (about 10 minutes) with no refusal. The same shape with `sleep 30` ran too. The blocked-sleep notes say a sleep chained with other commands is refused, so this case does not fit them as written.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4604 agent","93275b4f:L4614 agent","93275b4f:L4624 agent","93275b4f:L4648 agent","93275b4f:L4663 agent"],"by":["claude-code"]} -->
