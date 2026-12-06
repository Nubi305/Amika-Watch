# Task: easy-setup (branch claude/v15-easy-setup)

The user's words (2026-12-05): "make it very easy for to install once everything is complete. I want to easily install
this in my phone so it connects it, gets it completed, and easy connection to my Apple Watch. maybe my Mac as well"

Your half is everything after the app is on the iPhone: from its first launch to her first real reply on the Watch,
one guided path in the app. No Mac needed, no trip into Settings, nothing that dead-ends. The Mac is an optional last
step. (The other half, getting the app onto the iPhone from the Mac, is `docs/briefs/easy-install.md`, phone-ship's.)

## What is wrong today

- First run is still Bridge-first. `OnboardingFlow` (AmikaCore/Sources/AmikaCore/Onboarding.swift) runs checks,
  welcome, disclaimer, permissions, `bridgeSetup`, demo, defaults, done. `bridgeSetup` goes on only when
  `connection?.bridgeOK == true`; with no Mac the only way on is "Skip Setup, Use Demo Mode".
- Her mind (2.5 GB, D-289, D-290, D-292) is asked for only in Settings > Her Mind. docs/INSTALL.md's WatchBridge
  step 8 sends the user there by hand.
- Nothing tells them whether the Watch is connected. `WatchLink` (AmikaPhone/Models/PhoneWiring.swift:263: supported,
  activated, paired, appInstalled, reachable) is read for other things, not shown as a setup state.

## What to build

1. **A phone-first first run** (`OnboardingFlow`, AmikaPhone/Onboarding/):
   - Order: welcome, disclaimer, **her mind**, permissions, **your Watch**, **your Mac (optional)**, try her, defaults,
     done.
   - **Her mind:** the size and licence are shown first and nothing is requested before the tap (D-290 stays). Download
     starts it and the flow goes on at once; Later goes on without. Wi-Fi only unless they allow cellular, as now.
     Before the ask, check free space (the file plus a margin you state): if short, say how much to free.
   - A progress line stays on every later step and on Home until it is ready (percent, waiting for Wi-Fi, ready,
     failed with Try again). Reuse `MindDownloadSection` / `MindDownloadHomeLine` and the `ModelFetch` states; do not
     fork them.
   - **Your Watch:** one line and one action for each state: no Watch paired; paired but Amika is not on the Watch
     (how to get it there); on the Watch but not answering now (open Amika on the Watch); connected. "Connected" is
     shown only after a round trip: the iPhone sends a setup hello, the Watch app answers. `isReachable` alone is not
     proof. This step never blocks: they can go on without a Watch.
   - **Your Mac (optional):** replaces `bridgeSetup` as a gate. The default is "Just my iPhone and Watch", which goes
     on. "Add my Mac" shows the one command for the Mac with a Copy button (it reaches the Mac's clipboard through
     Universal Clipboard) and the existing `PairingView` (code or Wi-Fi). `OnboardingFlow.reonboarding` (Bridge
     moved) is unchanged.
   - **Demo Mode:** "Skip Setup, Use Demo Mode" stays where the spec has it. Finishing with no Mac is not Demo Mode:
     the app is live when her mind is chosen (downloading or ready) or a Mac is paired. Digest keeps its Demo label
     with no Mac (mail lives on the Mac). Say in docs/ONBOARDING.md what `AppMode` means now.
   - **Try her:** "Say hi" takes the path that is real at that moment: her mind if ready, else Lite, labelled. Never a
     canned line shown as her mind. When her mind becomes ready, one "Her mind is ready" notice (a local notification
     only if notifications were allowed).
   - The flow is saved after every step and resumes, as now. A flow saved by the old version (step `bridgeSetup`)
     decodes and lands on the right new step: test it with a recorded old JSON.
2. **One Setup card** from one source of truth (new AmikaCore `SetupStatus`): rows Her mind, Apple Watch, Mac
   (optional), and for a sideloaded build the expiry (`SideloadExpiryRow` exists). Each row is a state in words plus at
   most one action. It sits on Home until the required rows (her mind, Watch) are done or it is dismissed; Settings >
   Setup always has it. `SetupStatus` is a pure function of its inputs (mind fetch state, free space, `WatchLink` and
   the hello's state, the Mac's pairing state, the expiry).
3. **The Watch says the next thing.** While the iPhone's setup is not done, the Watch's Home shows one line: "Finish
   setup on your iPhone", "Her mind is downloading on your iPhone: 43%", "Ready". The iPhone sends that small status
   (application context). Talk before her mind is ready still answers with Lite, labelled, as now. The Watch's first
   run is otherwise unchanged.
4. **Words.** On the default path the user never reads "Bridge": say "your Mac". Plain words, short lines, each
   wrapping at the largest text size.

## The judge

- **Linux (AmikaCore `swift test`):** the default path from welcome to done needs no Mac; state the number of
  Continue taps it takes and assert it. Old saved flows decode. `SetupStatus` over every combination of its inputs:
  each has exactly one primary action, or none when done; no combination is a dead end. The hello: sent, answered,
  timed out, Watch app not installed.
- **iPhone UI test** (simulator, fresh install, no Mac, a fake model host): reaches Home without opening Settings; the
  fake host's log shows no request before the Download tap; the progress line is on a later step; when the fake
  download ends, "Her mind is ready" shows; the Setup card's Watch row shows the simulator's real state.
- **Watch UI test:** the status line for each of its three contexts.
- **Accessibility:** every new screen passes the existing audits at the default and the largest size, light and dark,
  with `AuditRules` unchanged (D-210). If an element-less issue shows on a new screen (D-416: a static text crossing
  the list's end), report it with the frames; do not change a rule and do not hide text to get green.
- `check_all.sh` exit 0 on a clean build; a Compile run and a probe of your UI tests on your own branch, started only
  when no macOS run is in progress on it.
- **Report the count:** taps from first launch to her first real reply, before and after, from the UI tests' own
  steps.
- **Not measured, and say so:** anything on a real iPhone or Watch (the round trip, the download's time, the notice).

## Files

- Yours: Onboarding.swift, OnboardingScreens.swift, AmikaPhone/Onboarding/, new `SetupStatus*.swift`, a new
  AmikaPhone/Views/SetupViews.swift, the Watch's status line, docs/ONBOARDING.md.
- Others', use but do not restructure:
  - ModelDownloadViews.swift and ModelFetch*.swift: phone-ship (session_01E2FzvkRcmGX211n4FLZzwD).
  - PairingView.swift, SettingsGroupViews.swift and the Dynamic Type tests: phone-amika
    (session_01E2FzvmZiweYKPidNxFf535) is greening their audits. Embed `PairingView`; add one Settings row that opens
    Setup and tell phone-amika before you push it.
  - PhoneModel.swift, BrainOnIPhone.swift, BrainPhoneTurn.swift: phone-turn (session_01E2FzvmcdoyYya81pLgZKom) and
    phone-hands are changing them. Add wiring hooks only and tell the lead which lines.
  - WCMessage.swift: phone-turn added keys in its round 10 (not on the lead yet). A new message kind for the hello
    and the status goes in with a fixture under AmikaCore/Tests/AmikaCoreTests/Fixtures/watch, decoded and written
    back in a test.

## How you work

- Made-up text only. Never the user's name, details, Apple ID or country, never their partner's likeness or photos,
  never real voice files, in any file, test, note, log or message.
- The Watch's `Int` is 32 bits (F-build-105): counts that can pass 2^31 are `Int64`.
- Claim only what you checked (R-002). No model ids in repo files.
- Merge origin/claude/epic-brown-wgr4lg before you start and after any lead push you are told of; delete the
  non-AmikaCore build folders after a merge (F-build-103). `[skip ci]` on every push.
- Record decisions and findings with `node .context-librarian/cli.mjs save`.
- Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA) with send_message: the head commit, each bar with its number,
  what is not measured. A design question that would change what the user sees: ask the lead first.
