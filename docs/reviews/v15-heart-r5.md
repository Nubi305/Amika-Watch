# Re-review 5: claude/v15-heart (fixes b65f2b3..a7e305f, merge d364ba3)

Independent reviewer (read-only, probes with two file-backed Bridges), 2026-12-02. **Verdict: fix (one narrow
blocking bug); merged by the lead as 878ff9e with B5 as a required follow-up**, because D-49's privacy goal is verified
and the Watch code needed its first Apple compile on the lead.

Tests at d364ba3: Bridge 1190 passed / 8 skipped; bandit clean; AmikaCore 593; `swiftc -parse` on the 16 changed app
files. No CI run existed for a7e305f or d364ba3.

Verified: D-49 with Health Context off, a stress pattern sends nothing to the iPhone or the Bridge (read on every path);
two Bridges, one also sent stress claims as an old client would, were identical in tables, logs (times masked), /debug,
/alerts, purge counts and cap effects. B3(a)(b) counts are 0. B4 day-start stamps correct in Azores, Havana, New York and
Santiago transitions. Watch-only limit across midnight, DST and Health Context toggles.

## Blocking (follow-up)
- **B5.** Health Context switched off while a stress ask is waiting shows two check-ins minutes apart (MomentsWatch.swift
  78-83 and 136-145; Moments.swift 190-194): the Watch-only branch and `handling` don't know about each other. Fix: don't
  present a stress push if the ledger shows one since its ask, or skip the Watch-only branch while an ask is out.

## Non-blocking
- NB1 holds only while the Watch app runs (MomentAskIds is in memory only). NB3: a resend under the same id gets the
  Bridge's stored morning text with the old time and is shown.
- HeartRelay.swift:53 and Moments.swift:8 say "at most 2 a day"; with Health Context off a Watch-only check-in comes on
  top (3 possible). MorningView.swift:33-34 says the Watch has no Delete All (it does now). A Watch clock set back skips
  the daily limit. With Health Context on, the Delete All line's `alerts` count includes proactive_claims rows.
