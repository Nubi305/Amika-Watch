# Task: mail-truth (branch claude/v15-mail-truth)

A default install reads made-up mail aloud (gap audit of 2026-12-03, lines at 8e3c015e):

- `amika-watch-bridge/bridge/config.py:273` defaults `DIGEST_MODE` to `mock`, and `setup-mac.sh` never sets it. So
  the hourly, the morning brief and the 21:00 summary speak MockInbox senders up to 16 times a day.
- iPhone Settings says "Connected" for that: `MailAccountRow` maps status `mock` to Connected
  (AmikaCore `PhoneWiring.swift:298-307`), and its test uses `not_connected` instead (`PhoneWiringTests.swift:146`).
- `DigestPush` carries no `source_status` (`WCMessage.swift:244-257`), so on the Watch an expired Gmail token looks
  like "All caught up"; spec 16.6 asks for a "Gmail disconnected" badge.
- With no mail connected the hourly line could be time-only, which matches her pre-made lines (her own voice:
  own-voice's work this wave).

## What to build

1. No made-up mail outside Demo Mode: with no account connected the digest says to connect mail and the hourly text
   is time-only; mock data appears only in Demo Mode and UI tests, and is labelled as sample wherever shown.
2. `setup-mac.sh` writes `DIGEST_MODE=live` once `python -m bridge.connect` has connected an account (only in the
   mail step's function; other workers edit other parts of that file this wave).
3. Honest status end to end: `source_status` on `DigestPush`; the iPhone row says "Sample" for mock and never
   "Connected"; the Watch shows "Gmail disconnected" / "Outlook disconnected" when a token is expired or revoked.
4. The user's own steps to connect Gmail and Outlook are short and exact in amika-watch-bridge/README.md.

## How it is checked (the judge)

- Bridge pytest: `create_app` with the `.env` that setup-mac.sh writes (no DIGEST_MODE line): `GET /digest?device=watch`
  names no MockInbox sender and says to connect mail; the hourly text is time-only. `test_setup_mac_sh.py`: after a
  faked successful connect, setup writes `DIGEST_MODE=live`.
- AmikaCore `swift test` (about 6 cases): mock status → "Sample", never "Connected"; `DigestPush` round-trips
  `source_status` (add a Bridge fixture both sides read); expired Gmail → "Gmail disconnected".
- One Watch UI test launched with `-AmikaUITestGmailDisconnected` finds "Gmail disconnected" on the Digest screen
  (macOS CI: push first, then dispatch; one run at a time on your branch).
- Real Gmail and Microsoft Graph: not measured until the user connects them. Say so.
- `check_all.sh` green before every push.

## Files you own

`amika-watch-bridge/bridge/config.py` (DIGEST_MODE), `messages.py`, `triage.py` summary/status lines, the mail step of
`setup-mac.sh`, AmikaCore `PhoneWiring.swift` mail rows, `WCMessage.swift` DigestPush, `MailModels.swift`. In
`AmikaWatch/Views/WatchViews.swift` and `WatchViewModel.swift` add the badge and the field only, never rewrite a region
(F-voice-02): the Watch Talk/stall fix is landing there; merge the lead before you touch them.
