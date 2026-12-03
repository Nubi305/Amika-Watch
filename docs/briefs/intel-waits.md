# Task: intel-waits (branch claude/v15-intel-waits)

Several waits are shorter than the Intel brain takes (gap audit of 2026-12-03, lines at 8e3c015e). Replies through the
Bridge took 15.6-17.9 s on GitHub's Intel runner (run 47023882878); her first word is now 7.5 s median after the lean
context block (D-081), worst cases still past 13 s.

- `BridgeClient` defaults to 10 s (AmikaCore `BridgeClient.swift:80`) and the Mac app uses that default for its
  non-streaming talk and audio calls (`AmikaMac/MacModel.swift:135, 342, 362`), so a Mac-app turn on Intel likely
  times out (inferred from code, not measured). The Mac app has never been built for x86_64 (`mac-app.yml:23` builds
  arm64 Debug only), and the user's Mac is Intel.
- The iPhone's non-streaming fallbacks have the same 10 s (`PhoneModel.swift:435, 479`).
- The morning greeting waits 6 s (`bridge/moments.py:52`) for a 7-12 s reply, so the template speaks instead of her.
- Auto (docs/PHONE_BRAIN.md) moves turns to the iPhone once the Mac's median first word passes 3 s, and 1.2 s probes
  can move them back (`BrainChoiceTests.swift:69-74`): the user's turns may alternate between two minds.

Look's timeouts belong to look-her this wave (vision.py, the Watch's Look deadline): don't touch them.

## What to build

1. Every wait sized for the slowest tier, from one place: talk/audio requests carry at least the Bridge's
   TALK_TIMEOUT_S + 5 s, or the Mac app uses the streaming calls the iPhone uses (prefer streaming: first words show
   sooner). Same for the iPhone's fallbacks.
2. The Mac app builds as Release for x86_64 in `mac-app.yml` (`ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO`).
3. Her morning greeting is rendered ahead (before quiet hours end) so the 07:00 claim plays her words, not the
   template, whatever the brain's speed.
4. Auto does not flap: a probe's time is not a turn's time. Compare like with like (probe to probe, or scale), and
   test the sequence 3 Mac turns at 8000 ms, then 3 probes at 1200 ms: the choice stays on the iPhone.
5. Measure on the Intel runner (intel-mac.yml, one run): `POST /brain/probe` first token next to a `/talk` first word,
   5 each, after D-081. Report the numbers in docs/PERF.md.

## How it is checked (the judge)

- AmikaCore `swift test` (about 5 cases): talk/audio timeouts ≥ TALK_TIMEOUT_S + 5 or streaming (replace the pin at
  `ContractAndClientTests.swift:161`); the Auto sequence above; no wait in the apps shorter than the Bridge's.
- Bridge pytest (about 3 cases): the greeting is pre-rendered, and the claim returns `status=voiced` with a fake brain
  that takes 20 s.
- `mac-app.yml` run: `xcodebuild -scheme AmikaMac -configuration Release ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO` prints
  BUILD SUCCEEDED. A ci.yml run for the iPhone/Watch builds (push first, then dispatch).
- On the user's 6-core Mac: not measured. Say so.
- `check_all.sh` green before every push.

## Files you own

AmikaCore `BridgeClient.swift` timeouts, `BrainChoice.swift` Auto logic, `AmikaMac/MacModel.swift`, the timeouts in
`AmikaPhone/Models/PhoneModel.swift` (calls and constants only, never rewrite a region: F-voice-02),
`bridge/moments.py` greeting, `.github/workflows/mac-app.yml`, the probe/talk step in `intel-mac.yml` (look-her adds a
Look step there too: keep yours separate). In `setup-mac.sh` only the talk timeout lines.
