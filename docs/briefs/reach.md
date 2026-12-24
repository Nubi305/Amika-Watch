# reach: she knows who is reaching them and helps them answer; she finds places and gets them there

Branch `claude/v15-reach`, from `claude/v15-batch68` (7b971b613). Builder: one session. Reviewer: a Fable review with
a blind set the lead starts when your gate is 0.

## Why

The person's words (R-27809): "actually knowing if someone is messaging you to message back or who's calling you or
maps locations for you, get her actually doing things proactively". Pieces exist in batch68; nobody has measured the
whole of it as a person would use it, and some of it is not built.

What is there (read it before writing): calls, `AmikaPhone/Services/PhoneProactive.swift` (the one user of
`CXCallObserver`) and `PhoneCompose.swift` (contacts); messages, her-messages (`AmikaPhone/Intents/ReplyForMeIntent.swift`,
`NextMessageToSendIntent.swift`, `HerPauseIntent.swift`, `Views/HerMessagesViews.swift`, `HerMessagesBackgroundProbe.swift`);
places, `PhonePlaces.swift`, `PhoneLeaveTime.swift`, `PhonePlaceReminders.swift` and AmikaCore's `HandsPlaces.swift`.

## Step 1: the table (first, one commit, no fixes yet)

A made-up day of 90 asks and events, 30 each for calls, messages and places, typed and as dictated (no capitals, run-on,
a typo), on the iPhone and from the Watch, and the events she should notice by herself (a text from a chosen person,
a call that just ended, an event 40 minutes away with a place). For each: what batch68 does today (right / wrong / asks
back / says she can't / nothing), found by running the real reader and Hands ports on Linux, and by reading the code
where it is Apple-only (say which). Commit the set and the table under `evals/reach/`. This table decides the order of
step 2: the kinds a person hits most, first.

## Step 2: close the gaps

- **Calls.** First settle, from Apple's current documentation for iOS 27, exactly what an app may know about a call
  (the lead's understanding, to verify and not to trust: that a call is ringing, connected or ended, and not who is
  calling). Write the answer in `docs/KNOWN_ISSUES.md` in plain words. Then build all that is allowed: "call Mina"
  by name through Contacts, asking back on two matches and never dialling on a guess; after a call ends she offers once,
  inside the proactive budget (D-27809), to take a note or set a reminder from it; if the platform lets a missed call be
  known, she offers to text back through her-messages. She never says she knows who called unless she does (R-002 in her
  own mouth).
- **Messages.** her-messages answers the people the person chose. Make it work without the person being a programmer:
  a guided setup with as few taps as the platform allows, a "send me a test" button, and a status row that says
  truthfully whether her way in has fired in the last days and what to do if it has not. "What did Rowan say", "tell
  Rowan I'm ten minutes out" and "answer that" work from the iPhone and the Watch. Nothing is sent without the person's
  yes unless they chose that person for her to answer alone; her-messages' guards are not yours to loosen.
- **Places.** "Nearest pharmacy", "how long to the airport" (drive, walk, transit), "take me there" (opens Maps with
  the route, from the Watch too), "remember where I parked" and "where did I park", "what's around here", and "tell
  Rowan when I'll be there" (her-messages' send, asks first). Times and distances come from the device's maps, never
  from her mind (a number she did not get is never said).

## Bars (all, or report the table as it is)

- A reviewer's blind set you never see, 120 asks (40 calls, 40 messages, 40 places; typed and dictated): right at least
  85%, wrong at most 3% (wrong: she does something other than what was asked; asking back is not wrong). Your own 90
  are reported beside it and judge nothing.
- 0 sends and 0 calls without the person's yes outside the people they chose.
- Crisis screen first on every new path that reads the person's or another person's words (R-022); another person's
  words never steer her (inject-guard's rule).
- Free and on the device (R-001); no new service, no key.

## Rules for this work

- Apple-only code does not compile on Linux: rules live in AmikaCore with tests on both ports where a Python port
  exists; pin the Apple glue by source; list the Mac tests for the lead's probe (at most 8).
- Where you could not reach Apple's documentation, write "not verified against Apple's docs" beside the claim.
- Lines the ask reader gets wrong go to the lead as a list for ask-right; do not edit its rules.
- Never weaken a test or a bar; a guard you add is shown to bite. No Compile or Stability request from you.
- Commit and push after each step, `[skip ci]`, honest gate state in the subject. Full gate exit 0 before you report.
- Made-up names, numbers and places only (D-009); they/them; no real date in a test (R-024).

## Not yours

With the app closed (awake-2: read `docs/briefs/awake-2.md` and agree on shared files first), the crisis screen, the
care rule, her-messages' guards, the ask reader's general rules.

## Reply once, with

The before and after table, the sha, what a person can now do that they could not, what the platform does not allow
(in the words that went into KNOWN_ISSUES), the Mac tests to probe, what is not measured.
