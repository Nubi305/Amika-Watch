# Review: bridge-ops r3 (claude/v15-bridge-ops-b @ 5eeffab), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: merge.**

- r2 B1 (a forged From with the user's own address made a stranger known): fixed. End to end on Gmail and Outlook,
  three spellings of the address, provider header fail / missing / dmarc=none without aligned DKIM: all 18 items
  sender_known false, NEEDS_REPLY medium, no suggested reply, "a message from Me" (no subject), alert_count 0.
- A forged From of a written-to address (dmarc=fail or no header): unknown, medium, no reply, not spoken, alert 0.
- The phrase rule runs only when the sender isn't trusted; a known authenticated sender's mail goes to the model.
- 7 mutations in a scratch copy each turn tests red (known without authentication 13 fail; own-address exemption
  back 3; no authserv check 1; phrase rule for everyone 3; alert_count counts all 15; last header instead of first
  1; no priority cap 13). No crash from 46 header strings or 22 thread shapes. bridge.log holds no subject, address,
  domain, snippet or header text.

## Non-blocking

- N1 (fixed at the merge, b8fd955f): the Watch's Haptics Only route passed needsReplyCount, not the alerting count.
- N2: from_is_authenticated unit attacks: 8 of 36 should-fail inputs pass, none reachable by a sender alone (they
  need the provider to emit the text): dmarc=none never checks header.from; parent/child DKIM alignment has no public
  suffix notion; two header.from properties (last wins); empty header.d with header.i; Outlook accepts a header with
  a foreign authserv-id; an address with two @.
- N3: trust rests on header order: a forged passing header above the real one (Gmail) or first (Outlook), or a
  provider that adds none, makes a forged contact known (5 of 20 forgery scenarios, all needing providers to behave
  unlike their documentation). Not measured against real Gmail or Exchange.
- N4: Gmail may omit "dmarc=none" for domains without DMARC, so the DKIM half may never apply there (fails safe).
- N5: a thread whose newest message shows the user's address outside Inbox and Sent reads as WAITING with
  sender_known true (screen only; not spoken).
- N6: a stranger still picks one spoken word (first word of the display name); DigestItem.sender_known defaults to
  true in the schema; one alert can be missed when an older Bridge is followed by a new one.

## Claims not checked

Real Gmail and Exchange Online header text and order; Gmail metadata returning every Authentication-Results in order;
Graph returning internetMessageHeaders with $select; whether a spoofed From reaches the Inbox; devices.

## Tests

5eeffab: Bridge 1437 passed, 8 skipped; bandit clean; AmikaCore 805 tests. Merged into the lead with four keep-both
conflicts (.env.example, config.py, features.py, logging_setup.py) and the export decision for the journal tables.
