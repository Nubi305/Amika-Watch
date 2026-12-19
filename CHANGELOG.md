# Changelog

Versions follow semantic versioning. The apps and the Bridge are all at 0.1.0; nothing has been released yet.
Everything below landed on 2026-12-02. Unless a line says so, nothing here has run on a real Watch, iPhone or
OpenAmika: it is tested in CI, in simulators and against fakes (see docs/KNOWN_ISSUES.md).

## Unreleased (v1.5)

### Safer Import Her Art (review 49)
- A crafted clip video can no longer crash the import; a PNG or video too large to draw is refused with a plain
  sentence; zips made with Finder's Compress (with `__MACOSX/`, `.DS_Store` or a folder around `layers/`) import;
  the Watch is not sent clip videos and a Watch target is at most 24 MB. Tested on Linux with made-up files.
- The art tools no longer leave `body.json` in a pack folder, so a zipped pack imports.

### Her whole figure on Home (the lead's round of 2026-12-19)
- With her full body on, iPhone Home fits her whole figure, head to shoes, between the greeting and the message bar
  with a small margin; the speech bubble goes beside her when there is room, else above her, and scrolls in its band
  when long: nothing covers her hem or feet. Accessibility text sizes, Reduce Motion and the Watch are unchanged.
  Checked by a UI test on the simulator with a made-up pack (and at the iPhone SE size, emulated on the same
  simulator); on a device: not measured.

### She moves like a real person (docs/briefs/alive-body.md, step 7; docs/research/MOTION_SPEC.md)
- Blinks at about 17 a minute idle and 24 talking, at random gaps, with a blink on big glances; eyes that jump and
  hold, on you most of the time while you speak; breath at 15 a minute that never repeats; hips and torso sway on
  noise; her weight shifts every 20–60 s with an anticipation; a hair touch, a look around or a hand rub every few
  minutes, never the same one within 5 minutes.
- While you speak to the Watch she nods at your pauses and reacts within 250 ms of you finishing. While she speaks
  her head follows her voice and her mouth leads it by 150 ms. Reduce Motion keeps only breath and blinks.
- Clips can be HEVC-with-alpha videos (iPhone and Mac; the Watch keeps PNG clips), checked on import.
- Held to the spec's numbers by tests over simulated minutes; how it looks on a device not measured.

### Hands in front of her face (docs/briefs/alive-body.md, step 6b)
- A clip frame can carry a `front` layer drawn over her live head, so a hand at her hair or chin shows in front of
  her face. Tested with made-up frames only; how it looks on a device not measured.

### Her art from a file (docs/briefs/alive-body.md, step 6)
- Settings on the iPhone has "Import Her Art": pick a pack zip in Files and her art (her full body and gestures
  included) comes in with no Mac. A zip with anything unsafe or incomplete is refused and nothing changes; Settings
  says which part failed. The Watch gets its art from the iPhone as before. Delete All removes it. Tested with made-up
  packs only; import time on a phone not measured.

### Her weight and gestures (docs/briefs/alive-body.md, step 5)
- She stands in contrapposto: her weight moves from leg to leg every 2–4 s, never evenly, the hip up on the weight
  leg, the other knee bent and her shoulders tilted the other way.
- She gestures with her whole figure: a pack can carry clips of her redrawn per pose (art/MANIFEST.md, Clips), and
  she waves at a greeting, puts a hand to her chest when thanked or touched, tucks her hair or clasps her hands when
  shy, puts her hands on her hips when playful, a hand at her chin when thinking or asking back, and shrugs at "I
  don't know". Her own live face stays on top and keeps talking. At most one every 20–40 s, never in care or with
  Reduce Motion. Her painted arms keep to small sways. Tested with made-up frames; frame time not measured.
- While the crisis screen's care holds (the iPhone's speaks-first ledger; on the Mac, a reply with a care notice) she
  makes no gesture, only the calm idle. A clip's frames are decoded a few at a time within 64 MB, never kept whole.

### Her full body (docs/briefs/alive-body.md, step 1)
- Settings > Appearance on the iPhone, and Settings on the Mac, have "Show her full body" (off until the person has
  seen the preview): Home shows her three-quarter and the Mac all of her, drawn vector from her own face, hair and
  colours, in a kimono-style top, a light-blue sash and a red pleated skirt.
