# Companion next: what the gap check found and what gets built

Date: 2026-12-06. Lead head when written: df4f960c.

A gap list was handed in that compares Amika Watch with an agent gateway (Hermes Agent) and its phone and watch
clients. Fifteen agents checked it: eight read this repository by area, seven tried to read the outside sources.
This file is the result: what is true in our code today, what we take, what we skip, and the workers and bars.

## The goal this is held against

Amika is a companion, not a remote control for an agent on a computer. Her mind, memory, voice and crisis screening
run on the iPhone; she talks through the Watch; free models only (R-001); no Mac needed. A computer is optional and
comes later as the bigger brain. The gap list describes a thin client for a gateway that must run on an always-on
computer. That shape is not taken. Single ideas are.

## What could be checked and what could not

- Read at the source: Apple's pages on watchOS background time, extended runtime sessions, CallKit,
  LiveCommunicationKit and free provisioning; openWakeWord's licence page; the gateway project's README on GitHub
  (MIT licence).
- Read at the source later the same day (the three hosts were added to the session's network): the gateway's pages
  on security, its API server, voice mode and wake word; the Watch client's two pages; and the field report. What
  they say is in "Read at the source" below. They describe other people's software and one developer's Watch: they
  are risks to design for and ideas to take, not measurements of this app.
- Nothing below was run on a real iPhone or Watch. Every code finding is from reading the files named.

## Read at the source

**The Watch field report** (one developer, 2026-09-21, a voice app on a real Watch):
- An `AVAudioEngine` input tap on the Watch gave files "of exactly the right length containing nothing. No error ...
  just zeros." They record with `AVAudioRecorder` to a file (16 kHz mono 16-bit). Our Watch mic is an engine tap.
- "The first audio-session activation after launch takes about five seconds", so they warm it when the screen
  appears; starting the recorder "can block for seconds", so it runs off the main thread with a timeout that says so.
- "watchOS allows one such session per app": ending one extended runtime session ended the other page's. Their fix
  is one shared keeper with reference counting that starts a fresh session if the system ends it while needed.
- A player per reply chunk "re-activates the audio session for every 2-second chunk and cuts at each boundary";
  they schedule buffers back to back on one player node with a 1.2 s pre-buffer.
- "Scene phase inactive is the screen dimming; background is leaving the app."
- Numbered events meant "a wrist-down suspension mid-turn loses nothing". On relaunch a reset counter replayed old
  audio; they drop unplayed audio when a new turn starts and never serve audio older than 60 seconds.
- A WebSocket from the Watch failed on every interface ("Path was denied by NECP policy"); HTTP tasks worked. We use
  WatchConnectivity only.

**The gateway's voice and wake pages:**
- Stop phrase: "the whole utterance (case-insensitive, surrounding punctuation ignored) must equal a configured
  phrase"; default list is "stop"; it applies only while a voice chat is open.
- Talk-over: the detector "calibrates its noise floor against the quiet room at turn start (never against the
  playback itself)"; a multiplier of 3.0 over the floor and a 0.5 s grace after playback starts.
- Phantom text: the speech-to-text model "sometimes generates phantom text from silence or background noise"; they
  drop a closed list of known phrases. We have no such check: talk-flow measures whether ours needs one.
- Wake word: off by default, local, three engines; one detects a typed phrase with no training and no key.

**The gateway's security and API pages:**
- Approvals: modes smart, manual, off; a prompt with no answer in 300 s is denied; "an expired prompt cannot be
  reopened"; sessions nobody attends deny by default; a short list of catastrophic commands is refused in every mode.
- "A messaging approval never asks you to approve a command you cannot read in full." Our Watch card cuts the
  detail at 160 characters and still offers Approve: needs-you fixes that (no Approve on a card that is cut).
- Pairing: an 8-character code from a 32-character alphabet without look-alikes, one hour to live, at most three
  pending, five wrong tries lock for an hour, codes never logged.
