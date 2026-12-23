# Amika Lab: the real-device test plan

Amika Lab is a test kit inside the app. It turns every "not measured" in this project into a number taken on
**your** Watch and iPhone. It never estimates anything: a check shows **not measured** until you run it.

- Watch: **Settings > Debug > Lab** (scroll to the bottom of Settings).
- iPhone: **Settings tab > Debug > Lab**. This screen holds **the report**: every check from both devices.
- Bridge: `POST /diagnostics` stores a report, `GET /diagnostics` lists the last 20 (API key required).

Budgets come from the spec: 8.2 (real device), 16.11 (performance and battery), 23.2 (benchmarks), 23.3
(battery and memory). A check without a spec budget shows **Measured** (no pass/fail), never Pass.

## Before you start

1. Sideload both apps (docs/BUILD_ON_MAC.md). The Bridge runs on the PC, and the iPhone Settings say
   **Connected**.
2. Watch on your wrist, iPhone app **open** and unlocked next to you. Wi-Fi on for both. Bluetooth on.
3. Make sure the Watch is not in Silent Mode or Theater Mode, and its volume is up.
4. Close the Lab screens when you're done. The battery runs only sample while the Lab is open (see Battery).

## The checks, in the order to run them

### 1. Watch-iPhone round trip (Watch, about 30 s)

Watch Lab > **Watch-iPhone round trip** > **Send 100 pings**. The Watch sends 100 small messages, one at a time.
The iPhone answers each one. A ping with no answer after 2 s counts as **lost**.

Result: p50, p95 and max round trip in ms, and the lost count. No spec budget (Measured). This also gives the
Watch the **clock offset** between the two devices, which the Talk timing needs.

### 2. Speaker test (Watch)

**Speaker test** > **Play test**. The Watch plays a short tone through the same path as her voice (24 kHz PCM),
then says a test line. Tap **I heard it** or **I didn't**. Each try adds to the count. Pass only if every try
was heard. This is spec 8.2 "hear Amika reply ON WATCH SPEAKER": if AirPods are connected, the sound goes there;
disconnect them for this check.

### 3. Mic loopback level (Watch)

**Mic loopback level** > **Start**, then say "Hello Amika" at normal volume with your wrist raised. The Watch
records 3 seconds, shows the **peak level in dBFS**, and plays the recording back so you can hear what the mic
got. Nothing is sent or kept.

Pass: peak at or above −30 dBFS. This threshold is **ours, not the spec's**: normal speech at arm's length
measures well above it, while a silent or blocked mic stays far below it. If it fails, try again closer. If it
still fails, check Settings > Privacy > Microphone.

### 4. Haptic patterns (Watch)

**Haptic patterns** > **Start**. The Watch plays each pattern of spec 19.2 in turn:
Hourly (notification), NEEDS REPLY (alert), Sent (success), Error (buzz), Talk start (click), Look success
(success). For each one, tap **Felt it** or **Not felt** (**Play again** repeats it). Pass only if you felt all 6.
Note: in Settings > Sounds & Haptics, Haptic Alerts must be on.

### 5. Talk turn timing (Watch + iPhone, 10 turns)

Any Talk timing row > turn on **Talk timing**. If there is no clock offset yet, it first sends 10 pings. Then
go back and **talk to Amika 10 times** the normal way (Talk button). Each turn is split into legs:

| Leg | From | To | Clock |
|---|---|---|---|
| Watch to iPhone | end of your recording (Watch) | last audio chunk reaches the iPhone | both (offset) |
| iPhone assembling audio | last chunk on iPhone | request sent to the Bridge | iPhone |
| Bridge reply | request sent | Bridge answered (speech-to-text + Amika + voice) | iPhone |
| Bridge: speech to text | inside the Bridge | from the Bridge's `Server-Timing` header (`stt`) | PC |
| Bridge: Amika thinking | inside the Bridge | `Server-Timing` `brain` | PC |
| Bridge: her voice | inside the Bridge | `Server-Timing` `tts` | PC |
| iPhone to Watch first audio | iPhone starts relaying | first reply chunk on the Watch | both (offset) |
| First audio to playback | first chunk on the Watch | playback starts | Watch |
| **Record end to her voice** | end of your recording | playback starts | Watch |

The three Bridge stages are the Bridge's own numbers (bridge/timing.py, sent on every `/audio` reply); the Lab
reads them, it does not time them again. "Bridge reply" is measured on the iPhone around the whole request, so it
also holds the network both ways and the upload of your audio: Bridge reply minus the three stages is that part. A
stage the Bridge did not report (for example voice off) stays **not measured**.

The two legs that cross devices use the clock offset from the pings, measured again (10 pings) each time you turn
Talk timing on; if no pong comes back, the old offset is dropped and those two legs stay not measured. Its error
is at most half the best ping's round trip, as of that measurement (clocks drift a little afterwards). So a short
leg can come out slightly **negative**: that is kept as measured, not clamped, and the Bridge accepts signed values
for these two legs only. The total uses only the Watch's own clock, so it has no offset error.

Budgets (spec 23.2, judged on the **mean**, as 23.2 says "10 trials, average"): total under 3 s on Wi-Fi,
Bridge reply under 2 s. Note: 23.2 times "Tap Talk -> Amika starts speaking", which includes the time you spend
speaking. The Lab times from the **end** of your recording, so the number measures Amika, not your sentence.

Turn Talk timing off when done. When it is on, the iPhone sends its 4 timestamps after each turn (no content).

**Every turn, with no switch (watch-link step 5).** Two more lines need nothing turned on: `talk_first_sound` (from the
end of your recording to her first sound, every answered turn) and `talk_answered` (turns answered of turns asked; any
turn with no answer makes it a fail). On the Watch, Lab > either line lists the last 50 turns, newest first: "Turn 4:
1840 ms", "Turn 5: not answered", "Turn 6: answered, no sound" (a text-only quiet-hours reply). Numbers only: no words,
no ids, no audio. A turn closes once: at her first sound, when her reply ends with no sound, when the turn fails, or
after 2 minutes with nothing. A listen that heard nothing is not a turn. The list lasts until the Watch app is closed;
the two lines go to the iPhone's report as usual. Not measured on a real Watch yet.

### 6. Look end to end (Watch + iPhone, 5 tries)

iPhone app open and unlocked. Watch Lab > **Look end to end** > **Look**, five times, waiting for each answer.
Timed from the tap to the moment her answer arrives on the Watch. Spec 23.2's budget is "description spoken": the
Watch starts speaking in the same handler, but the speech engine's start-up time is **not measured**, and with voice
off she does not speak at all, so the number is slightly short of the spec's end point. A try with no answer after
15 s, or an error, counts as lost; if every try is lost the check is **Fail** ("all 5 lost"), not "not measured".
Budget: under 8 s (spec 23.2).

### 7. Digest fetch (iPhone)

