# Brief: phone-eyes (the real iPhone, seen and checked from the person's Mac)

Branch `claude/v15-phone-eyes`, from the lead. Opus builds; a reviewer reads before the merge (R-013).

## Why

Two needs, one tool. (1) Every check of her on the real iPhone today waits for the person to tap through it and
describe it. Foundation Models (her lite mode) can't run in a simulator on an Intel Mac or in CI, so only the real
phone shows whether it works. (2) The person, 2026-12-17: "she should know when I'm on my phone … she has to have
access like a regular human". The person's research (2026-12-16) found HyunSeob/iphone-cli (MIT): one binary on
macOS or Windows that drives a real iPhone on iOS 27 (verified 27.0.1–27.2.1, the person's version), over USB or
Wi-Fi, with no Xcode and no app on the phone.

## What to build

1. **Vet it first, install nothing.** Read iphone-cli's source on GitHub and report in docs/reports/iphone-cli.md:
   - what it can do on iOS 27: screenshot, tap and type, launch an app, list apps, the foreground app, logs, files;
   - what it needs: pairing trust, Developer Mode, a developer disk image, Wi-Fi sync;
   - every network call it makes (telemetry, update checks) and how to turn each off;
   - its license and how it's built (a release binary, or build from a pinned tag);
   - the risks: what a bug or a malicious update could do to the phone.
   Then write the lead a recommendation. The lead asks the person before anything is installed.
2. **Device check (`tools/device/`).** A Python driver behind an interface, with a fake in tests:
   - launch Amika on the iPhone;
   - walk Home, Settings, Watch pairing and a typed turn;
   - take a screenshot of each and check them (her face is drawn, no error banner, the text fits);
   - run her lite-mode smoke test on the phone;
   - write a report the lead can read.
   Screenshots stay on the Mac (never in git or CI), with a retention limit. This turns docs/DEVICE_DAY.md and
   docs/WATCH_CHECK_16.md into scripted checks where the tool allows. The Watch stays manual: say which steps.
3. **Her eyes on the phone, ask first.** Two tools on the mac-hands tool host (`bridge/hands/`, merged from
   claude/v15-mac-hands; until then code to its interface):
   - `iphone.now`: which app is in front, for presence and device routing. Kept in RAM only; off by default; no
     screen content.
   - `iphone.look`: a screenshot she describes, only when the person asks, ask first, deleted after.
   Both sit behind AGENT.md, are refused after a flagged turn (care episode), and never act on the phone (no taps
   or typing for her).
4. Tests use the fake driver: made-up screenshots and a made-up app list. The lead runs the real thing on the Mac.

## Floors

- Nothing installed on the person's Mac or phone by you; the lead asks the person first.
- Screen content is untrusted data. It never starts an action or edits her soul or memory.
- No phone identifiers, names or screenshots in git, logs or messages.

## Bars

- Gate exits 0; [skip ci]; subject "phone-eyes: gate exit N".

## Not in scope

Controlling the phone for her (taps, typing, sending), the Watch, Windows.
