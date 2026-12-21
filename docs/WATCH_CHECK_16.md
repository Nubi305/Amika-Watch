# Watch check 16: does her voice work on a real Watch? (about 40 minutes, plus one at the next hour and one after an idle hour)

This is docs/LAB.md check 16 for someone who is not a developer. No tools and no computer are needed: just the Watch,
the iPhone and something to write on. Everything below has only been tested in simulators and on Linux. Until a person
runs this on a real Watch, every line stays **not measured**.

## Before you start (1 minute)

- The iPhone is unlocked and next to you, with the Amika app open.
- The Watch is on your wrist and the Amika app is installed on it.
- You are somewhere quiet enough to talk.
- You can start at any time. Step 11 is done at the next :00, whenever that comes; steps 1 to 10 do not wait for it.
- On the Watch, in Amika's Settings (the gear), open **Amika at :00** and start it, so she speaks at the hour. On
  the iPhone, Always Listening must be allowed. You turn Always Listening on yourself in step 9, not before.

**Where the numbers are.** On the Watch: open Amika, tap the gear (**Settings**), scroll to the bottom, tap **Lab**.
Near the top there is a small heading **Watch audio** with a few lines under it. This guide calls that "the Watch
audio lines". They count from when the app was last opened, so do not close the app between steps unless a step
says so.