- API: `POST /v1/runs`, `GET /v1/runs/{id}`, `GET /v1/runs/{id}/events`, `POST /v1/runs/{id}/stop`,
  `POST /v1/runs/{id}/approval`, `POST /v1/runs/{id}/clarify`; it listens on 127.0.0.1:8642 with a bearer key. This
  is what bigger-brain would call from the person's computer.

**The Watch client's pages:** an approval on the Watch shows "what and why" with two buttons, "Approve once" and
"Deny"; approving by voice exists only if the person allows it; "a real call, even with the phone locked" when a
job is done or needs an answer; notifications are sealed on the person's computer and opened on the iPhone, and the
relay sees routing data only. The Apple mechanism behind the call is not named on the pages.

## Real problems found in our code (ordered by harm)

1. **The Watch turns its audio session off twice a second while idle.** `WatchViewModel.swift:127-129` ticks every
   0.5 s; `event(_:)` lines 297-298 call `finishTalk()` whenever the talk is idle or failed; `finishTalk()` calls
   `VoicePlayer.deactivateSession()`. On a real Watch this would likely cut the wake mic, her hour line and the Lab
   checks. Checked by the lead in code.
2. **A reply is lost when the wrist goes down while she thinks.** The iPhone drops reply parts when the Watch is not
   reachable (`PhoneServices.swift:60-63`); reply text parts carry no number, so nothing can be asked for again. The
   Watch then says she took too long.
3. **The Watch mic has one path and no check.** An engine tap, never run on a device, no watchdog for "no buffers" or
   "all zero", no second path. Session activation and engine start run on the main thread at tap time; the start
   haptic plays before the mic is live.
4. **On the iPhone alone she never speaks first in her own words.** Morning line and follow-ups need the Mac. A
   reminder that comes due while the iPhone app is open is neither shown nor sounded (`Notifications.swift:233-238`).
   The phone-only hourly line can say "Tap for your digest" with no digest.
5. **"Hey Amika" on the iPhone alone asks the Mac first** (`PhoneModel.swift:1131-1158`) and falls back to her own
   mind only on an error. There is no spoken way to stop her: "stop" is answered as a message.
6. **Her memory cannot be seen or fixed.** No screen lists what she holds; nothing says "she learned X"; "Forget that"
   leaves the person's words in the transcript, which recall can quote back; words from a crisis-flagged turn stay in
   the transcript while Settings says nothing about it is saved; PRIVACY.md describes the Mac-first app.
7. **A stranger with no Mac hits Mac text.** Setup's first reply can be "Bridge offline - Check Mac is on"; Our Story
   shows the same; an "Amika offline" banner in Airplane Mode although she runs on the phone; any iPhone is offered
   the 2.5 GB mind with no device check.
8. **Her on-device mind can say she did something nothing did** while the nothing-done note is off (D-437 holds it off
   until the four arms are measured; in progress).
9. **The iPhone, where her mind lives, has no way in from outside the app:** no Siri phrase, Shortcut, Spotlight,
   Action Button or Control Center control. The Watch has some; none tried on a device.
10. **Hands say "cancelled" even if the system cancel failed**, and nothing can be undone (sent to phone-hands).

## What we take

| Idea | Where it lands |
|---|---|
| Watch lessons: one owner for the audio session, warm-up off the main thread, a mic watchdog, numbered reply parts kept until the Watch confirms, wrist-down is a pause | watch-real |
| Spoken stop phrases as a closed whole-utterance list; a talk that needs no touch | talk-flow |
| She comes to the person: her own morning line and one follow-up, a daily cap, quiet hours | speaks-first |
| The person decides what she keeps: see it, fix it, "she learned X: Keep / Forget" | memory-see |
| Ways in on the iPhone: Siri, Shortcuts, Spotlight, Action Button, Control | ways-in |
| One "needs you" inbox; approval card rules (what, why, who; a Blocked state; no "always allow" on the Watch; no approval by voice; deny when nobody answers) | needs-you (wave 2) |
| A ring like a call, with thresholds and quiet hours | call-her (wave 2; needs the paid account and a yes) |
| For the optional computer: a pairing code minted on the computer, one token per device, a device list with revoke, a sealed link; and an agent server as the optional computer brain behind approvals | bigger-brain (wave 2) |

