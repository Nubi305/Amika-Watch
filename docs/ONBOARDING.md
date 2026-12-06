# First run and Demo Mode (piece `onboarding`, spec 16.2, 16.15, 19.3, 20.2, 20.3)

Source: `docs/briefs/onboarding.md`, `docs/SPEC_STATUS.md` 2.7; reordered by `docs/briefs/easy-setup.md` (below).

## Easy setup: the order now (docs/briefs/easy-setup.md)

Once the app is on the iPhone, one guided path goes from first launch to her first real reply, with no Mac and no
trip into Settings. The Mac is an optional step near the end.

1. Welcome. 2. Before we start (the disclaimer).
3. **Her mind**: "Her mind is a 2.5 GB download. It needs Wi-Fi unless you allow cellular.", then the licence.
   Nothing is requested before the tap (D-290). Download (with "Allow cellular") or Later. There is no Demo Mode
   button on this step: Later is the way on. A free-space check runs first: short of room, Download waits and the screen says how
   much to free (her file plus 1 GB to spare), with "Check again". From here on every step shows her mind's progress
   line, and Home shows it until she is ready.
4. The permissions the default path needs before Home: Notifications and Microphone. The others are asked at
   first use (`OnboardingPermission.inFirstRun`):
   - **Camera**: Look asks when access is undetermined (`CameraManager.authorization`, and the Home camera window).
   - **Health**: Health Context is a switch in Settings, off by default (spec 2.7); stress moments are on by
     default. So once the iPhone's settings reach the Watch, the Watch asks HealthKit (`HealthKitManager.start`):
     its Home first shows her one line, "Next, Health: so I can notice when a breathing minute might help. Not
     medical advice." (`WatchFirstRun.healthReason`), for 3 seconds, then watchOS's prompt with the Info.plist's why.
     It asks once, never again (spec 17.8).
   - **Mail**: asked only after "Add my Mac" (it is connected on the Mac).
   A flow saved on Health or Camera by an older version still shows that step, then goes on to the Watch.
5. **Your Apple Watch**: one line and at most one action for each state (AmikaCore `SetupStatus`): no Watch paired,
   Amika not installed, saying hello, "Connected." It says "Connected." only after the iPhone's `setup_hello`
   was answered by the Watch app (`SetupHello`, 8 s timeout). It never blocks the path.
6. **Your Mac (optional)**: "Just my iPhone and Watch" (the default) goes on. "Add my Mac" opens "Connect your Mac"
   (the old Bridge step) with the one Terminal line and Copy, then pairing (`PairingView`). Mail is asked after the
   Mac. "Not now" goes back to the default path.
7. Try her out: "Say hi" takes the real path, her mind on the iPhone (or Lite until she is ready), labelled
   "Her mind:" or "Lite:". With a Mac it is the Mac's reply, as before. With her mind and no Mac, Look says it
   needs the Mac (no photo is taken), and Digest shows made-up mail labelled "Made up". "Demo" and "Bridge" are not
   read anywhere on the default path.
8. Pick your defaults, Finish. When her download ends, "Her mind is ready" shows once (on Home, and as a local
   notification only if notifications were already allowed).