- She is alive all over: breath in her chest, weight shifts, now and then a hair tuck, clasped hands or a look
  around, a stretch in the morning and heavier lids late at night; her twin tails, sleeves and skirt trail and settle.
  Reduce Motion, Low Power and Always On keep her body still. Measured in AmikaCore's tests on Linux; frame time on
  the simulator is printed by AliveBodyUITests; device numbers not measured.
- Her painted full body (step 2): an art pack can carry a tall "phone-full" picture of her, head to toe, shown on
  Home and on the Mac when it is installed (the "Show her full body" switch turns on once for it). She breathes above
  the waist, her head turns and her hair lags as on the bust, and her skirt sways with her weight shifts. Reduce Motion
  and Low Power keep her near-still. The drawn body stays as the fallback. Tested on made-up packs and a drawn stand-in
  figure only; the apps are not compiled here.
- Her painted arms and head never bend too far (step 3): the upper arm turns at most 35° from rest, the forearm and
  hand 70° from the upper arm, the head (and her twin tails with it) 12°, so a painted part never flips
  (docs/ALIVE.md). `art/bodyrig.py render` draws a pack's body per pose exactly as the apps do, for a private preview;
  its numbers are checked against AmikaCore's. Tested on a made-up rig only.
- Her arms bend smoothly (step 4): an art pack can carry each arm as one painted image, shoulder to fingertips, bent
  at the shoulder and elbow without tearing (skinned; shoulder −45…+20°, elbow 0…+100°). The iPhone and the Mac draw
  it with a shader; the Watch draws it unbent. Tested on a made-up arm only; frame time not measured.
- Her own look on the full body: the person's verdict was that the drawn body does not look like her, so an art pack
  can now carry her whole body cut into parts on joints (art/MANIFEST.md "Body"), moved by the same life layer; the
  drawn body is only the fallback until that art is made privately (art/bodyrig.py cuts it).

### When something is down (docs/RESILIENCE.md)
- The iPhone says "Airplane Mode - Amika offline", "No internet" or "PC asleep - Wake PC to talk to Amika", stops
  asking the Bridge while offline and backs off (5 to 60 minutes) while the Bridge is down.
- On a Wi-Fi that is not your home network, plain HTTP to the Bridge is held back with "You are on public WiFi - Use
  Tailscale or VPN, not HTTP".
- The Watch says "iPhone far", "iPhone off" or "Open iPhone app to reconnect", and "Bridge sleeping - last digest X ago".
- A Look, reply or refresh that could not be sent waits (even if the app is closed) and is retried once; a Talk turn
  is not kept: "iPhone is back - Tap Talk to say it again".
- "Low Power - hourly digest only", "Storage full - Delete old chats", and WatchConnectivity's state in Settings > Debug.
- After a crash: "Amika crashed last time - Send report?" sends the app and OS versions only.
- The apps log through os.Logger instead of print. None of this is measured on a device, and its app code is
  compiled and UI-tested only once a macOS CI run on it finishes.

### Privacy and settings
- The Bridge refuses to start when the Look route would use an Ollama cloud model or a remote Ollama, like mail
  sorting already did (`VISION_MODEL`, `OLLAMA_BASE_URL`).
- The Watch keeps at most 120 characters of each message snippet (spec 16.6); the iPhone keeps up to 200.
- The iPhone sends your settings to the Bridge after each change and when the Bridge comes back, one request at a
  time, so quiet hours and the Health Context switch reach it. Not measured on a device.

### Approvals and helper jobs
- When OpenAmika wants to run a tool, a card appears on the Watch: hold it 0.8 s to approve, tap × to deny.
- Nothing runs without your decision; an approval with no decision stays pending.
- A decision that did not reach the Bridge comes back on the Watch, so you can decide again.
- The iPhone's Sparks board shows helper jobs as Running, Waiting for you, Done and Failed, with Stop and answers.
- The complication counts the approvals that wait for you.

### Pairing
- Pair the iPhone by scanning a QR code from the PC (`/pair`, or `python main.py --pair`). The API key is never in it.
- The iPhone finds the Bridge on your Wi-Fi with Bonjour; typing the address and key still works.
- Picking a Bridge on another host no longer sends it your old key.
- Optional Face ID lock for the iPhone app, with one prompt per lock.
- A Demo Mode banner when no Bridge is set.