## What we skip, and why

- The thin-client shape itself: it needs an always-on computer. That is the opposite of the goal.
- Paid live voice: breaks R-001. Her chained voice path (speech to text, her mind, her voice) stays, all on device.
- An "approve everything" mode, a shell from the wrist, gateway admin, a plugin store, a desktop HUD, rooms with
  several bots, a VPN on the Watch: not a companion's job, and each widens what can go wrong.
- openWakeWord's ready-made models: their licence is non-commercial (CC BY-NC-SA 4.0, read at the source). The code
  is Apache-2.0; a model of our own would be needed. Not now.
- A file-first Watch mic as the default: PRIVACY.md promises voice audio is never written to disk. A file that lives
  for one turn is built only behind a switch that is off, and turned on only if the real Watch proves the tap silent
  and the person agrees to the changed wording.

## Workers, wave 1 (Opus builds, Fable reviews: R-013; each starts with the handoff command: R-012)

| Worker | Branch | Brief | Bar in one line |
|---|---|---|---|
| watch-real | claude/v15-watch-real | docs/briefs/watch-real.md | idle: 0 session deactivations; reply survives 30 of 30 scripted drops; mic watchdog says so within 1.5 s |
| talk-flow | claude/v15-talk-flow | docs/briefs/talk-flow.md | stop phrases end 36 of 40; talk taken at most 1 of 60; crisis lines taken 0 of 20; wake reaches her mind first |
| speaks-first | claude/v15-speaks-first | docs/briefs/speaks-first.md | made-up memory at most 1 of 30 first words; at most 2 a day; 0 in quiet hours; 0 after a flagged turn |
| memory-see | claude/v15-memory-see | docs/briefs/memory-see.md | every held fact is listed; Forget leaves 0 rows and 0 bytes of it; Keep / Forget card after each learn call |
| ways-in | claude/v15-ways-in | docs/briefs/ways-in.md | three intents compile and route; no intent answers past the crisis screen; the rest "not measured" until a device |

Common bars: the lead's gate (`.github/scripts/check_all.sh`) passes on the worker's head; Compile is green on it;
nothing that only a real device can show is claimed (R-002); made-up text only in tests; Mac path unchanged.

## Wave 2 (after wave 1's first shas and the person's answers)

- **needs-you**: one inbox on iPhone and Watch, phone-only items included (a reminder that fired, a fact she
  learned, a question she could not answer), each answerable in place; a Watch approval that timed out can be opened
  again; approval card rules above.
- **bigger-brain**: pairing hardening (per-device token, revoke, sealed link, the missing key-rotation route) and an
  adapter that lets an agent server on the person's computer do long work behind approvals. Free only with a local
  model on that computer.
- **call-her**: she rings like a call at times the person sets. Needs push, so the paid account. Off until turned on.
- Product grade, to phone-ship and the lead: a device check before the 2.5 GB mind is offered; no Mac wording for a
  person who never set one up; crisis country asked in first run; PRIVACY.md and README rewritten for phone-first;
  notices for llama.cpp, FluidAudio and the model; a LICENSE file; a default look that suits a stranger;
  export-compliance key; an external-testing pack.

## Decisions that are the person's

1. Who is this for: one person, friends by TestFlight, or the App Store.
2. The paid developer account (TestFlight, push, call-style ring, CarPlay request all need it).
3. Whether she may ring like a call.
4. Words from a crisis-flagged turn: not kept after the conversation (matches what Settings says), or kept and the
   Settings text changed.
5. A temporary audio file for the length of one turn if the real Watch mic proves silent.
6. Whether an agent server runs on a computer of theirs today (decides if bigger-brain is tested for real).
