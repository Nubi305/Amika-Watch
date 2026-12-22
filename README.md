# Amika Watch

**Install it:** [docs/QUICKSTART.md](docs/QUICKSTART.md): one line on your Mac, then WatchBridge and your iPhone.

Amika is an AI companion from [OpenAmika](https://github.com/zeekk0/OpenAmika). Amika Watch puts her on your Apple
Watch and iPhone. You talk to her on your wrist. She answers in her own voice, tells you the time every hour, tells you
which messages still need you, and looks through your iPhone camera when you ask.

Her brain stays on your own PC. A small Python server there, the **Bridge**, connects the iPhone to OpenAmika. The
apps are for personal use and are sideloaded with Xcode, not sold in the App Store.

Version 0.1.0 (apps and Bridge), work in progress. Most of it has run only in tests and simulators; on a real Watch
and iPhone it is **not measured** yet ([docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md)). History: [CHANGELOG.md](CHANGELOG.md).

## What she can do today

On this branch, tested in CI and simulators unless it says otherwise. The live link to OpenAmika, Gmail and Outlook
and both vision routes are tested against fakes only: against the real services they are **not measured**.

- **Talk.** Hold the talk area on the Watch home and speak (default), or tap to talk, or Voice Chat (she listens
  again after each answer; tap to interrupt her). Your voice goes Watch → iPhone → Bridge → OpenAmika, and her answer
  plays on the Watch speaker (in mock mode, a short tone). If her voice fails, the Watch reads her text aloud.
- **Hourly.** At :00 the Watch taps and shows the time and a line about your messages. Tap it to hear the line
  (in the system voice until a voice for it is plugged into the Bridge). When the Watch is charging or away, the iPhone
  takes the hour. Snooze 1h, Mute Today and quiet hours work on both.
- **Digest.** Gmail and Outlook threads sorted into NEEDS REPLY, WAITING and DONE: rules first, then a free local
  Ollama model on your PC. Mute a sender, snooze, mark done. Dictate a reply; it is sent only after you confirm.
- **Look.** Tap Look on the Watch, or say "Amika, look". The iPhone takes one photo and a local vision model on your
  PC describes it (canned text until you pick one). The photo is deleted right after.
- **Approvals and helper jobs.** When OpenAmika wants to run a tool, a card appears on the Watch. Hold it 0.8 s to
  approve, tap × to deny. The iPhone shows helper jobs as Running, Waiting for you, Done and Failed, with Stop.
- **Amika Pet.** Amika, from the art you import (nothing is drawn in her place without it), with a look per state (listening, thinking, talking, waiting for you, asleep in
  quiet hours...) on the Watch home, the complication (four families), iPhone widgets and the Live Activity.
- **Lite Amika.** When the PC is asleep or out of reach, a clearly labelled "lite" Amika answers from Apple's
  on-device model on the iPhone. It needs an iPhone with Apple Intelligence.
- **Always Listening** ("Hey Amika"). Opt-in, off by default, behind a consent screen. The Watch notices speech; the
  iPhone checks the phrase on the device. Nothing is stored.
- **Quick Idea and Send to Phone.** Dictate an idea on the Watch; it waits while offline. Send an answer to the iPhone.
  Shortcuts actions exist; whether Siri and the Action Button reach them on a free Apple ID is not measured.
- **Pairing.** Scan a QR code from the PC (the API key is never in it), pick the Bridge found on your Wi-Fi, or type
  it. Optional Face ID lock, Demo Mode, and a warning before the 7-day sideload expires.
- **Amika Lab.** Screens on the Watch and iPhone that measure your own devices: latency per step, battery, speaker,
  mic, haptics, wake word. Every check reads "not measured" until you run it.
- **On the PC.** A settings copy and opt-in Health Context (Bridge side only: the iPhone does not send them yet),
  Delete All for the Bridge's data, a daily purge at 03:00, backup scripts, API key rotation without a
  restart, a guard that refuses public IP addresses, and one-command installers for Windows, Mac and Linux.

## In progress

These live on their own branches or briefs. None of it is on this branch yet.

- **Alerts:** notifications while the app is closed (Bark, encrypted), scheduled tasks, Amika speaking first.
- **Heart and rituals:** stress check-in with guided breathing, morning greeting, bedtime; HealthKit on the Watch.
- **Our Story:** a private nightly journal of your days with Amika.
- **Voice at :00:** routes for her to speak at :00 by herself (D-26).
- **Streaming:** replies that stream and live voice you can interrupt.
- **Talk loop and perf:** a real spoken conversation through the live Bridge in CI; time to first voice, guarded.
- **Alive art and alive runtime:** blinks, breathing, sway, emotions and lip-sync from one portrait (D-27, D-28).
- **Crisis care:** a crisis card with helplines beside her reply when what you say calls for it: a phrase list that
  always works, and an optional local guard model (D-31, D-60).
- **Context:** your next calendar event, the weather and your Home Assistant home (D-36 to D-38).
- **Amika Studio:** heavy, private jobs on your PC's GPU, such as a CPU fallback in her own voice (D-32).
- **Follow-ups:** Delete All of backups (D-29) and a Bark check (red team); the iPhone and Watch side of Delete All;
  installer fixes (no AltStore, optional Tailscale step); a pinned XcodeGen in CI.

## How it fits together

```
Apple Watch  ── WatchConnectivity ──▶  iPhone  ── HTTP(S) + API key ──▶  Bridge (your PC)  ──▶  OpenAmika (same PC)
 talk, hourly,                          relay, camera,                     FastAPI, bridge.db       brain, speech to text,
 digest, Look                           Lite Amika, Keychain                     │                  her voice, vision
                                                                                 ├──▶  Ollama (your PC): mail sorting, Look
                                                                                 └──▶  your Gmail / Outlook (their APIs)
```

- The Watch talks only to the iPhone. watchOS does not let it reach the PC directly (spec 2.2). The Watch never
  holds the API key.
- On your home Wi-Fi the iPhone may use plain HTTP, with a warning. Away from home, use Tailscale (HTTPS).
- Nothing runs in the cloud except your own Gmail or Outlook, if you connect them, and services you choose yourself.
  OpenAmika is configured on its own: keep its brain on Ollama models to keep everything local (PRIVACY.md).

Built against OpenAmika commit `eaf2a641` (API read from source; never run against it: not measured), iOS and
watchOS 26.0+, Xcode 26.3 (the newest Xcode that runs on macOS Sequoia; CI uses the same, D-61), Python 3.11+ (CI: 3.13).

## Repository map

| Path | What it is |
|---|---|
| `AmikaWatch/` | The watchOS app: Talk, Digest, Look, hourly, approvals, Always Listening, Lab. |
| `AmikaPhone/` | The iOS app: relay to the Bridge, camera, Chat, Digest, Settings, pairing, Lite Amika, Sparks. |
| `AmikaCore/` | Plain Swift logic shared by both apps (Foundation only), with its tests and the Bridge contract fixtures. |
| `AmikaComplication/`, `AmikaWidgets/` | The Watch complication; iPhone widgets and the Live Activity (WidgetKit). |
| `Shared/` | SwiftUI design system and the one source of Amika's look (`HerLook.swift`), used by the apps and extensions. |
| `AmikaWatchUITests/`, `AmikaPhoneUITests/` | UI tests: screenshots and Apple's accessibility audit on every screen. |
| `Config/` | Build settings and entitlements. Your team ID goes in `Config/Local.xcconfig` (git-ignored). |
| `amika-watch-bridge/` | The Bridge: FastAPI server, installers, backup scripts, tests. See its [README](amika-watch-bridge/README.md). |
| `art/` | Tools that make Amika's art locally. The art itself is private and never committed. |
| `docs/` | Design, decisions, install, security, one page per piece, briefs and reviews. |
| `.github/` | CI workflow and its helper scripts. |
| `memory/`, `.context-librarian/` | Project notes (decisions, findings, rules) and a one-file build of the tool that keeps them. |
| `.claude/`, `.agents/` | Settings and skills for the coding agents (including `amika-ci`). |
| `project.yml` | The Xcode project, generated with XcodeGen. |
| `resideload.sh` | Rebuild and reinstall the apps with a free Apple ID (every 7 days). |
| `AMIKA_WATCH_SPEC.md` | The full build spec. [docs/DECISIONS.md](docs/DECISIONS.md) overrides it where they differ. |

## Run the tests

```bash
# Bridge (Python 3.11+), then the art tools (no model is loaded: torch and diffusers are stubbed)
cd amika-watch-bridge && python -m venv .venv && .venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m pytest tests/ -q --cov=bridge --cov=main && cd ..
amika-watch-bridge/.venv/bin/python -m pytest art -q
# Shared Swift logic (Swift 6.2: macOS, or Linux with a swift.org toolchain)
(cd AmikaCore && swift test)
# Apps (a Mac with Xcode 26.3+ on macOS Sequoia 15.6+; simulator names from `xcrun simctl list devices`)
xcodegen
xcodebuild test -scheme AmikaPhone -destination 'platform=iOS Simulator,name=iPhone 17'
xcodebuild test -scheme AmikaWatch -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)'
```

Checked at commit `471ba43` on Linux with Python 3.13: Bridge 963 passed, 1 skipped; art 51 passed. The Swift steps
were not run there (no Swift toolchain); CI runs them. More: [docs/BUILD_ON_MAC.md](docs/BUILD_ON_MAC.md).

**CI** (`.github/workflows/ci.yml`) runs on pushes to `main` and `claude/**` branches (not for docs-only changes):

- `bridge` (Ubuntu): pytest (80% coverage floor), CI-script tests, plist lint, bandit, pip-audit, art tests.
- `apple` (macOS 26): AmikaCore `swift test`, then both apps built with their UI tests, screenshots and the
  accessibility audit. It runs when a branch touches app code; the lead branch and `main` always run it.
- `install-lint`, `install-windows`, `install-macos`: shellcheck, and the installers run for real on clean machines.
- `wc-pair` (on a schedule and by hand): pairs an iPhone and a Watch simulator. It cannot pass on hosted runners
  yet, so it prints "not measured" and never fails the run.

Read a run in seconds with `python3 .github/scripts/ci_summary.py --branch <branch>`: see the
[amika-ci skill](.claude/skills/amika-ci/SKILL.md). The last completed full run (46865233056, at `0de8b3e`) failed
on the iPhone accessibility audits, so `main` is behind this branch.

## Install

Follow [docs/INSTALL.md](docs/INSTALL.md): OpenAmika and (optionally) Ollama on the PC, the Bridge with `install.ps1`
or `install.sh`, the apps with `resideload.sh` from a Mac (again every 7 days on a free Apple ID), then pair by QR.

## Privacy in three lines

Your words, mail and photos go to your own PC; they reach a cloud service only if you set OpenAmika to use one.
Photos and your voice are not stored; chat history and other Bridge data stay in `bridge.db` on your PC.
Delete All on the Bridge wipes them (the iPhone button is in progress). Details: [PRIVACY.md](PRIVACY.md).

## The project's rules

- **Free models only.** No paid model or API. Mail sorting refuses an Ollama cloud model.
- **Claims are checked.** Nothing is called working unless a test or a measurement shows it. Anything else says
  "not measured".
- **Every change gets tests that pass before it is pushed.** Work happens on branches. `main` moves only to a commit
  with a fully green CI run (D-19), and is never force-pushed.
- **Private art stays private.** No image of Amika's look is committed (D-009).
- Decisions and why: [docs/DECISIONS.md](docs/DECISIONS.md). Security as built: [docs/SECURITY.md](docs/SECURITY.md).

## Third-party notices

Nothing below is copied into this repository unless it says so. Python packages are installed from PyPI at the
versions pinned in `amika-watch-bridge/requirements*.txt`. Their licences were read from each installed package's
own metadata, except where a cell says where it comes from.

| Component | Used for | Licence |
|---|---|---|
| FastAPI, Pydantic, pydantic-core, python-socketio, python-engineio, simple-websocket, wsproto, h11, anyio, attrs, msal, PyJWT, urllib3, charset-normalizer, ifaddr, annotated-types, annotated-doc, typing-inspection | Bridge server, OpenAmika link, Outlook sign-in, Bonjour | MIT |
| Starlette, uvicorn, httpx, httpcore, websockets, python-dotenv, click, idna, oauthlib, pycparser | Bridge server, network, sign-in | BSD-3-Clause |
| aiohttp | OpenAmika link transport | Apache-2.0 AND MIT |
| google-auth, google-auth-oauthlib, requests, tzdata, frozenlist, multidict, yarl, propcache, aiosignal | Gmail sign-in, time zones, HTTP | Apache-2.0 |
| cryptography | Encrypting the mail tokens | Apache-2.0 OR BSD-3-Clause |
| numpy | Resampling her voice | BSD-3-Clause AND 0BSD AND MIT AND Zlib AND CC0-1.0 |
| scipy, pyasn1-modules, segno | Resampling; Gmail sign-in; pairing QR codes | BSD |
| pyasn1; requests-oauthlib; cffi; aiohappyeyeballs, typing-extensions | Small dependencies of the above | BSD-2-Clause; ISC; MIT-0; PSF-2.0 |
| Pillow | Reading and cleaning Look photos | MIT-CMU |
| zeroconf | Bonjour discovery on the LAN | LGPL-2.1-or-later (used as an installed library) |
| certifi, bidict | TLS roots, a socketio dependency | MPL-2.0 |
| pytest, pytest-cov; coverage, bandit, pip-audit | Tests and scanners (development only) | MIT; Apache-2.0 |
| OpenAmika | Her brain, memory, speech to text, voice and vision, called over its local API | MIT (docs/REUSE.md) |
| Her voice (MekaHime, inside OpenAmika) | Her spoken replies, produced on your PC | Personal-use terms, read through OpenAmika's notices: no redistribution, no training other models (D-32) |
| Ollama models `qwen2.5:7b`, `qwen2.5vl:7b` | Default local models for mail sorting and Look; you pull them yourself | Not checked in this repository |
| Animagine XL 4.0 | Base model for `art/generate.py`, downloaded at a pinned revision | CreativeML OpenRAIL++-M (art/README.md) |
| IP-Adapter (h94) | Face reference for `art/generate.py` | Apache-2.0 (art/README.md) |
| torch, diffusers, transformers, accelerate | Running the art models (`art/requirements.txt`) | Not checked in this repository |
| watchGPT | Read for patterns only; nothing copied | PolyForm Noncommercial (D-17) |
| Apple frameworks | SwiftUI, WatchConnectivity, AVFoundation, Speech, Foundation Models, WidgetKit, ActivityKit | Apple SDK terms |
| XcodeGen | Generates the Xcode project (CI installs it with Homebrew) | Not checked in this repository |
