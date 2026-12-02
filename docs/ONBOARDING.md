# First run and Demo Mode (piece `onboarding`, spec 16.2, 16.15, 19.3, 20.2, 20.3)

Source: `docs/briefs/onboarding.md`, `docs/SPEC_STATUS.md` 2.7.

## What is built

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

"Skip Setup, Use Demo Mode" is on every step after the disclaimer. The flow is saved after every step and resumes
where it stopped. Settings > About > "Show setup again" runs it again. After Delete All it starts again once the user
leaves the result line (changes tab or comes back to the app).

**Watch first run** (`AmikaWatch/Views/WatchFirstRunView.swift`): Amika says hi (avatar, "Hear Amika"), the
disclaimer, then the two prompts watchOS shows on the Watch (notifications, microphone), each with its why and a
"Not now". After Delete All it starts again.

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