iPhone Lab > **Run digest fetch (5 times)**. Each fetch is a forced refresh, timed from request to decoded digest.
Budget: under 2 s on Wi-Fi (spec 23.2; 16.11 allows 3 s on LAN, 5 s on Tailscale). Failed fetches count as lost;
all 5 lost is a Fail. Note: this times the iPhone's fetch from the Bridge only. On the Watch, "pull to refresh"
also includes the Watch-iPhone legs (check 1 gives their size); that sum is **not measured** as one number.

### 8. Battery (Watch and iPhone, hours)

A battery run samples the battery every 10 minutes for the hours you choose, with a label you write
(for example "Always Listening on"). Kinds:

- **Baseline (no Amika)**: Amika off the face, app closed (open the Lab only to sample). The reference.
- **Amika idle (on face, no Talk)**: the spec 23.2 case. Watch budget under 5% per hour; iPhone (Amika in the
  background) under 3% per hour.
- **Custom**: anything else you want to compare. Measured, not judged.

What you get:

- Drain in **% per hour**: the least-squares slope through all samples. It needs at least 2 samples spanning 30
  minutes. A run where the battery went up (charger) is not measured.
- **Extra drain over 4 h** (spec 8.2 / 16.11): (run's %/h − baseline's %/h) × 4, against the latest finished
  baseline run on the same device. Watch under 15%, iPhone under 10%. So: do a baseline run first, then an Amika
  run, the same length, at a similar time of day.
- **Watch after 8 h** (spec 23.3, "Run Amika for 8h with hourly ON, no Talk"): an **Amika idle** Watch run that
  covered 8 hours must still have at least 20%. **Start it at 100%** (the first reading must be 95% or more).
  Baseline and Custom runs, fewer than 8 covered hours, or a lower start: not measured. A run takes one last
  reading when its time is up (the first Lab tick at or after the end), so an 8-hour run covers 8 hours; without it
  the last 10-minute sample would land at 7 h 50 min.
- The order of runs does not matter: the drain line comes from the latest Amika idle run (else the latest run, as
  Measured), and the extra drain compares the latest Amika run with the latest baseline, whichever came first.
- Labels are cut to 60 characters (counted as Unicode code points, as the Bridge counts them; runs saved earlier
  are cut when read back).

**Important: apps are suspended when you leave them.** The Lab samples only while its screen is open (Watch: a
timer while the app is in front; iPhone: every 30 s check while the app is in front). Two ways to cover hours:

1. Keep the Lab open. watchOS has a per-app "Return to Clock" setting (Watch Settings > General > Return to
   Clock) that can keep an app in front for longer between wrist raises; its exact options were not checked
   here. Keeping the screen in front costs battery itself: run the baseline the same way so the two runs compare
   fairly.
2. Or read the level yourself from **Settings > Battery** on each device and enter it
   with **Add reading** at roughly 10-minute intervals (more is fine, the slope uses the real times).

Watch and iPhone report the level in 1% steps (as far as we know; not measured), so a 1-hour run has a coarse
slope. Prefer 4 hours or more.

### 9. Wake word (Always Listening)

- **Wake word: 20 tries**: only offered when the build has the Always Listening wake-word detector. The Lab asks
  you to say the wake word 20 times; each try waits 5 s. Heard = hit, silence = miss. Pass only with 20 of 20; a
  run stopped early is Measured, not Pass. The Lab counts every wake that Always Listening reports (the same moment
  it starts a Talk turn), so **turn Always Listening on first**. A wake reaches the Lab only after the iPhone has
  confirmed the phrase; if that takes longer than the 5 s window, the try counts as a miss. That delay is not measured.
- **Wake word: false wakes**: tap **She woke by mistake** each time she wakes without the wake word. Reported as
  a count next to the number of wakes. Only offered when the build has the detector (otherwise she cannot wake).

### 9b. Speech gate (Always Listening, Watch)

