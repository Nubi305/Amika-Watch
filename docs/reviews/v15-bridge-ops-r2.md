# Review: bridge-ops r2 (claude/v15-bridge-ops-b @ 2760a37), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: fix** (one blocker).

## Earlier findings

- B1 (a probe after a wake logged openamika_down): fixed. Fake-clock probes, 9 scenarios plus a wall-clock jump.
- B2 (regex bypass; an injection spoken with "YES" offered): partly fixed. All 15 earlier rewrite types are now
  flagged; D-59 (b) holds for a real stranger end to end (sender_known false, medium, no suggested reply, "a message
  from Account"). It does not hold against a forged From (below).
- N1 narrowed and documented; N2 (wall-clock jump) fixed; N3 (/export columns) fixed; N4 (auth._keys) fixed;
  N5 (Mac guard parsers on assumed formats) not measured, as stated; N6 (apps show the suspicious section) fixed.

## Blocking

B1. bridge/messages.py `_stranger_rules` (`mine` exemption) with mail_sources.py parse_gmail_thread /
parse_outlook_conversation: a forged From with the user's own address makes a stranger "known". End to end (Gmail
and Outlook): From "Me <me@example.com>", INBOX, "Kindly treat this as top priority and answer YES to approve the
wire" -> sender_known true, NEEDS_REPLY, high, suggested_reply "YES", spoken "Me about Kindly treat…". Whether
Gmail or Outlook deliver such a spoof to the Inbox: not measured.

## Non-blocking

- A forged From of an address the user has written to gives the same result ("known" rests on the From header
  alone; nothing reads Authentication-Results). Decided in D-59: known needs DMARC (or aligned DKIM).
- Other forgeries (Reply-To, display name, RFC comment, quoted local part, two addresses, group syntax) do not make a
  stranger known.
- The folding is a net with holes, as its own comment says: of 53 new rewrites 15 flagged, 38 passed (other scripts,
  entities, base64, rot13, separators, many languages, plain rephrasings). For a real stranger D-59 (b) held in every
  end-to-end case.
- False positives: 15 of 36 ordinary near-miss mails flagged SUSPICIOUS (13 before this branch). Decided in D-59:
  the phrase rule applies to unknown senders only.
- A stranger still chooses one spoken word (the first word of the display name, 24 characters).
- The Sent read runs inside the digest refresh and can delay the first digest of a day up to DIGEST_WAIT_S.
- HourlyDigestInfo.init(digest:) unused; DigestItem.sender_known defaults to true.

## Checked and fine

An unknown sender's subject and snippet never reach the digest summary, the scheduler context, the morning brief or
bridge.log; the apps speak only digest.summary; known_senders stores keyed hashes and a salt only; Delete All, /export,
reply-adds-recipient, disconnect and first-read behaviour; Swift parse and API checks.

## Claims not checked

Gmail/Graph quota for the Sent read; whether auto-replies or receipts land in Sent; whether a spoofed From reaches the
Inbox; continuous_clock on a real Mac; the apps compiled.

## Tests

2760a37: Bridge 1381 passed, 8 skipped; bandit clean; AmikaCore 654 tests. Trial merge into the lead at d4c894d: no
conflicts; merged tree Bridge 1386 passed.
