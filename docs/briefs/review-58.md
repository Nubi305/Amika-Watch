# review-58 (Fable): crash-intake before it merges, read-only

Branch `claude/v15-review-58`, at `claude/v15-crash-intake` f2ccd268c. You are a reviewer, not a builder: commit nothing,
push nothing, save no notes. Your final message is the report.

## Scope

`git diff origin/claude/epic-brown-wgr4lg...origin/claude/v15-crash-intake -- . ':!memory'`: the TestFlight crash reader
(`.github/scripts/asc_crashes.py`, `crash_symbols.py`, `crash_watch.py` and their tests), the new 6-hourly
`.github/workflows/crash-watch.yml` that opens public GitHub issues, and the changes to `.github/workflows/testflight.yml`.

## What to check, in order

1. **Nothing personal reaches a public place.** The repository and its CI logs are public. An issue body, title, comment
   or job log may hold only: the crash signature, kind, symbolicated frames and their offsets, the build and version,
   the device family and OS version, a count, and the first and last day. No incident id, vendor or device id, team id,
   cohort or trial ids, UDID, serial, account, email, name, time of day, or anything from the person's chats. Try to
   break the scrub with made-up inputs it doesn't test, for example ids in lowercase, with dashes, in frame names,
   inside JSON strings, or split across lines.
2. **The upload path is unchanged.** `testflight.yml`'s `upload`, `testers` and `rehearsal` jobs behave exactly as
   before for the lead's uploads. The 200 MB check and every signing and secret step stay as they were.
3. **Least privilege.** Permissions are minimal per job, the API key is written to the runner's temp folder and removed
   on every path, secrets are never echoed, and nothing runs on pull requests from forks.
4. **No floods.** One issue per signature, updated rather than duplicated, with a cap per run.
5. The tests bite: for each scrub rule, turn it off in your head and name the test that would fail.

Verdict MERGE or NOT YET, with MUST/SHOULD and file:line for each.
