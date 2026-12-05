# Task: fable-review-app (branch claude/v15-fable-review-app), an independent review

You are a reviewer, not a builder. The iPhone and Watch apps were rewired in one day so that her mind runs on the
iPhone with no Mac (docs/PHONE_FIRST.md). The app code cannot be compiled or run on Linux: CI's macOS runs do that,
so read carefully and prove what you can in AmikaCore.

## Scope

App code changed since commit 48498344 (`git diff 48498344..HEAD --stat -- AmikaPhone AmikaWatch Shared`):

- PhoneModel's turn routing (answerOnIPhone, Lite, the Bridge paths, streaming to the Watch, barge-in, heard() and
  the learn call's replied()), PhoneHerMind (prepare, wipe), PhoneMind (governor, thermal), PhonePocket (answering
  the Watch with the phone locked), PhoneServices (WatchConnectivity), the model download (ModelDownloadViews,
  MindDownload), Settings (crisis rows, helpline country, Delete All), DeviceDiagnostics.
- Watch side: WatchViewModel's Talk and what it shows while the phone answers.
- The install route the user takes this week (D-402): an unsigned .ipa re-signed by WatchBridge with a free Apple ID.
  WatchBridge signs with the profile's entitlements and renames the App Group to `group.<bundle id>.<TEAM ID>`
  (phone-ship's finding; its fix may land while you work: review it too).

## What to look for, in this order

1. **She answers wrongly or not at all on the user's real setup:** phone locked, Mac away, Watch Talk while the iPhone
   app is suspended, her mind not downloaded yet, low memory, thermal throttling, a free-account signature (no
   increased-memory-limit, a renamed App Group).
2. **Crisis:** any route where the card does not show or the screen is skipped (Lite, the Bridge fallback, the Watch).
3. **The user's words leaking** into logs, the Watch complication, notifications on a locked screen, crash reports.
4. **Data loss:** Delete All, the download's resume and SHA-256 check, her memory files' protection while locked.
5. **Main-thread and lifecycle bugs:** work on the main actor that blocks the UI, tasks that outlive the screen,
   observers never removed.

## How to report

- Each finding: file:line, the defect in one sentence, a concrete failure (state → wrong result), severity
  (crisis/privacy/data-loss/bug/nit), and whether you reproduced it (an AmikaCore test on Linux where the logic lives
  there) or read it only.
- Do not fix the code. Push only failing tests and docs/reviews/fable-app.md, with [skip ci].
- Send the lead (session_01E2Fzvjg9MPV57DYBrUApSA) the ranked list with send_message when done, and severe ones at once.

## Rules that bind you

- Made-up text only. Never the user's details, their partner's likeness or photos, or real voice files.
- No pushes to any branch but yours. No CI dispatches.