Taps on the default path (Download, no Mac), counted by `EasySetupTests` and the iPhone UI test: 8 to her first
reply, 10 to Home. Before easy setup the shortest way in was 8 taps to Demo Mode, then Settings (about 4 taps to the
Bridge's pairing) and a Mac, before a real reply.

**Setup card** (`AmikaPhone/Views/SetupViews.swift`, from AmikaCore `SetupStatus`): rows Her mind, Apple Watch, Mac
(optional), and the sideload expiry when the build has one. Each row has a line and at most one action, and no
state is a dead end (tested over every combination). It stays on Home until her mind and the Watch are done or it is
hidden. Settings > Setup always has it.

**The Watch's line** (`AmikaWatch/Views/WatchSetupLineView.swift`): under her face on the Watch's Home, "Finish setup
on your iPhone", "Her mind is downloading on your iPhone: 43%", then "Ready" for an hour. The iPhone sends the stage
under the `setup` key of the application context (`SetupWire`), merged with the settings that already use it.

**What `AppMode` means now** (the lead's decisions on review E1 and E4): `.live` means the iPhone answers: through a
Mac whose test passed, her mind chosen for this iPhone, or Later (she answers as Lite on the iPhone), or "Just my
iPhone and Watch" on a flow saved before her mind's step existed (`OnboardingFlow.isLive`). `.demo` means "Skip Setup,
Use Demo Mode" was taken, and only then is the app in Demo Mode (spec 16.2's banner, "Connect Bridge in Settings";
`DemoMode.shouldUse(skippedSetup:...)`); an install that never finished its first run keeps the old rule (no Bridge,
or one not answering with no real digest). Later with no Mac is live on Lite and says so: one line above every tab,
"Lite for now. Download her mind to hear her properly.", with Download (her mind's card, size and licence first).
Nothing on that path says Demo, Bridge or Connect: not the tabs, not Chat, not Home (its digest error shows only once
a Mac is paired), not the Watch (its Demo row hides once the iPhone sends a stage). The Digest alone keeps its label
with no Mac, because mail comes through the Mac: "Made-up messages, to show how it works. Add your Mac in Settings to
see yours."

The Watch follows the iPhone's stage and is not a nag: its setup line shows while the first run is unfinished or her
mind is downloading (with the percent), then "Ready" once, for a short while. After Later or a stopped download it
shows nothing; the iPhone's Setup card carries it.

A download that stopped says what it was, with its own action: no connection, Try again; cellular not allowed, Allow
cellular or wait for Wi-Fi; disk full, how much to free, with space checked again on Try again and every 30 seconds
while downloading; a failed check, Try again, and only there "Nothing was kept". Look anywhere with her mind and no Mac
paired answers `LookWithMe.needsMac` instead of a Bridge error: on the iPhone, and from the Watch's Look button or
"Amika, look" (no photo is taken; the Watch shows the line).

**Old saved flows** decode (new fields are optional). A first run saved after Welcome but before her mind's step
existed goes to her mind's step first, then back where it stood (review E6). A flow saved at the Bridge step goes
back to "Your Mac (optional)", and one saved at mail goes back there and goes on to the Watch and the Mac (recorded fixtures in
`AmikaCore/Tests/AmikaCoreTests/Fixtures/onboarding/`). `reonboarding` ("Bridge moved? Re-scan": straight to
the Mac's step, then back) is unchanged.

Not measured on a real iPhone and Watch: the hello's round trip, the download's time, the "Her mind is ready"
notification.

## What was built first (before easy setup)

**iPhone first run** (`AmikaPhone/Onboarding/`), one screen per `OnboardingFlow` step:

1. Welcome: Amika's avatar (the private art when the build has it, else the drawn Amika), "Meet Amika on your wrist",
   her line as a chat bubble, and "Hear Amika say hi" (system voice; she talks while it plays).
2. Before we start: "Amika is an AI companion, not a medical professional." and the terms (16.15, 20.3 Children).
3. One screen per permission, in the spec's order, each with its why: Notifications, Microphone (with "Audio is
   processed and deleted, never stored", 20.3), Health (off unless turned on), Camera (photo deleted), Gmail / Outlook.
4. Connect the Bridge: scan the code or pick it on Wi-Fi (the pairing piece's `PairingView`), or type the address and
   key; Test Connection shows the Bridge's and OpenAmika's status, or the exact error and how to fix it; the three
   checks of step 0 are listed here. Local network is explained here, right before the search that makes iOS ask.
5. Try her out: Say hi, Look, Digest (the mock digest unless mail is connected).
6. Pick your defaults, Finish.

"Skip Setup, Use Demo Mode" is on every step after her mind (not on her mind's step: "Later" is the way on there). The flow is saved after every step and resumes
where it stopped. Settings > About > "Show setup again" runs it again. After Delete All it starts again once the user
leaves the result line (changes tab or comes back to the app).

**Watch first run** (`AmikaWatch/Views/WatchFirstRunView.swift`): Amika says hi (avatar, "Hear Amika"), the
disclaimer, then the two prompts watchOS shows on the Watch (notifications, microphone), each with its why and a
"Not now". After Delete All it starts again. Health is not one of its steps: the Watch asks it later from its Home,
with her one-line reason first (above, step 4).

**Demo Mode for real**: with no Bridge the iPhone's Digest tab shows AmikaCore's mock digest under a "Demo" label
(a reply to one of its threads answers "Demo Mode - nothing was sent"), Home counts it, and Chat offers "Try it: say
hi", which adds the mock exchange and says her line in the system voice. The Watch home shows a "Demo Mode" row when
it has no digest and no Bridge: the mock digest and a canned line in the system voice.

## Decisions (what, why, rejected)

- **The spec's order, not the brief's.** Permissions come before the Bridge (spec 16.2, and the tested
  `OnboardingFlow`). The brief listed the Bridge first. Rejected: reordering the tested flow against the spec.
- **The disclaimer is its own step**, after Welcome, and Demo Mode cannot be chosen before it: everyone reads it.
- **Step 0's checks run behind Welcome and are shown on the Bridge screen.** A first minute that opens on three red
  checks (no Bridge is set up yet) is not a welcome. Rejected: a checks screen first.
- **The iPhone explains the Watch's prompts; the Watch asks them.** The microphone prompt belongs to the Watch (Talk
  records there), so the iPhone's Microphone screen says why and "Your Watch asks the first time you talk to her".
  Health is a switch on the iPhone (Health Context, off by default); HealthKit's prompt is the Watch's. Rejected:
  asking for the iPhone's microphone in first run (only Always Listening on the iPhone uses it, and that has its own
  consent screen).
- **Local network is not a screen of its own.** iOS has no call that asks for it; the prompt appears when the Bonjour
  search starts. The why is on the Bridge screen, right before that search.
- **Mail has no Allow.** Gmail/Outlook are connected on the Mac (Bridge README); the screen says so and goes on.
- **Her voice is a button, not automatic.** A phone or Watch that talks by itself on first launch can startle. With
  the Bridge connected, "Say hi" plays her real voice when the Bridge sends audio.
- **Nothing asks before its why.** The two asks that ran at launch (hourly booking on the iPhone and on the Watch)
  wait while first run is on screen (`OnboardingGate.mayAskInContext`). Afterwards every in-context ask stays as the
  fallback for a skipped step; the system shows each prompt once, so nothing asks twice.
- **First run is off in the simulator unless a launch argument asks for it** (`-AmikaResetOnboarding`: fresh install;
  `-AmikaOnboarding`: keep what is saved). On a device it is always on. Why: more than twenty UI tests, and those other
  pieces are adding, launch straight into the tabs; none of them has to change. Rejected: an opt-out argument added to
  every existing test.
- **The Watch's Demo Mode is its own screen**, opened from a Home row that shows only with no digest and no Bridge,
  so the Watch's real Digest never mixes mock rows with the user's.

## Not measured / not checked

- Real system prompts (notifications, camera, microphone, local network) on a device: the UI tests answer them with
  `-AmikaUITest`. Not checked on a real iPhone or Watch.
- VoiceOver: the UI tests run Apple's accessibility audit on every step, but no macOS CI job has finished on this
  branch yet, so no audit result exists; a pass with VoiceOver itself is not done.
- A reply to a mock thread ("Demo Mode - nothing was sent") has no UI test (the rule is tested in AmikaCore).
- "Bridge moved? Re-scan" in Settings is not in this piece (SPEC_STATUS 2.6).
- "Nothing is requested before the Download tap" rests on reading: the UI test counts what reaches the fake model
  host (`FakeModelHost`), which proves the download was not started before the tap, not that nothing else on the
  iPhone asked the network for her mind (fable-review-app N2).
- An older install whose first run finished in Demo Mode but whose saved flow no longer decodes stays in Demo Mode
  (no saved flow to tell an old Demo from a new one); one whose flow decodes is upgraded (review N3).

## The computer is a Mac (lead D-52)

Every first-run text says "Mac" where it said "PC" (terms, Bridge step, pairing, mail, the connection hints), and the
"Bridge running?" hint points to `./install.sh` (launchd). A test (`OnboardingMacTextTests`) keeps "PC" out of them.
Not changed here, because other pieces own and test them: the spec's error strings ("Bridge offline - Check PC is on",
"PC asleep - Wake PC to talk to Amika"), pairing errors, lite mode, backup warnings, the Lab.

## After the review (docs/reviews/v15-onboarding.md on the lead)

- **Finished is its own flag** (`amika.onboarding.finished`, both devices): a saved flow that a later version cannot
  decode no longer shows first run again to someone who finished it. A half-done flow that cannot decode starts over.
- **Upgrade installs**: an iPhone with a Bridge key already saved and no saved flow counts as finished. After Delete All
  the app saves a fresh flow, so first run still starts again (the key stays in the Keychain). The Watch has no such
  sign: a Watch that had the app before sees its four short screens once.
- **Health skip turns Health Context off**, also on "Show setup again".
- **No Demo Mode skip once the Bridge test passed**; the flow then ends live.
- **A resumed flow tests the Bridge again** before Continue on the Bridge step.
- **Pairing by code inside first run** runs the test itself; Continue shows without another tap.
- **Notifications**: alerts, the locked-Look notice and Send to Phone no longer show the system prompt while first run
  is on screen (they post only if already allowed); afterwards they ask as before. The Always Listening consent screen
  still asks itself (the user tapped Turn On).
- **After Delete All** first run returns on a tab change or a return from the background, not on Control Center or a
  Face ID sheet.
- **Mock digest only with no Bridge set up**: a paired user whose Bridge is out of reach sees "couldn't load" and Retry.
- Not changed: the UI-test launch arguments are honoured in release builds too (the repository's existing pattern).

None of the app-side changes above has been compiled or run: Linux `swiftc -parse` only.
