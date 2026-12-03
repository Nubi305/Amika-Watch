# Task: look-her (branch claude/v15-look-her)

"Amika, look" is the companion moment, and today it is not her (audit of 2026-12-03): the Watch reads a plain vision
description in the system voice (WatchViewModel.swift:518; PhoneModel.swift:565 relays no audio), it ignores the
charger rule her other replies follow (D-57), and on his Intel Mac it will likely time out: the Bridge gives vision
10 s (amika-watch-bridge/bridge/vision.py:97, make_describer at :168 passes none) and the Watch 10 s
(WatchViewModel.swift:341), while gemma3:4b on that CPU takes longer than that for text alone. Look speed on Intel
is not measured anywhere.

## What to build

1. Measure first: on the Intel runner (intel-mac.yml), gemma3:4b describing 3 made-up test images (generated, no
   people, no real photos): time to first token, whole time, image size and resolution sent. Try a smaller image
   (the iPhone can send 512 or 768 px) and report the trade.
2. Look as her turn: her brain answers with the image, in her character (her persona, her memory, her honesty and
   crisis rules), streamed sentence by sentence and spoken like a Talk reply (same voice route, same charger rule,
   presence and lip-sync), instead of a describer's text read by the system voice. gemma3:4b sees images, so one call
   can do it; if her brain cannot take the image on some setup, keep the describer and have her say its result in
   her words. The photo is still deleted at once and never stored (spec 13.6; test it on the Bridge and in the app).
3. Timeouts from the measurement, per tier (setup-mac.sh sets them on Intel like TALK_TIMEOUT_S), with the Watch's
   deadline always longer than the Bridge's, and an honest "still looking" line in her voice while she waits
   instead of a wrong "is it locked?".

## How it is checked (the judge)

- Bridge pytest: Look goes through her brain with the image and streams; VISION_TIMEOUT_S reaches the describer;
  setup-mac.sh sets it on Intel (extend test_setup_mac_sh.py); the photo is gone after the turn.
- AmikaCore tests: the Watch's Look deadline is longer than the Bridge's for every tier; a Look reply follows the
  voice route and charger rule.
- The Intel runner's numbers, before and after (first sound of a Look), in docs/PERF.md. Not measured on his Mac.
- iOS/watchOS build and the Look UI tests in a macOS CI run (push first, then dispatch).
- check_all.sh before every push.

## Files you own

amika-watch-bridge/bridge/vision.py and the Look route, amika-brain's image input, setup-mac.sh's Look settings,
AmikaCore Look rules. In PhoneModel.swift and WatchViewModel.swift add calls only, never rewrite a region (F-voice-02).
