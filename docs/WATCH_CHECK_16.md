# Watch check 16: does her voice work on a real Watch? (about 10 minutes)

This is docs/LAB.md check 16 for someone who is not a developer. No tools and no computer are needed: just the Watch,
the iPhone and something to write on. Everything below has only been tested in simulators and on Linux. Until a person
runs this on a real Watch, every line stays **not measured**.

## Before you start (1 minute)

- The iPhone is unlocked and next to you, with the Amika app open.
- The Watch is on your wrist and the Amika app is installed on it.
- You are somewhere quiet enough to talk.
- Do this a few minutes before the hour (for example 9:52), because step 7 needs the clock to reach :00.
- On the Watch, in Amika's Settings (the gear), open **Amika at :00** and start it, so she speaks at the hour. On
  the iPhone, Always Listening must be allowed. You turn Always Listening on yourself in step 7, not before.

**Where the numbers are.** On the Watch: open Amika, tap the gear (**Settings**), scroll to the bottom, tap **Lab**.
Near the top there is a small heading **Watch audio** with a few lines under it. This guide calls that "the Watch
audio lines". They count from when the app was last opened, so do not close the app between steps unless a step
says so.

## The steps

**1. First talk (2 minutes).** Close the Amika app on the Watch completely: press the side button, swipe the Amika
card left, tap the X. Open Amika again. Tap **Tap to Talk**.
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

**4. Wrist down while she thinks (1.5 minutes).** Tap **Tap to Talk** and say: "Tell me a short story about a
lighthouse." Lower your arm the moment you stop talking. Wait 30 seconds, then raise your wrist.
- *Pass:* the whole story is on the screen, or in a notification. *Fail:* it says "Amika is taking too long", or the
  story is cut off. Write down what the screen says.

**5. Wrist down while she speaks (1 minute).** Ask the same story again. As soon as you hear her voice, lower your
arm. Raise it after 20 seconds.
- *Pass:* the whole story is on the screen, no line appears twice, and she does not start the story over from the
  beginning. *Fail:* anything else. Write down what you saw.

**6. Close the app while she speaks (1 minute).** Ask the same story again. While she is speaking, close the app
completely (side button, swipe left, X) and open it again right away.
- *Pass:* the story is there whole, no part is shown twice, and her voice does not repeat from the start. *Fail:*
  anything else.

**7. Waking her after the hour and after Siri (2 minutes).** In Settings > **Always Listening**, tap
**Start listening**. The line under it should say *Listening for "Hey Amika"*.
- **a. The hour.** Wait for :00. Her hour line plays. (If it comes as a notification instead, tap it to hear it.)
  When her line has finished, say "Hey Amika".
  - *Pass:* she wakes. *Fail:* nothing happens, or a notification says "Amika stopped listening".
- **b. After Siri.** Keep the Amika screen in front. Hold the side button (or raise your wrist and say "Siri") and ask
  Siri "What's the weather?". When Siri is done, go back to Amika's Always Listening screen and wait 10 seconds.
  - *Write down which you see:* *Listening for "Hey Amika"* (she came back by herself), or "Paused - tap to resume"
    (she needs a tap; tapping it should bring her back).
  - Then say "Hey Amika". *Pass:* she wakes, with or without the tap.
- When you are done, tap **Stop listening** if you don't want Always Listening left on.

**8. Quiet minute (1 minute).** Open the Watch audio lines and read **Session**, for example "Session: 5 on, 4 off,
6 turns ended". Write down the "off" number. Leave the Watch alone for 60 seconds, with Amika open and no talking.
Read **Session** again.
- *Pass:* the "off" number did not change.

## What to send back

Fill this in and send it as one message (copy it, change only what is in brackets):

> Watch check 16 on watchOS [version], Amika version [number]: mic [tap / tap silent: cause], first activation [ms],
> tap to live mic [ms], first buffer [ms], faults [none / word], level [dBFS]; wrist-down speak [pass/fail], think
> [pass/fail], speaks [pass/fail], relaunch [pass/fail]; hour wake [pass/fail]; after Siri [came back / tap to
> resume] and wake [pass/fail]; quiet minute off [before]→[after].

The watchOS version is in the Watch app on the iPhone: General > About. The Amika version is the **Version** line
near the bottom of the Watch's Amika Settings.

## What the results mean (for whoever reads them)

- Line 1's **tap silent** is the case the file-recording fallback exists for. That fallback is built and tested, but
  it is switched **off** (it would write the turn's voice to a file, which PRIVACY.md does not allow until the person
  says yes). Trying it needs a build with the switch on.
- **First activation** is the one-time warm-up of the Talk screen. It interrupts any other audio once.
- 7b is the only place anyone checks whether watchOS lets the wake mic come back by itself after an interruption.
  The app only asks. This guide checks it with the app in front; with the app in the background it stays **not
  measured**.
- What CI and the tests already show is in docs/briefs/watch-real.md. The developer's version of these steps is
  docs/LAB.md check 16.
