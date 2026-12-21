# review-60 (Fable): watch-link, the Watch and iPhone never lose, double or fake a message

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report:
send_message to the lead's session is refused from worker sessions.

## What to review

Branch `claude/v15-watch-link` at `ca165fdaf`, steps 1-7 over the lead `26b92e056`
(`git diff 26b92e056...ca165fdaf`, about 2,200 lines in 35 files). Brief: `docs/briefs/watch-link.md`.

1. ids, acks, retry, no doubles; link status ages out
2. an approval covers only the card it showed
3. honest outcomes: done / pending / not sent / unknown
4. the Watch's network path against Apple's TN3135
5. per-turn time to first sound and "answered" into Amika Lab
6. device checklist ideas in docs/WATCH_CHECK_16.md
7. Watch HIG 6-8: Deny / Later on the approval card, Send / Cancel, screen titles

## Checks

1. No lost, doubled or faked message. Walk every path a message takes, Watch to iPhone and back, through:
   WCSession not reachable, transferUserInfo queued, an app relaunch mid-send, a duplicate delivery, an ack lost,
   a retry after the iPhone already answered, and a clock change. For each, say whether the person can see a reply
   twice, lose one, or be told "sent" when it wasn't. Back each claim with a test, or with the gap.
2. Approvals (step 2). An approval given on the Watch acts only on the exact card shown: same id, same text, same
   target. A changed card needs a new approval. "Later" leaves it waiting and acts on nothing.
3. Crisis first (R-022). A message typed or spoken on the Watch reaches the crisis screen before any reply or deed,
   on every new path. A care reply is never retried into a double or shown as "not sent" when it was shown.
   A late flag (D-27801/D-27802, LateFlag) still undoes the turn on the Watch.
4. Honest outcomes (step 3). "Done" only after the iPhone confirmed it. "Unknown" when it can't be told. Never
   "done" from a timeout.
5. Tests bite. Turn off the dedupe, the ack check, the approval binding and the age-out in turn: does a test fail
   for each? Show the table.
6. Network path (step 4). Is what the code does on the Watch's own Wi-Fi/LTE consistent with TN3135 as the docs
   claim? Mark what you couldn't verify.
7. Run the Swift tests that touch these files (AmikaCore, PATH=/opt/swift/usr/bin:$PATH), plus
   `python3 .github/scripts/lint_crash.py`. Do a trial merge with the lead `26b92e056` if needed. The branch
   already contains it.

## Verdict

MERGE or NOT YET. List MUSTs and SHOULDs with file:line. Say what you ran and what you did not (R-002).