### Watch interaction
- Three ways to talk: Hold to Talk (the default), Tap to Talk and Voice Chat. Tap to interrupt her in Voice Chat.
- Quick Idea: dictate an idea on the Watch. It waits while offline and is kept 30 days on the Bridge.
- Send to Phone: her answer goes to iPhone Chat, the clipboard and a notification.
- Long answers scroll with the Digital Crown. The Watch can show text as it streams in; today the whole reply
  arrives at once (streaming is in progress).
- Shortcuts actions: Talk to Amika and Save a Quick Idea. Whether Siri reaches them on a free Apple ID is not measured.
- Say "Amika, look" to start a Look. A Look asked during Talk waits for Talk to end.
- Talk does not start in Water Lock or below 5% battery, and the Watch says why.

### Watch screens

- Talk: Replay plays her last answer again (kept in memory for 5 minutes, never on disk). A failed turn shows
  Retry; with the mic not allowed it shows "Type instead", which sends what you type.
- Thread: the reply shows Sending / Sent / Not sent with Retry, and there are Mark Done and Open on iPhone.
- Home: Retry on the "Bridge offline" and "iPhone not connected" banners; Digest, Look, Settings and Quick Idea
  in two rows (44 pt on every Watch); avatar 120 pt; swipe left opens the Digest, swipe up at the end of the page
  opens Settings; "Open Digest" on the hourly opens the Digest.
- Digest: rows show the sender's initial, the source and a one-line snippet, the name bold when it needs a reply;
  the loading rows give up after 10 s with "Couldn't load messages" and Retry; "All caught up" shows her happy.
- Look: "Amika is looking...", Try Again / Cancel after a failed Look, the last description kept for 7 days.
- Settings on the Watch: Health Context, Gmail, Outlook, voice speed, a volume slider, About.
- At 5% battery Look and the hourly are text only. A reply that arrives with the app in the background gives a
  haptic and a notification. The hourly clips, the cached digest, the last Look and her last line together stay
  under 5 MB on the Watch ("Storage full - clearing old digest"); its other small stores are not counted.
- The complication shows the approvals waiting in the circular and corner families.
- Not measured on a device: the swipes, the volume, the background notification, the complication badge.

### Always Listening ("Hey Amika")
- An opt-in switch, off by default, behind a consent screen.
- The Watch notices speech and sends a short snippet to the iPhone, which checks the phrase on the device.
- Nothing is stored or logged; only counters are kept.
- Listening pauses below a battery floor and in Low Power Mode, and after an interruption it asks for a tap.

### Lite Amika
- When the PC is asleep or out of reach, a labelled "lite" Amika answers from Apple's on-device model.
- It runs only on iPhones that support it; elsewhere you get the old offline message.
- Lite turns join the chat history once the Bridge answers again.
- Settings > Lite Amika > Delete Lite Data clears what lite keeps on the iPhone.

### Hourly
- At :00 the Watch taps and shows the time and your digest line; tap it to hear the line.
- When the Watch is charging or away, the iPhone books the hours itself.
- Snooze 1h and Mute Today on either device silence both.
- The Bridge can render the hourly line as a sound (`/hourly/clip`). Until a voice is plugged in, it is a chime, which
  the apps ignore.
- An old digest is never read out as fresh.

### Amika Pet
- A code-drawn Amika with a look for each state: idle, listening, thinking, talking, working, waiting for you, happy,
  sad, asleep in quiet hours, and listening for "Hey Amika".
- She is on the Watch home, the complication (four families), iPhone widgets and the Live Activity.
- She stays still under Reduce Motion.

### Design
- Colours checked for contrast in every theme; iPhone themes pink, dark and light.
- Loading, empty and error states for the Digest and Home screens. An error never shows "All caught up".
- Apple's accessibility audit runs on every Watch and iPhone screen in CI.

### Amika Lab
- Watch and iPhone screens that measure your own devices: latency per step, battery, speaker, mic, haptics, wake
  word. A check reads "not measured" until you run it.
- Send the report to the Bridge (kept 90 days) or export it as markdown.

### Art tools
- `art/generate.py` makes a portrait on your machine from a private reference, with pinned free models. No image is
  committed.

### Installer
- One command sets up the Bridge: `install.ps1` on Windows, `install.sh` on Mac and Linux.
- It makes a fresh API key, starts the Bridge at login, adds a Windows firewall rule for private networks only (if
  you say yes), and prints the pairing code.
- Uninstall scripts; `--upgrade` backs up first.
- `resideload.sh` rebuilds and reinstalls the apps with a free Apple ID and prints when they expire.
- The Bridge now starts on Windows (pinned time zone data).