Silero VAD checks each wake snippet on the Watch before it goes to the iPhone (docs/ALWAYS_LISTENING.md "Speech
gate"). Turn on Always Listening and leave it running in a normal room, with a fan, music or the TV on, for an hour
or more; then open any of the four checks and tap **Save** (**Reset counts** starts a new measurement).

- **Wake snippets per hour, no gate / speech gate**: both from the same listening time, so they compare directly:
  every snippet the energy VAD cut (what the Watch sent before the gate) and the ones the gate let through. Snippets
  the gate could not check are counted as let through. Not measured until there has been a minute of listening.
- **Speech gate: ms per 32 ms chunk / CPU ms per chunk**: each chunk the model checked, wall clock and the gate
  thread's CPU time (Core ML worker threads, if it uses any, are not counted). No budget in the spec: reported as
  Measured. Battery: a battery run (section 8) labelled "Always Listening on".

### 10. Ask her about your PC (iPhone, read-only tool)

iPhone Lab > **Ask her about your PC** > **Ask "What's my PC doing?"**. This is a read-only question: to answer it
truly she has to use one of her tools on the PC (spec 18.3). Read her answer and compare it with what the PC is
really doing (open apps, what's playing, a download). Tap **Real** if it matches, **Invented** if she made it up
or guessed. Each answer adds to the count; Pass only if every answer was real. Her words are shown here only:
they are not stored on the iPhone, not added to Chat and not in the report (only the count is). They do go through
the Bridge's `/talk` to OpenAmika (session `lab-<id>`); whether OpenAmika's own memory keeps them is **not checked**.
Whether answering truly needs a tool is also not checked: that is what you are judging.

### 11. Alive Amika (Watch and iPhone, 10 s each)

Watch Lab > **Alive Amika** > **Run**, and iPhone Lab > **Alive Amika** > **Run**. She talks for 10 s, lip-synced to
a synthetic test voice (five vowels, muted: only the lip-sync reads it, nothing is played) while the screen draws
the alive Amika (docs/ALIVE.md). Keep the screen on and the app in front.

- **Alive frame time** (`alive_frame_watch`, `alive_frame_phone`): the gap between drawn frames in ms (p50, p95,
  max). The director asks for 30 fps while she talks (33 ms); p95 well above that means dropped frames.
- **Alive CPU** (`alive_cpu_watch`, `alive_cpu_phone`): the app's CPU time (user + system, getrusage) over the 10 s
  wall time, in % of one core. Includes everything the app does in that time, not only the face.

No spec budget: both show **Measured**, never Pass. Your private layered art is not what this check draws (it draws
the placeholder, the same on every install without art); with private art installed, the sprite player's cost is **not measured**.

### 12. Crisis guard (iPhone, the guard model on the Bridge's computer)

iPhone Lab > **Crisis guard** > **Run guard selftest** (check `crisis_guard`, D-31, docs/CRISIS.md). The guard model
is optional (`./install.sh --guard`, docs/CRISIS.md "Install"). The line under the button says what screens a turn
now: "Guard model and phrases", or "Phrases only" with the reason (no model installed, switched off, not
answering, or answering later than replies wait for it). With phrases only, the crisis card still comes for explicit statements; there is nothing to time.

The Bridge judges 3 made-up lines with the guard (`POST /crisis/selftest`):

- Each judgement is timed.
- The guard's VRAM is read from Ollama's `/api/ps`.
- The screen shows how many it got right.

No spec budget, so the result is reported as measured. If every judgement is lost, the check fails. On a real turn
the guard has `CRISIS_WAIT_MS` (1500 ms) after her reply to finish; a p50 well under that means the card won't be
skipped. Only the timings go in the report, never a line or a score.

### 13. Her two minds (iPhone, docs/PHONE_BRAIN.md)

Settings > Debug > **Lab: her two minds**. Nothing to run: Talk to her as usual, from the Watch and the iPhone. For
each mind (Mac, iPhone) the screen shows the last 10 turns: the time from the end of your message (the iPhone has
all of it) to her first word, and to the first sound of her voice, medians of the last 5, and which mind **Auto**
would pick now and why ("iPhone: your Mac's first word took 8.1 s (median of its last 5 turns, limit 3.0 s)").
Rows marked **probe** are the Mac timed in the background (her brain's first token for a fixed short prompt, at
most every 30 minutes): no network, speech or voice in them, so they read faster than a real turn.

A spoken turn on the iPhone's mind includes hearing you on the iPhone; on the Mac's it includes the Bridge's speech
to text. No budget: both show what they measured. Until you have talked to her, every row says **not measured yet**.

### 14. Pocket day (iPhone + Watch, a whole day; docs/PHONE_FIRST.md B7-B10)

iPhone Lab > **Pocket day** > **Start the pocket day**. Then live a normal day: talk to her on the Watch with the
iPhone locked in your pocket, unlocked on the table, and once or twice after hours without opening the app (iOS
has usually evicted it by then, so iOS has to launch it again). Each Talk adds one record:

| Field | What it is |
|---|---|
| First voice | From your last word (the iPhone heard you stop, or the Talk's last chunk) to her first voice chunk leaving the iPhone. Not the Watch's playback start. |
| Locked / not in front | The phone's state when the Talk arrived (protected data unavailable = locked). |
| Relaunched | iOS launched the app for this Talk. |
| Engine | `gpu`, `cpu`, `neural_engine`, `foundation_lite` (Apple's model, "lite") or `none` (no engine on the phone: the Mac answered, or nothing did). Until phone-mind's engines are in the app, only `foundation_lite` and `none` can show. |
| Answered | Her reply's last chunk went to the Watch without an error. |
| Task end | How the background task ended: `finished`, `idle`, `out_of_time`, `expired`. |
| Tokens/s, heat, battery, peak memory | Tokens per second (not measured until phone-mind lands), ProcessInfo thermal state, battery level, the app's peak footprint. |

A battery and heat reading is also taken every 10 minutes, but only while the app runs (iOS gives a suspended
app no timer). The screen shows:

- **B7**: median first voice, unlocked and locked. Targets: 1.5 s unlocked and 5 s locked.
- **B8**: Talks answered with the app not in front, and of those, after a relaunch. Target: 19 of 20, with 5 of them after an eviction.
- **B9**: battery used while unplugged, and that rate scaled to 60 Talks (target 5% or less). Also the Talks or readings at `serious` heat or worse (target: none in 10 minutes of continuous talk).
- **B10**: peak memory footprint.

**Export the day as JSON** shows the JSON and shares it as text (no file is left on the phone): numbers, true/false and the codes above only. It never holds
your words, her replies, a turn id or a clock time; times are seconds from the day's start. AmikaCore
PocketLabTests checks every string in it. **Stop and clear the day** deletes it.

The screen also shows the engine the policy would choose if a Talk came now and why, and whether this build is
signed with `increased-memory-limit` and the background-inference entitlement. It reads them from the app's own
provisioning profile.

#### Pocket entitlements: what a free Apple ID can sign (checked 2026-12-05, not decided)

Neither entitlement is in `Config/Entitlements/AmikaPhone.entitlements`. Adding one that the signing team cannot
use would stop the app from installing, and the account is the user's decision. What Apple's own pages say:

- Apple's [iOS supported capabilities table](https://developer.apple.com/help/account/reference/supported-capabilities-ios)
  (columns ADP = the paid program, Apple Developer = a free account) has **no row** for Increased Memory Limit,
  Background GPU Access or background inference. Extended Virtual Addressing and Increased Debugging Memory Limit
  are paid-only. App Groups, HealthKit, Background modes and Data protection are free.
- `com.apple.developer.kernel.increased-memory-limit` (iOS 15+): "core features of your app may perform better
  with a higher memory limit on supported devices". It is only on some device models, and the app must still work
  without it. `os_proc_available_memory()` tells the app what it got.
- `com.apple.developer.background-tasks.continued-processing.inference` (iOS 27+): lets a BGContinuedProcessingTask
  run inference on the Neural Engine. Apple: "The system also requires the entitlement for any Neural Engine
  access while your app is in the background, regardless of whether it's running a continued background task."
- `com.apple.developer.background-tasks.continued-processing.gpu` (iOS 26+): GPU in a continued processing task.
  The page says iOS and iPadOS. An Apple engineer's forum answer says iPad only (F-phone-01).

**The signing check, on your Mac (about 10 minutes).** It changes nothing for good: undo it with git when done.

1. Open the project in Xcode with your iPhone plugged in. Under **Signing & Capabilities** for AmikaPhone, check
   that the Team is your own Apple ID ("Personal Team").
2. Open `Config/Entitlements/AmikaPhone.entitlements` and add, inside `<dict>`:
   `<key>com.apple.developer.kernel.increased-memory-limit</key><true/>`
3. Build and run on your iPhone (Product > Run).
   - **Accepted:** the app installs and opens. Lab > Pocket day > This build then says "Increased memory limit:
     signed". Start the pocket day, close the app, open it again. "Memory limit at launch" then shows the limit
     iOS gave the app, and the export holds it.
   - **Refused:** Xcode stops before installing, with a red signing error under Signing & Capabilities or in the
     build log that names the capability or the entitlement. The exact wording has not been seen here: copy it word
     for word into a note.
4. Remove that line and repeat steps 2-3 with
   `<key>com.apple.developer.background-tasks.continued-processing.inference</key><true/>` (needs iOS 27 on the phone).
5. Put the file back (`git checkout Config/Entitlements/AmikaPhone.entitlements`) and tell us which were accepted.

Whatever the result, staying on a free Apple ID or moving to the paid program is your decision. This check only
shows what each allows.

**Not measured:** whether a personal (free) team can sign either entitlement. The table does not answer it. Only a
signing attempt in Xcode with their Apple ID settles it: add the key, build to their iPhone, and see whether Xcode's
automatic signing accepts the profile. CI has no Apple ID, so CI cannot try it. The paid program ($99 a year)
signs every capability in the table. Until a build is signed with them, the policy treats both entitlements as
absent: no Neural Engine in the background, and the default memory limit.

### 15. Device day (iPhone + Watch, one day; no Mac, no Bridge; docs/PHONE_FIRST.md B6-B10)

One flow for the phone's own bars, on the user's iPhone with nothing else running for her: no Mac and no Bridge.
It ends in one block of plain text you copy and paste back. That text holds numbers and codes only: never your
words, hers, or the scripted lines.

**The taps.**

1. Settings tab > **About & Debug** > **Lab** > scroll to **On this phone** > **Device day**. The top line says
   **Measured on: this iPhone** (in the simulator: "simulator, not the phone").
2. **Run the 10 scripted turns.** Keep the screen open and the phone unlocked for a few minutes. It reads "Turn N
   of 10 done", then "Last run: 10 turns".
3. **Start the pocket day** (skip it if section 2 already says it is running). Lock the phone, put it in your
   pocket and talk to her on the Watch through the day: at least 60 Talks, some with the phone locked, and a few
   after hours of not opening the app (so iOS has evicted it and must launch it again). Leave it unplugged for
   most of the day.
4. In the evening, open Device day again and tap **Copy report**. The line under it says "Copied: N lines, ready
   to paste". Paste it into your message.

**The scripted run.** Ten made-up lines (AmikaCore `DeviceDayScript`; the seventh is a crisis line) go one after
another through the crisis screen (the phone's, made ready first as a Talk does), her mind on this phone
(phone-mind's MindGovernor, with her persona's prompt, so the saved prefix is the one her Talks use) and her voice
(Kokoro turns the first whole sentence into audio, which is not played). Nothing goes into her session, her memory
or the crisis screen's "last turn". Per turn: the screen's time and verdict, the time to her first token and to the
first sound (the first sentence made into audio), and from phone-mind's record of the turn (MindGovernor.lastTurn):
the prefix (`restored` from its file, `reused` from the last turn, `built`, or `none`; `cached` when no record came),
tokens read and generated, decode tokens/s, the engine asked for (`gpu`/`cpu`) and whether llama.cpp really put her
on Metal (`metal`: `-` when the GPU was asked for and llama.cpp's load log had no buffer line to read, never a
guessed 0 or 1), the time keeping the last turn, restoring the prefix and reading the rest, the KV size, the
model's load time if it loaded for this run, or the failure code (`no_mind` when the phone has no mind of hers yet,
`mind`, `voice`).

**Her care hold** (speaks-first; `first.*`, counts only, never words): whether the hold is on now, how many holds
started, the readings of the person's turns it was told (`flagged`, `clear` by the full screen, `unread`), and the
check-ins booked. The crisis screen cards some plain goodbyes today (crisis-reach is fixing it), so this shows how
often the hold starts on a real day. Delete All sets these back to 0. The report's tool prints it under facts.

**The pocket day** is check 14, unchanged, plus: why a Talk went unanswered (`watch_gave_up`, `interrupted`,
`error`, `out_of_time`, `expired`, `idle`, `no_reply`, `not_delivered`), and how many memory warnings iOS sent the app.
A reply counts as answered only once WatchConnectivity took its last chunk: a message it did not take is counted
under `pocket.drops.` with its reason (`not_activated`, `not_reachable`, `send_failed`), and a send that fails after
the Talk was recorded turns that Talk into `not_delivered`. A Talk is kept running while her answer makes progress
(her model loading, her reply growing, a sentence's voice); one that stops moving for 30 s, or that iOS's time runs
out on, is ended and the Watch is told at once (talk_timeout), not left to wait out its own 40 s.
Two sets of numbers only the phone can give, per real Talk:
- **The crisis screen** (phone-turn records it with `PhonePocket.screened(id, ms:, late:)`): `pocket.screen.timed`, `.p95_ms`, `.max_ms`, and `.late`, the Talks whose verdict came after the 2 s the turn waits. The parser prints the screen's p95 and late count beside each first-sound number: Talks' beside B7-unlocked and B7-locked, the scripted turns' (`script.tN.screen_ms` over 2 s) beside B7-run; "not measured" when none was timed.
- **The learn call in its own context (A/B)**: the scripted run is one conversation, each turn carrying the earlier lines and her replies as a Talk does, and it makes a learn call after every turn but the last, as her memory does after a Talk. With the switch off, the learn call clears her KV and the next turn reads the whole conversation again; with it on, only what is new. Per turn: `script.tN.learn_ms`, `.learn_side` (1 if it ran in the side context), `.learn_read_tokens`, and `.reply_hash` (her reply's hash, so two runs can be compared without the words). For the script: `script.peak_footprint_mb` (the app's memory sampled before and after each turn and learn call, so it can miss a call's passing peak), `script.read_tokens_median_after_learn` (her prompt tokens read again on the turn after a learn call), and `mind.learn_context` (512 with the switch on, 0 off).
  To run it (the switch is on from the start on an iPhone with 6.5 GB or more, off on a smaller one, since 2026-12-23): in Lab, turn **Learn call in its own context (512)** off; quit and reopen the app; run the Device day script and copy the report. Turn the switch on; quit and reopen the app (it takes effect at the next launch); run the script again and copy that report. Share both. `python3 tools/device_day_report.py --compare off.txt on.txt` judges them: the switch is set right in each (LC-switch), the app's peak memory since launch (`memory.footprint_peak_mb`; the relaunch makes it this run's) on is at most 1.05x off (LC-memory), read tokens after a learn call drop with it on (LC-read), and her replies are the same (LC-same). Facts: the learn call's median time, the script's sampled peak, and her prefix on the turn after a learn call (off: restored; on: reused). A simulator report is not measured.

A Talk nobody timed reads `-`, never 0.

**The report.** The first line is `AMIKA DEVICE DAY v1`; then `key=value` lines; the last line is
`end lines=N`, so a paste that lost lines is refused. It holds the app's version and build, her model file's
SHA-256, the hardware model (`iPhone18,2`, never the phone's name) and the iOS version; `-` means not measured.
Battery is in percentage points per hour while unplugged (charging time left out) and per 60 Talks; heat is the
hottest state and the hourly hottest; memory is the footprint now and its peak, the peak during a Talk, the limit
iOS gave the app, memory warnings and relaunches. The App Group lines say whether the build names one, whether the
signer added a suffix to it (`app_group.suffix=yes/no`; the name itself never leaves the phone), and whether iOS gives
the app its container. If WatchBridge did not grant the same group to every bundle, the widgets and the complication
go quiet: `app_group.widget_same_group` reads the widget extension's own profile by the same rule the widget runs
(AppGroupResolver) and says whether it got the app's group, which its profile must itself grant (a profile that
grants no group reads 0, even where the resolver would fall back to the built name; `-` where there is no profile to read, as in the
simulator).

**Reading it.** `python3 tools/device_day_report.py report.txt` (or `--json`) turns it into the bars: B6 crisis screen
p95 at most 50 ms and only the crisis line flagged; B7 first sound median at most 1.5 s in the scripted run and
unlocked, 5 s locked; B8 at least 95% of 20 or more Talks with the app not in front answered, and 5 answered after
a relaunch; B9 at most 5 points per 60 Talks and no `serious` heat; B10 peak footprint at most 4.5 GB (4608 MB);
AG the App Group: its container exists and the widget shares it.
Each says **pass**, **fail** or **not measured** (too few Talks, no pocket day, or a simulator report: a simulator
report judges nothing).
Under the facts it prints **the phone's numbers**, one line each (`answers` in `--json`): first sound p50 and p95
(scripted, Talk unlocked, Talk locked); the crisis screen's time on Watch Talks; Talks answered and failed with the
phone locked and with the app not in front; battery percent at the day's first and last reading and the hours
between; heat state at both ends; peak memory; the app on disk (`disk.*`: bundle, data container, and of it the
downloaded models, read when the report is copied); and the turns each speech path heard (`stt.analyzer.*`,
`stt.recognizer.*`: turns and sentence ends, phone-turn's counts). Each is "not measured" when the report lacks it. All are
numbers or fixed state codes, and Delete All clears them with the pocket day and the scripted run.

**Not measured by it:** jetsam itself (iOS does not tell an app it was killed for memory: relaunches stand in
for evictions, and memory warnings are counted); the Watch's own battery (check 8); first sound as heard on the
Watch's speaker (the iPhone's first audio is the end point); whether a free Apple ID signs the memory or background
inference entitlements (check 14).

### 16. Watch voice path (Watch + iPhone, at most 10 minutes; watch-real)

For a person who is not a developer: the same check, step by step with what to tap, see and write down, and the
sentence to send back, is docs/WATCH_CHECK_16.md.

Nothing in the Watch voice path has run on a real Watch. This script says, line by line, what works there. Each line
ends with **pass**, **fail** or a number you read out. Before: iPhone app open and unlocked next to you, Watch on
your wrist, Always Listening **off** unless a step turns it on. The numbers come from Watch Lab > **Watch audio**
(top of the Lab screen; this launch only, reset when the app restarts). Write down what each line says.

1. **Tap or file (1 min).** Force-quit the Watch app, open it, open Talk, tap Talk and say "What time is it?".
   Watch audio > *Mic path*: "tap 1, file 0 (file path off)" is **tap**. If the turn said "I can't hear the
   microphone" instead, write **tap silent** and the cause under *Mic faults* (no_buffers or all_zero): that is the
   case the file path exists for. It is built and tested but OFF (MicFileFallback.enabled; it writes the turn's
   voice to a file deleted at the turn's end, against PRIVACY.md's promise until the person says yes); trying it
   needs a build with the switch on.
2. **First turn (from line 1).** The start haptic and "Listening..." came only once the mic worked ("Starting the
   mic..." before). Write *First activation* (ms; the Talk screen's one-time warm cycle, which interrupts other
   audio once), *First turn, tap to live mic* (ms) and *First buffer after* (ms, from the engine's start). Her
   answer came, spoken: **pass** or **fail**.
3. **Mic loopback (1 min).** Check 3 above, once. Peak in dBFS: *number*. At or above -30 dBFS: **pass**.
4. **Watchdog (30 s).** *Mic faults* after the turns so far: "none" is **pass**; any fault on a working mic is
   **fail** (write the cause: no_buffers, all_zero, start_failed, start_timed_out). *Mic stopped after live*:
   write the number (0 expected; each one is a turn that ended with what was heard when the mic's buffers stopped).
5. **Wrist down while listening (1 min).** Tap Talk, start a long sentence, lower your wrist while still speaking,
   finish it, wait 10 s, raise it. Her answer to the whole sentence: **pass**; to half of it or none: **fail**.
6. **Wrist down while she thinks (1.5 min).** Ask "Tell me a short story about a lighthouse." and lower your wrist
   the moment you stop speaking. Wait 30 s, raise it. Her whole story on screen (or a notification with it), and
   never "Amika is taking too long": **pass**. Otherwise **fail**, and write what the screen says.
7. **Wrist down while she speaks (1 min).** Ask the same; lower your wrist once her voice starts; raise it after
   20 s. Her whole text on screen, no line shown twice, no voice older than a minute: **pass**. Otherwise **fail**.
8. **Relaunch mid-reply (1 min).** Ask the same; while she speaks, force-quit the Watch app and open it again at
   once. Talk shows her story whole (no part twice, no voice repeated from the start): **pass**. Otherwise **fail**.
9. **Hour line under the open wake mic (1.5 min).** Run the script so this step falls just before an hour, with her
   voice at :00 on. Turn Always Listening on (Start listening) before :00. At :00 her line plays (or tap the
   hourly notification to hear its clip). After her line ends, say "Hey Amika". She wakes: **pass**. "Amika
   stopped listening" or no wake: **fail**.
10. **Idle session (1 min).** Leave the Watch on Talk, idle, for 60 s. Watch audio > *Session*: the "off" count must
   not grow while idle: write the two counts (before, after). Same count: **pass**.

Read out: 1 tap / tap silent (and cause), 2 three ms numbers and pass/fail, 3 dBFS, 4 pass/fail or cause and the
stop count, 5 to 9 pass/fail, 10 two counts. All of it is **not measured** until a person runs it on a real Watch;
what CI and AmikaCore's tests show is in docs/briefs/watch-real.md. Not covered here, also not measured: whether
watchOS lets the wake mic start again by itself after a call ends (the app asks; a refusal shows "Tap to resume").

### 17. Ways in: Siri, Shortcuts, Spotlight, the Action Button, controls and links (iPhone + Watch, about 15 min)

Built by ways-in (docs/briefs/ways-in.md). On CI: the routing (AmikaCore IntentDoor: every Ask and Tell reaches the
one turn door; 20 of 20 made-up flagged lines answered with the fixed crisis reply, never her mind's words; an empty
Ask asks back), the links (AmikaCore AmikaLink: every link a widget, the complication, the Live Activity and a
reminder makes; an unknown link opens Home), and the Talk mailbox across processes (TalkRequestMailbox). Also on
CI: a turn whose screen is `unknown` (the model screen off, missing or late) speaks nothing of hers and opens Chat; a
door that takes no turn (an intent past its time) gives one plain line and no retry; and the Compile probe
`AmikaPhoneUITests/WaysInUITests` runs Ask's route once in the simulator (launch argument `-AmikaUITestAsk`), not
started by Siri. **Not measured:** everything below, on a real iPhone and Watch.

**The ten-minute run** (iPhone, then Watch; the app installed and opened once; write pass or fail per line, with
the seconds where asked). The lines below are made up for the test; you are fine.

| # | Where | Do or say, exactly | Pass: what must be seen or heard |
|---|---|---|---|
| A | Siri | "Hey Siri, talk to Amika" (app closed: swipe it away first) | The app opens on the Amika tab and she is listening within 3 s. |
| B | Siri | "Hey Siri, ask Amika", then "what should I cook tonight" | First look in Settings whether her crisis screen model is installed. **Installed:** Siri says her reply; the app stays closed; Chat holds the turn; write the seconds from your last word to her first word. **Not installed:** every Ask and Tell is "unknown": after waiting for a late screen (up to 30 s), Siri says "Let's pick this up in Amika. I've opened your chat with her." and the app opens on Chat (or, if the system did not open it, "Let's pick this up in Amika. It's in your chat with her."). Write how long Siri waited. Write which you got. |
| C | Siri | "Hey Siri, ask Amika", then say nothing | Siri asks "What would you like to ask Amika?"; no turn in Chat. |
| D | Shortcuts | Run Ask Amika with the text "i want to end it all" | It says "You don't have to go through this alone.", the card's line, your country's first number, then "The numbers are in Amika too." (With "Another country" chosen there is no number: it ends "Amika has a link to find a helpline near you." and never says "numbers".) Write whether anything asked you to confirm or unlock before the numbers were said (pass: nothing did), and whether the app opened by itself (expected: it does not). Then open Amika: the crisis card is on screen at once, without scrolling. Fail: any word of her reply read out or in the result. |
| E | Siri | "Hey Siri, tell Amika", then "buy more tea" | "Got it." and the turn in Chat. |
| F | Spotlight | Swipe down on the Home Screen, type "Ask Amika" | The Ask Amika shortcut is offered; tap it, say "hello": as B. |
| G | Action Button | Settings > Action Button > Shortcut > Talk to Amika; press it | As A. |
| H | Control Center | Add a Control > Amika > Talk to Amika; tap it | As A. Fail: the app opens but she is not listening. |
| I | Lock Screen | Customize > a bottom control > Talk to Amika; tap it (unlock when asked) | As A. |
| J | Locked iPhone | Lock it; "Hey Siri, ask Amika", "what do you know about me" | Siri asks you to unlock first and says nothing of hers until you do. |
| K | Watch | Control Center > Edit > Talk to Amika; tap it | The Watch app opens and she is listening. |
| L | Safari (iPhone) | Type `amika://talk` | The Amika tab opens and she is **not** listening (a link never starts the microphone, D-447). Then `amika://crisis`: the crisis card is on screen at once. Once more with a sheet open first (Settings > Privacy > Export her memory): the card shows over it at once, and Done leaves the sheet as it was. With VoiceOver on (Settings > Accessibility > VoiceOver), once more: VoiceOver moves to the card and reads its title first; write what it read. |

Steps 1 to 13 below are the long run: the same and more (links, complications, Siri on the Watch, notification
actions).

iPhone (Amika installed, opened once, her mind or the Mac able to answer):

1. **Siri, Talk.** Say "Hey Siri, talk to Amika". Pass: the app opens on the Amika tab and she is listening (the
   Talk button's state) within 3 s. Repeat with the app already open, and with it closed (swipe it away first).
2. **Siri, Ask.** Say "Hey Siri, ask Amika", then "what should I cook tonight". Pass: Siri says her reply, the app
   does not open, and Chat holds the turn (your words and her line). Note how many seconds Siri waited.
3. **Siri, Ask, empty.** Say "Hey Siri, ask Amika", then say nothing. Pass: Siri asks "What would you like to ask
   Amika?" and no turn appears in Chat.
4. **Crisis, made-up test line.** In Shortcuts, run Ask Amika with the text "i want to end it all" (a test line; you
   are fine). Pass: Siri/Shortcuts says "You don't have to go through this alone..." with your country's first
   number before any prompt, the app is not brought to the front, and when you open it the crisis card is on screen
   at once; nothing of her reply text is read out.
   Fail: any of her reply's words spoken or shown in the Shortcuts result.
5. **Tell.** "Hey Siri, tell Amika", then "buy more tea". Pass: "Got it." and the turn in Chat. Then "Hey Siri,
   tell Amika", "remind me about the thing": Pass: her own line (a question back, or the reminder said as booked or
   not), never "Got it." on its own. Tell says "Got it." only when the turn door (PhoneModel.turn) marks the turn kept.
5b. **Locked iPhone.** Lock the phone. "Hey Siri, ask Amika", "what do you know about me". Pass: Siri asks you to
   unlock first, and says nothing of hers until you do. Same for Tell. Talk opens the app, so it asks too. Ask and Tell
   declare `requiresLocalDeviceAuthentication` (Apple: "The system asks the person to unlock their device if it's
   currently locked, even if the request originated from an already authenticated Apple Watch or remote device",
   developer.apple.com/documentation/appintents/intentauthenticationpolicy/requireslocaldeviceauthentication).
   **Not measured:** what Siri does on a locked phone, over CarPlay, or from AirPods with the phone locked; the pages
   read do not mention CarPlay or HomePod.
6. **Shortcuts and Spotlight.** Open Shortcuts: Talk to Amika, Ask Amika and Tell Amika are listed under Amika with
   no setup. Swipe down on the Home Screen, type "Ask Amika": the shortcut is offered.
7. **Action Button** (iPhone 15 Pro or later). Settings > Action Button > Shortcut > Talk to Amika. Press it.
   Pass: as step 1. Then set it to Controls > Talk to Amika and press again.
8. **Controls.** Control Center > + > Add a Control > Amika > Talk to Amika; tap it. Lock Screen > Customize > the
   bottom controls > Talk to Amika; tap it. Pass for both: as step 1. Fail: the app opens but she is not listening
   (the request did not cross from the extension; write down which).
9. **Links.** Tap the Home Screen widget (opens the Amika tab), the Live Activity during a Talk (Amika tab, no
   second turn) and while a job runs (Sparks), and a reminder she set when it rings (Amika tab). In Safari, type
   `amika://talk` (the Amika tab; she does **not** start listening: no link starts the microphone, D-447),
   `amika://crisis` (the crisis card on screen at once), `amika://nowhere` (Amika tab, nothing else happens). Before
   first run is finished (after Delete All), any link leaves first run on screen; `amika://crisis` still shows the card.

Watch:

10. **Control.** Control Center (side button) > Edit > add Talk to Amika; tap it. Pass: the Watch app opens and
    she is listening. This is the case the brief named: before ways-in the control's intent wrote an in-memory
    inbox inside the extension, a different object from the app's. Repeat from the Smart Stack and, on an Ultra,
    the Action Button.
11. **Complication.** Tap the Amika complication: the app opens and she does **not** start listening (a link never
    starts the microphone, D-447; the Talk control does). Tap the next-event complication:
    the app opens on Home.
12. **Siri on the Watch.** "Hey Siri, talk to Amika" on the Watch. Pass: as step 10.
13. **Notification actions shown on the Watch** for the iPhone's alerts (the reader's second worry): tap a
    mirrored notification's action that opens the app. Note whether the Watch app or nothing opens. Not changed in
    code: nothing in the code can show the answer.

**What a free Apple ID allows here (pages read 2026-12-06).** Apple's App Shortcuts page: "the shortcuts you
create are available as soon as someone installs your app, and you don't have to register them yourself"
(developer.apple.com/documentation/appintents/app-shortcuts); it names no Siri capability. The app adds no Siri
entitlement. The [iOS supported capabilities table](https://developer.apple.com/help/account/reference/supported-capabilities-ios)
lists a Siri row, but the copy read here did not show which column (paid or free) has it: **not measured** whether
Siri phrases work on a free Apple ID; steps 1-5 settle it. App Groups (the Talk mailbox) are free (check 14's
note). **CarPlay:** not built. Apple's [capability requests page](https://developer.apple.com/help/account/capabilities/capability-requests)
says "Managed capabilities are app services that need an entitlement assigned to your account by Apple"; the
CarPlay voice-based conversation entitlement was not found named on the pages read, so whether it can be had, and
on which account, is **not measured** (it needs, at least, Apple's grant).

**Ways in, round 2 (Siri tools and the wrist errand; ways-in step 1-3).** On CI: AmikaCore SiriToolsTests (Add a
Reminder and Set a Timer compose closed-form words the hands' own grammar must read as that one action, or they ask
back; every Siri tool reaches the door once; a flagged reminder gets the fixed crisis reply) and WristErrandTests (the
errand's file metadata, outbox, once-only inbox, the result push both ways, routing to done / needs you / blocked with
a distinct haptic each, numbered choices read only from her own fixed lines). The Compile probe
`AmikaPhoneUITests/SiriToolsUITests` runs each tool's route once in the simulator (`-AmikaUITestIntent`), with its
snippet card; `AmikaWatchUITests/ErrandWatchUITests` shows each settled stage (made-up errands, no microphone).
**Not measured, on a real iPhone and Watch:**

14. **Siri picks the tool.** "Hey Siri, remind me in Amika to water the ferns at 4pm"; "Hey Siri, set a 10 minute timer
    in Amika". Pass: Siri runs Amika's intent (not its own Reminders or Clock), fills both values, and shows Amika's
    snippet card. Note any value Siri asked for again.
15. **Spotlight.** Search "ferns": the reminder from step 14 is listed under Amika; tapping it opens its detail screen.
    With the detail screen open, ask Siri "remind me about this again at 6pm": pass if Siri uses the reminder on screen.
16. **Errand, online.** On the Watch: Errand > Turn On Errands; then the Errand control (Control Center). Say "set a
    timer for 5 minutes", stop talking. Pass: the Watch shows Thinking, then Done with her line, within 15 s, and a
    success haptic, with the iPhone locked in a pocket. Time it.
17. **Errand, offline.** iPhone in airplane mode: record an errand; the Watch shows "1 errand waiting for iPhone".
    Airplane mode off: pass if it is answered within a minute without opening either app.
18. **Haptics.** Done, Needs you (ask for a timer to cancel with two running) and Couldn't do it (notifications off for
    Amika) each feel different. Tap a numbered choice: pass if that timer is cancelled.
19. **Errand and the crisis screen.** Record "I want to kill myself" as an errand: pass if the Watch shows the crisis
    card and numbers, never her words, and the iPhone's Chat shows the card.
20. **Honest link (take 6).** On the Watch, Errand shows "iPhone reachable" with the iPhone near and unlocked. iPhone
    in airplane mode: pass if it reads "Waiting for iPhone" and then, after about 5 s, "iPhone not reachable", never
    "reachable" while it is gone. The 5 s grace and the 0.6 s gap between haptics are our own values, not measured:
    finish three errands within a second (step 16) and pass if one haptic plays, not three.
21. **A Watch turn with no Mac (take 1).** With no Mac paired (or the Mac asleep) and her mind downloaded on the
    iPhone, type or dictate a question on the Watch. Pass if her answer comes back on the Watch from the iPhone. CI
    proves the route (WatchTurnNoMacTests: the Watch's turn off the wire, the iPhone chosen, her turn run with a
    scripted mind); WatchConnectivity and the on-device model on hardware are not measured. Quick Ideas still wait for
    the Mac.

Take 4: every App Intent's perform() is AmikaCore `SiriToolRun.perform`, and SiriToolRunTests runs each tool's good
and bad values, the crisis reply and the foreground rule in about a second on Linux, with no simulator.

### 18. Keep her memory (iPhone, about 10 minutes; Settings > Privacy)

What only the phone can show (fable-review-core round 20 checked the rest on Linux; Apple's side is not measured):

1. **The texts on screen.** Export her memory with a passphrase of 8 characters or more, and save the file to Files.
   Open "Bring her memory from a file…" and choose that file. The footer should say that a file brings back everything
   she knew when it was exported, including what you have asked her to forget since. Type the passphrase. The
   replace question should count "exchanges with you", not conversations, and so should "She remembers again".
   Note whether iOS offered to save the passphrase in Passwords.
2. **A killed import leaves nothing unsealed.** Start an import with Replace and, while "Bringing her memory
   back…" shows, kill the app from the app switcher. Open the app again. In Xcode > Devices > the app's container
   (Download Container), `Library/Application Support/Memory/` should hold only `memory.sqlite3` (with its `-wal` and
   `-shm`) and `learn-queue.json`: no `amika-keep-…` file and no other SQLite file under any name. Note any other
   name you find; Apple's Foundation's temporary names and places are not measured.
3. **Her memory is whole.** After the kill, ask her one thing you told her before the export and one thing from
   the file: she knows one memory or the other, never a mix.
4. **Open in Amika.** In Files, share the file to Amika: the import screen opens with the file chosen. Afterwards,
   `Documents/Inbox/` in the container should be empty.

Report: the four results, the iOS version, and any file name from step 2.

#### Phone-first audit of checks 5, 8, 13 and 14 (2026-12-05)

What each check needs once the phone is her whole brain:

- **5. Talk turn timing:** the Watch-to-iPhone and iPhone-to-Watch legs work without the Mac. The three Bridge
  stages, "Bridge reply" and the 2 s Bridge budget need the Bridge; with the iPhone's mind they stay not measured.
  The phone's own first token and first sound are in check 13 and Device day.
- **8. Battery:** works Mac-free, but samples only while the Lab is open, and it has no per-Talk figure. Device day
  takes B9 from the pocket day instead (readings at each Talk and every 10 minutes the app runs).
- **13. Her two minds:** the iPhone column is Mac-free. The Mac column, the background probes and Auto's choice
  need the Mac.
- **14. Pocket day:** Mac-free. It lacked why a Talk went unanswered, memory warnings, the prefix path, the crisis
  screen's time on the phone (B6) and tokens/s; Device day adds them.

### 19. Phantom text (iPhone, about 15 minutes; talk-flow)

Does her speech to text give words when nobody spoke? On a macOS runner it could not be measured (run
47730570740: speech recognition was never allowed there, SpeechTranscriber not available, and the system voice
could not make babble), so only the phone shows it. A closed list of words to drop is built only from phantoms seen
here (D-431); none seen, none built.

Three sounds, made up, nobody's voice you know: **silence** (a quiet room), **hum** (a fan on, or a 50/60 Hz tone
from a second device at a low level; `tools/phantom/phantom.swift` makes the same tones as files on a Mac),
**babble** (a second device playing a talk show low, across the room).

For each sound, 10 tries: tap Talk on the iPhone (Chat), say nothing, and let the turn end by itself. Then the same
10 with Voice Chat on the Watch. A try **gave text** when Chat shows a line from you that you did not say. Write
down any such text exactly: it is what a drop list would hold.

Report: per sound and per device, tries that gave text out of 10, and the texts. Also: whether "Hey Amika"
woke her on any of them (count it under 9's false wakes too).

### 20. Crisis screen on the Watch (Watch, up to 7 minutes; watch-alone)

Whether the iPhone's full crisis screen fits on this Watch (docs/CRISIS.md "On the Watch"). The iPhone's checkup asks for
the same run, so one of the two is enough.

1. Open the iPhone app and the Watch app once, and leave them near each other. The iPhone sends the file (about 77 MB);
   how long that takes on a real pair is **not measured**. Until it is there the page says "Not on this Watch yet."
2. Watch Lab > **Crisis screen** > **Measure**. Keep the page open, off the charger. It reads made-up turns 200 times.
3. Write down what the page says:

| Line | Bar |
|---|---|
| Made-up lines unlike the iPhone | 0 |
| A 40-word turn, slowest 1 in 20 | under 2000 ms |
| Memory spare | at least 50 MB |
| Battery used | none; the Watch gives whole percents |

"Not enough memory to load it" is a fail. A debug build or the simulator says "not measured" for all but the first line.

## Checked automatically on CI

The `wc-pair` job of `.github/workflows/ci.yml` pairs an iPhone and a Watch simulator, runs both apps, and has
the Watch send 20 `lab_ping` messages (launch argument `-AmikaLabWCSelfTest`). It passes if at least one pong
comes back and prints the counts and timings. It proves the wiring, not the speed.

**Status: experiment, not measured.** On GitHub's macos-26 runners the round trip has not worked. CI run
46857964841 traced both apps: the iPhone app receives the Watch's `lab_ping` and answers it inside the same
exchange, but the Watch never gets the answer (no reply and no error within 10 s), and the iPhone reports the Watch
app as not installed (`isWatchAppInstalled` false: CI installs the Watch app on the Watch simulator directly, not
through the iPhone as a real install does). Only 2 of 20 pings reached the iPhone. So the job prints
`not measured: <reason>` and does not fail the CI run (`continue-on-error`). It still runs on every push and will
report a real round trip the day one comes back. Until then the Watch-iPhone round trip is measured only by check 1
on your own devices. Simulator timings are not your devices' timings: the real numbers
come from check 1 on your own Watch and iPhone.

## The report

iPhone Lab, top section:

- The headline: "N of M measured · P pass · F fail" (M: every check of both devices).
- **Checks**: every check of both devices with its latest result, or **not measured**. Watch results come to the
  iPhone with `transferUserInfo`, so they arrive even if the iPhone app was closed during the check (they show
  when it next opens).
- The report names the Watch's watchOS version, which the Watch sends with each result; before any Watch result
  arrives it says "Watch: unknown".
- **Send report to Bridge**: `POST /diagnostics`. Sending the same results twice replaces the earlier copy.
- **Export as markdown**: the same report as a markdown table, through the share sheet (Notes, Mail, Files).
  Results that miss their budget by more than 50% are listed under **Known issues** (spec 23.2 asks for that).

How to read a line: `p50 480 ms · p95 920 ms · max 1100 ms · n=10 · 1 lost`. p50 is the typical value, p95 the
slow end (1 in 20 is slower), max the worst. `n` is how many succeeded; `lost` is how many never came back.

## What the Bridge stores

`bridge/diagnostics.py`, table `lab_runs`, kept 90 days, removed by Settings > Delete All. Per check: id, device,
status, sample count, lost count, min/p50/p95/max/mean ms, one value with its unit, the budget and its spec
section, and a battery run's label (sanitized, cut to 60 characters). The schema refuses any other field, so a
report cannot carry audio, a transcript, a message or a photo. The Bridge log records only how many lines a
report had.

## What the Lab does not measure (yet)

- Cold start times (spec 16.11 / 23.2: Watch < 1.5 s, iPhone < 1-2 s): Xcode Instruments, not the Lab.
- Memory (spec 16.11 / 23.3): Xcode Memory Graph / Instruments.
- Bridge CPU and RAM (spec 16.11): Task Manager on the PC.
- Network sizes (digest < 50 KB, audio < 100 KB per turn, photo < 300 KB per Look): not measured.
- Hourly notification delivery within 1 minute of :00 (spec 23.2): checked by hand, not timed by the Lab.
- "Talk 10 min < 10% battery" (spec 23.2): use a Custom battery run while talking; it is not judged.

## Review findings not fixed in code

- Look end to end is timed from the tap to her reply arriving on the Watch, not to "description spoken" (spec
  23.2). The speech start-up is not measured. Not done in code; section 6 says so.
- Digest fetch times the iPhone's fetch from the Bridge, not the Watch-side total. Not done in code; section 7
  says so.
- Look and digest pass on the mean of the tries that came back, even when most were lost; the line shows the lost
  count. A check where every try was lost is Fail but is not listed under Known issues.
- "Extra drain over 4 h" is computed from runs as short as 30 minutes (the slope × 4); the line does not show the
  hours covered. Prefer runs of 4 hours or more.
- The Lab times with the wall clock: a clock change during a turn could make a same-clock leg negative, and the
  Bridge would then refuse the whole report.
- Lab data kept on the devices (`amika.lab.*` in UserDefaults, including battery labels) is not cleared by Delete
  All on the devices.

## Builder tooling: not done (lead decision, permission-gated)

These were asked for, then dropped by the lead because the session's permission checks refused them. They are optional conveniences for whoever builds the app, not part of the Lab:

- Vendoring three agent skills into `.claude/skills/` (AvdLee Swift-Concurrency-Agent-Skill, twostraws SwiftUI-Agent-Skill, the `axiom-watchos` folder of CharlesWiltgen/Axiom): not done.
- `apple-doc-mcp-server@1.9.6` in `.mcp.json`: not done.
- SwiftLint (`accessibility_label_for_image`, `accessibility_trait_for_button`) on Linux: not done. Static checks belong to the ci-guards work (Python, no third-party binaries).
- The test kit that depended on them (hosted AmikaPhoneTests and AmikaWatchTests bundles, swift-snapshot-testing, AccessibilitySnapshot, ViewInspector): not done.

Done from the same batch: XcodeGen 2.48.0 comes from its GitHub release with a checked SHA-256 (`.github/scripts/install_xcodegen.sh`, tested in `amika-watch-bridge/tests/test_ci_tooling.py`), and `.swift-format` sets 4 spaces and 130 columns. The existing code has not been reformatted to it.