**How to close an app.** These are Apple's own steps, not yet tried on a Watch for this guide. Apple's pages could
not be opened from the computer this guide was written on, so the wording is Apple's as their search results quote
it; check the pages if the Watch looks different:
- *Watch* ([Use apps on Apple Watch](https://support.apple.com/en-us/105093),
  [Open apps on Apple Watch](https://support.apple.com/en-us/guide/watch/apda1bf1a95b/watchos)): double-click the
  **Digital Crown** to open the App Switcher, turn the Crown to the Amika card, swipe the card left and tap the **X**
  (on some watchOS versions the button says **Delete**). The App Switcher opens from the Digital Crown, not the side
  button. If Amika is frozen and the App Switcher does not help, Apple's way is: with Amika open, hold
  the side button until the sliders appear, then hold the Digital Crown until the watch face comes back.
- *iPhone* ([Close an app on your iPhone](https://support.apple.com/en-us/109359)): swipe up from the bottom of the
  screen and pause in the middle, swipe left or right to the Amika card, then swipe up on the card.

Apple says there is normally no reason to close an app. Steps 1, 6 and 7 close one on purpose, to see what Amika does.

## The steps

**1. First talk (2 minutes).** Close the Amika app on the Watch (see "How to close an app": double-click
the Digital Crown, swipe the Amika card left, tap X). Open Amika again. Tap **Tap to Talk**.
- *You should see:* "Starting the mic..." for a moment, then "Listening...", with a tap on your wrist when it changes.
- Say: "What time is it?"
- *You should hear:* her answer, spoken aloud.
- Then open the Watch audio lines and write down:
  - **Mic path**: for example "tap 1, file 0 (file path off)". Write "tap" if it says tap 1.
  - **First activation**: a number of ms.
  - **First turn, tap to live mic**: a number of ms.
  - **First buffer after**: a number of ms.
  - **Mic faults**: "none", or the word after it.
- If the Watch said **"I can't hear the microphone"** instead of listening, write "tap silent" and the word under
  **Mic faults**. That is an important result, not a mistake on your part.

**2. Microphone level (1 minute).** In **Lab**, find **Mic loopback level** and tap **Start**. Say "Hello Amika" in
your normal voice. The Watch plays it back and shows a number in dBFS, for example "-24 dBFS".
- *Write down:* the number. -30 or higher (closer to 0) is a pass.

**3. Wrist down while you speak (1 minute).** Back on the main screen, tap **Tap to Talk** and start a long sentence,
such as "Tell me something nice about the sea and also about the mountains". Halfway through, lower your arm, keep
talking until you finish, wait 10 seconds, then raise your wrist.
- *Pass:* she answers the whole sentence. *Fail:* she answers only half of it, or nothing.

**4. Wrist down while she thinks (1 minute).** Tap **Tap to Talk** and say: "Tell me a short story about a
lighthouse." Lower your arm the moment you stop talking. Wait 20 seconds, then raise your wrist.
- *Pass:* the whole story is on the screen, or in a notification. *Fail:* it says "Amika is taking too long", or the
  story is cut off. Write down what the screen says.

**5. Wrist down while she speaks (1 minute).** Ask the same story again. As soon as you hear her voice, lower your
arm. Raise it after 20 seconds.
- *Pass:* the whole story is on the screen, no line appears twice, and she does not start the story over from the
  beginning. *Fail:* anything else. Write down what you saw.

**6. Close the app while she speaks (1 minute).** Ask the same story again. While she is speaking, close the Watch app
(double-click the Digital Crown, swipe the Amika card left, tap X) and open it again right away.
- *Pass:* the story is there whole, no part is shown twice, and her voice does not repeat from the start. *Fail:*
  anything else.

**7. The iPhone app closes while she answers (1 minute).** On the Watch, ask the same story again. As soon as
the first words of the story show on the Watch, close the Amika app on the **iPhone** (see "How to close an app").
Watch the Watch for 30 seconds. Then open Amika on the iPhone again and ask the Watch "What time is it?".
- *Pass:* the words already on the Watch stay there, no line appears twice, within 30 seconds the Watch stops waiting
  (it shows the story so far, or says the iPhone is not connected), and the last question gets an answer.
  *Fail:* the screen goes blank, a line repeats, it still says she is thinking after 30 seconds, or the last question
  gets no answer. Write down what the Watch showed.

**8. "That's all" with the link cut (1 minute).** On the iPhone, open the Settings app so the **Airplane Mode**
switch is on screen, and keep the iPhone in your hand. On the Watch, tap **Tap to Talk** and say "That's all". The
moment you stop talking, turn Airplane Mode **on** on the iPhone. Watch the Watch for up to 60 seconds, then turn
Airplane Mode **off** and wait until the Watch no longer says the iPhone is not connected.
- *Pass:* within 60 seconds the Watch leaves "thinking" (it goes quiet and ready, or says "Amika is taking too long" or
  that the iPhone is not connected), and after Airplane Mode is off, **Tap to Talk** works again. *Fail:* it still
  says she is thinking after 60 seconds, or Talk does not work again. Write down what it showed and about how long it
  took.
- This step cannot tell whether the iPhone heard "That's all" before the link went; either way the Watch must not
  stay stuck.

**9. Waking her after Siri (1 minute).** In Settings > **Always Listening**, tap **Start listening**. The line
under it should say *Listening for "Hey Amika"*. Keep the Amika screen in front. Press and hold the **Digital Crown**
until Siri is listening, and ask Siri "What's the weather?" (Apple's way: [Use Siri on Apple Watch](
https://support.apple.com/guide/watch/how-to-use-siri-apd02f71f945/watchos); holding the side button shows the power
sliders instead; not yet tried on a Watch for this guide). When Siri is done, go back to Amika's Always Listening
screen and wait 10 seconds.
  - *Write down which you see:* *Listening for "Hey Amika"* (she came back by herself), or "Paused - tap to resume"
    (she needs a tap; tapping it should bring her back).
  - Then say "Hey Amika". *Pass:* she wakes, with or without the tap.
- Leave Always Listening on for step 11.

**10. Quiet minute (1 minute).** Open the Watch audio lines and read **Session**, for example "Session: 5 on, 4 off,
6 turns ended". Write down the "off" number. Leave the Watch alone for 60 seconds, with Amika open and no talking.
Read **Session** again.
- *Pass:* the "off" number did not change.

**11. At the next hour (1 minute, whenever :00 comes).** Always Listening is still on from step 9. At :00 her hour
line plays. (If it comes as a notification instead, tap it to hear it.) When her line has finished, say "Hey Amika".
- *Pass:* she wakes. *Fail:* nothing happens, or a notification says "Amika stopped listening".
- When you are done, tap **Stop listening** if you don't want Always Listening left on.

**12. Stop phrases (3 minutes).** Ten short lines; for each, write ✓ if you saw and heard what it says, else what
happened. Talk mode is changed on the iPhone, not the Watch: Amika on the iPhone > **Settings** > **Hourly & Watch** >
**Talk mode** > **Voice Chat** (the Watch's Settings then shows "Talk Mode: Voice Chat"). Write down the mode it had.

First, silence: on the Watch, tap Talk once and say nothing at all.
- *You should see:* after two listens in a row with nothing heard, "Voice Chat ended - I didn't hear anything", and
  she stops listening. *Write down:* "ended after two", "ended after one", or "kept listening".

Then the ten lines. On the Watch, tap Talk once, and ask "Tell me a short story
about a lighthouse". She does not hear you while she speaks, so for lines 1 to 4 **tap the screen once** while she
speaks (she stops and listens), then say the line. Ask for the story again before each line that needs her speaking.
| # | Say | Then you should see and hear |
|---|---|---|
| 1 | "Stop" | She stays quiet, no new bubble, and within a few seconds "Listening..." again (Voice Chat goes on). |
| 2 | "Shh, hold that thought" | The same as 1. |
| 3 | "Okay, that's enough, thanks" | The same as 1. |
| 4 | "Don't stop, keep going" | She **answers** it (it is not a stop). |
| 5 | Wait until she has finished the story and listens, then "That's all for now, thanks Amika" | No answer, the mic goes off and Voice Chat ends: the screen says "Tap to start Voice Chat". |
| 6 | Start Voice Chat again, wait until she listens: "Let's call it a night" | The same as 5. |
| 7 | Start Voice Chat again: "That's all I had for breakfast" | She **answers** it (not a stop). |

On the iPhone (Always Listening on, Amika app in front): say "Hey Amika, tell me a short story about a lighthouse".
While she speaks, say "Hey Amika", then the line. If she does not wake while she speaks, write "no wake in her voice"
and say the line after she has finished.
| # | Say | Then you should see and hear |
|---|---|---|
| 8 | "Never mind" | Her voice stops, one strong buzz (success), no reply from her in Chat. |
| 9 | "Be quiet" | Her voice stops, a different buzz (warning), no reply from her in Chat. |
| 10 | "Goodbye" | The same as 8. |

When you are done, set Talk mode back to the mode you wrote down.

### The link to the iPhone (steps 13 to 18, about 25 minutes; watch-link)

These steps take their ideas from another Watch voice app's real-device checklist (watchtalk): check the platform's
network rule first, time many turns rather than one, change the network in the middle of a turn, and try the first
turn after the Watch has been left alone. No code or text was copied from it. Talk mode can be either one.

**Where the turn numbers are.** In **Lab**, the line **Talk: time to first sound, every turn** lists your last turns,
newest first ("Turn 4: 1840 ms", "Turn 5: not answered"), and **Talk: turns answered** counts them. Nothing needs to
be switched on. They count from when the Watch app was last opened.

**13. The iPhone out of reach (3 minutes).** Apple's rule for Watch apps (TN3135) is only seen on a real Watch, and
only when the iPhone is really out of reach. On the **iPhone**, open the Settings app and turn **Bluetooth** off, then
**Wi-Fi** off. Use the Settings app, not Control Center: Control Center only disconnects for a while. Wait 30 seconds.
- *Write down:* the line at the top of the Watch's Amika screen. Expected: "iPhone not connected". If it says "iPhone
  far" or "iPhone off", write that exactly: it means the Watch could see its own network after all.
- Tap **Tap to Talk** and ask "What time is it?". *Write down* what the Watch shows (expected: it says the iPhone is
  not connected, or that the question will go when the iPhone is back).
- Turn the iPhone's Wi-Fi and Bluetooth back **on** in Settings. Wait up to a minute.
- *Pass:* the top line goes away by itself, and the question from the step above gets **at most one** answer (one, or
  none if it said it would not wait). *Fail:* the line stays, or she answers it twice.

**14. Twenty turns, timed (8 minutes).** With the iPhone near and everything back on, ask 20 short questions, one at
a time, and let her finish each answer before the next. Any short questions will do ("What time is it?", "What day is
it?", "Say something nice"). Do not talk over her.
- Then open **Lab** > **Talk: time to first sound, every turn**. *Write down:* the **p50** and **p95** numbers on that
  line, and the **Talk: turns answered** line (for example "20 of 20").
- *What the number is:* from the moment the Watch stops recording you to the moment her voice starts on the Watch. It
  includes the trip to the iPhone and back, so it is what you actually wait for.
- *Pass:* 20 of 20 answered. The time has no pass mark here; the spec's mark (under 3 s on average) is judged in
  LAB.md check 5.

**15. The network changes during a turn (2 minutes).** Use the iPhone's Wi-Fi so both are on the same network. Tap
**Tap to Talk**, ask "Tell me a short story about a lighthouse", and the moment you stop talking turn the iPhone's
**Bluetooth** off in Settings (Wi-Fi stays on). Wait 60 seconds, then turn Bluetooth back on.
- *Pass:* she answers once (whole, or as far as she got, with no line twice), or the Watch says plainly she could not
  answer; and the next "What time is it?" is answered once. *Fail:* a line shows twice, or the Watch stays "thinking"
  after 60 seconds. Write down what it showed.

**16. Say it, then cut the link (2 minutes).** Tap **Tap to Talk** and say "Remind me in ten minutes to stretch". The
moment you stop talking, turn on **Airplane Mode** on the iPhone (Settings). Wait for the Watch's answer, up to 90
seconds. Then turn Airplane Mode off and look on the iPhone (Reminders or Amika's list) for the reminder.
- *Write down:* her words on the Watch, and whether the reminder is on the iPhone.
- *Pass:* her words match what happened: she says it is set only if the reminder is there. If the Watch could not
  tell, it says "I'm not sure it went through - check iPhone"; if it never left the Watch, it says so. *Fail:* she says
  it is set and it is not there. (Airplane Mode may leave the iPhone's Bluetooth on; write down if the reminder was set
  anyway, that is fine.) Delete the test reminder afterwards.

**17. The first turn after an idle hour (1 minute, after an hour).** Leave the Watch alone for at least an hour with
Amika not in front (wear it or not). Then open Amika and ask "What time is it?".
- *Pass:* she answers, once. *Write down* the newest line under **Talk: time to first sound, every turn**: the first
  turn after a long rest is often the slowest.

**18. Ten minutes of talk (10 minutes).** Charge the Watch above 80 % and take it off the charger. Note the battery
(swipe up for Control Center on the Watch). Talk with Amika for 10 minutes, a short question about every 30 seconds.
Note the battery again.
- *Write down:* the battery before and after, and whether the Watch got noticeably warm or showed a temperature alert.
  This has no pass mark; it is the number to compare later versions with.

A stop is never taken when the crisis screen gives the words any card, or has not answered within 2 seconds: then
she answers instead. Write that down as what happened; it is not your mistake.

## What to send back

Fill this in and send it as one message (copy it, change only what is in brackets):

> Watch check 16 on watchOS [version], Amika version [number]: mic [tap / tap silent: cause], first activation [ms],
> tap to live mic [ms], first buffer [ms], faults [none / word], level [dBFS]; wrist-down speak [pass/fail], think
> [pass/fail], speaks [pass/fail], relaunch [pass/fail]; iPhone closed mid-answer [pass/fail: what showed];
> that's all with link cut [pass/fail: seconds]; after Siri
> [came back / tap to resume] and wake [pass/fail]; quiet minute off [before]→[after]; hour wake [pass/fail];
> Voice Chat silence [ended after two / ended after one / kept listening]; stop phrases 1-10 [✓ or what happened, one
> per line number]; iPhone wake in her voice [yes / no wake in her voice]; out of reach line [what it said],
> answered after [0 / 1 / 2 times]; 20 turns p50 [ms] p95 [ms], answered [n of 20]; network change [pass/fail: what
> showed]; reminder with link cut [her words / reminder there yes or no]; after an idle hour [pass/fail, ms];
> ten minutes battery [before]→[after], warm [yes/no].

The watchOS version is in the Watch app on the iPhone: General > About. The Amika version is the **Version** line
near the bottom of the Watch's Amika Settings.

## What the results mean (for whoever reads them)

- Line 1's **tap silent** is the case the file-recording fallback exists for. That fallback is built and tested, but
  it is switched **off** (it would write the turn's voice to a file, which PRIVACY.md does not allow until the person
  says yes). Trying it needs a build with the switch on.
- **First activation** is the one-time warm-up of the Talk screen. It interrupts any other audio once.
- Step 9 is the only place anyone checks whether watchOS lets the wake mic come back by itself after an interruption.
  The app only asks. This guide checks it with the app in front; with the app in the background it stays **not
  measured**.
- **Step 12** is the only place a stop phrase meets a real microphone and transcription (talk-flow item 2). Your
  ten lines are the record: no log on either device holds the words. If the Device day's pocket day is running,
  `pocket.missed.interrupted` in its report counts Watch Talks a stop ended (lines 1-3, 5, 6), but Stop taps count
  there too. The iPhone's wake turns (8-10) are logged nowhere. Lines 4 and 7 must be answered: a stop there is a bug.
- **Step 13** is the only check of Apple's network rule (TN3135) for Amika. If the Watch shows "iPhone far" or
  "iPhone off" there, it could read its own network and docs/WATCH_NETWORK.md must be revisited. Step 13's "at most one
  answer" and step 15's "no line twice" are the real-device side of the link ids, acks and retries tested on a fake
  link (docs/briefs/watch-link.md step 1).
- **Step 14** is the number the Lab's `talk_first_sound` and `talk_answered` lines carry to the iPhone's report.
- **Step 16** is the honest-outcome rule on a real link: "done" only for done (watch-link step 3).
- What CI and the tests already show is in docs/briefs/watch-real.md. The developer's version of these steps is
  docs/LAB.md check 16.

## What this script cannot show

These faults are covered only by the tests on Linux and in CI. On a real Watch they stay **not measured**, and this
script does not try them:
- **The crisis card after a fault.** The card that comes with a worrying message, when that message's reply is cut by a
  lost part, the iPhone going away or closing mid-reply, or both apps relaunching. Nobody should have to say worrying
  words to test an app, so no step here does; step 7 shows the same fault with an ordinary story only.
- **A stop lost while both apps stay reachable.** When "That's all" ends a turn, the iPhone answers with one short
  message. If that one send fails while the Watch stays connected, the Watch has nothing to ask for, and it waits for
  the copy the iPhone sends in the background (docs/KNOWN_ISSUES.md). Step 8 shows the nearest case a person can make.
- **A lost or late part of a reply** while both apps stay open (the 30 drop cases and the reviewer's 44). A person
  cannot make the link drop one part on purpose.
- **An idle hour.** Whether the Watch's audio stays off and the battery holds over an hour or a day of Always
  Listening. Step 9 checks one quiet minute only.
- **Amika in the background.** Whether watchOS lets the wake mic come back by itself after Siri or a call while Amika
  is not in front, and whether a reply that arrives while Amika is in the background is all there when she is opened.
- **An approval tapped twice, or a card that changed after you saw it.** Tested on a fake link only (watch-link step
  2): a person would need a real pending approval on the Watch to try it.
- **A status that ages out.** The "Status from 2h ago - open Amika on iPhone" line needs the iPhone in reach but
  silent about the Bridge for over 75 minutes; only the tests show it.
- **A microphone that starts late or fails partway.** The app gives the mic 1.5 seconds to send sound; a real mic that
  is silent longer than that is reported as a fault (docs/KNOWN_ISSUES.md). Step 1 shows only whether it worked once.