### Security
- Oversized requests are refused before the key is even checked.
- Requests from web pages are refused; the Bridge has no CORS (D-30).
- Mail that reads like instructions to the AI is marked "Suspicious instructions in message - ignored" and never
  shown to the model.
- A forwarded request can no longer pass as a local one.
- Packages with known vulnerabilities were updated. Bandit and pip-audit run in CI.

### Decisions, docs and tools
- Decisions D-26 to D-38: she speaks at :00, fully alive, our own Amika on the iPhone, Delete All includes backups,
  no CORS, a crisis card, her voice on the PC, Tailscale away from home, calendars from the iPhone, weather from
  Open-Meteo, Home Assistant only with your Yes.
- `docs/REUSE.md`: which free open-source projects Amika can use, with their licences.
- Independent reviews of each piece in `docs/reviews/`.
- `amika-ci` reads a CI run in seconds. macOS jobs run only when a branch touches what they test.

### In progress (on other branches, not in this one)
- Alerts while the app is closed (Bark, encrypted), scheduled tasks, Amika speaking first.
- Heart and rituals: breathing, morning greeting, bedtime; HealthKit on the Watch.
- Our Story: a private nightly journal.
- Voice at :00, streaming replies, a spoken talk loop in CI, and a latency lab.
- Alive art and alive runtime: blinks, breathing, emotions and lip-sync.
- Crisis care, context (calendar, weather, home) and Amika Studio on the PC.
- Delete All of backups (D-29); the iPhone and Watch side of Delete All; installer and CI follow-ups.

## v1 milestones (2026-12-02)

### M6/M7: Bridge operations
- Settings go from the iPhone to the Watch. The Bridge keeps its own copy (`/settings`); the iPhone does not send it
  yet.
- Health Context is opt-in. The Bridge keeps only the latest value, in memory, and never logs it.
- Delete All on the Bridge (`DELETE /data`, confirmed with the word DELETE), including OpenAmika's memory in live mode.
  It leaves no deleted text in `bridge.db` or its write-ahead log, unless a backup holds the file open.
- A daily purge at 03:00 (and at start), and a reminder when the newest backup is over 7 days old.
- `backup.sh` and `backup.bat` with a consistent copy of `bridge.db`.
- Feedback ("she said X, should say Y"), kept 30 days.
- A new API key applies within seconds, without a restart. Public IP addresses are refused.
- Bonjour so the iPhone can find the Bridge. A `/debug` page with times, counts and statuses only.

### M5: Mail triage
- Gmail and Outlook, read on your PC with tokens encrypted in `bridge.db`. The iPhone never holds them.
- Rules first (you replied last, newsletters, muted senders, invites), then a free local Ollama model.
- Mute, snooze and done; replies go to the address you saw, only with your confirmation.
- When an account can't be read, she says so instead of "All caught up".

### M4: Live OpenAmika
- The Bridge talks to OpenAmika's brain, speech to text and voice on the same PC (`OPENAMIKA_MODE=live`).
- Her emotion drives the avatar. Her voice is converted for the Watch.
- Chat history: every turn, at most 500 lines. Tested against fakes only.

### M3: Complication and hourly logic
- Complication entries for the next 24 hours, never showing an old digest as fresh.
- The hourly plan with quiet hours, Snooze and Mute, correct across daylight-saving changes.
- Onboarding steps, Demo Mode, sideload expiry warning, clock drift warning and the error message table (logic).
- The iPhone checks the Bridge every 5 minutes and tells the Watch when it or OpenAmika is down.

### M2: The apps on the mock Bridge
- AmikaCore, the shared Swift logic, with its tests and shared contract files.
- The Watch and iPhone apps: Talk, Digest, Look and Settings over WatchConnectivity.
- Look with two vision routes: a local Ollama model or OpenAmika's camera service. The photo stays in memory.
- `/audio` for spoken turns.
- CI: Bridge tests on Ubuntu; Swift tests, app builds and UI tests on macOS. The first green macOS run came here.

### M1: Bridge skeleton
- API key check, a 10-minute block after 10 wrong keys in a minute, and logs without personal data.
- Mock talk, digest, reply and Look. When OpenAmika is down, a fallback answer.

### M0: OpenAmika discovery
- OpenAmika's real interfaces, read from its source at a pinned commit: `docs/OPENAMIKA_API.md`.
