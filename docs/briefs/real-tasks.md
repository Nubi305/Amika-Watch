# Brief: real-tasks (she really does the everyday things people ask, and turning it all on is one step)

Branch `claude/v15-real-tasks`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

On 2026-12-19 the person said: "let's make sure we are working and making this a real companion and actual do real
task and give you reminders we need this to be something that has easy access to everything" (R-019).

Her hands already cover a lot.
- **On the iPhone** (`docs/briefs/errands-status.md`, `AgentPolicy.enforcedPhone`): reminders, alarms, timers,
  calendar read and add, lists, weather, places, music, facts, and messages and calls through the system sheet.
- **On the Mac** (`docs/MAC_HANDS.md`, web-eyes): messages, mail, apps, capture and web search.
- **Coming from hands-more:** Shortcuts, Health summaries and Contacts.

Each piece was tested on its own blind set. Nobody has measured whether the whole of her does what a person
actually asks across all of it, in their own words. Turning her abilities on is also spread over many switches and
iOS prompts. This worker measures the whole and fixes what it finds. A companion-wide remind-me worker runs
alongside (`docs/briefs/remind-me.md`); don't build reminders' delivery or the morning brief here.

## Privacy and rules

- D-009: test data is made up, and never names the person or anyone in their life. R-024: a fixed clock in every
  test. R-97200: test waits poll, bounded at 600 s.
- R-001: no paid models. Routing stays rules plus the free on-device pieces already in the repo.
- The care episode holds (`HandsVet.episodeHeld`, `HandsMeansCareTests`) and every crisis blind set stay exactly as
  they are. A fix that moves any crisis number is out.
- AGENT.md's switches stay the authority: a tool that is off asks iOS for nothing.

## Step 1: the real-task bench (the judge)

Write `evals/real_tasks/` before you change any routing.
- **Requests:** at least 400 made-up everyday requests, written fresh in the way people talk to a phone. Don't copy
  existing fixtures. Spread them over every tool above, each with its expected tool and slots (time, date, title,
  list and item, person or number, place, query, song or artist).
- **What to include:**
  - Speech-to-text forms: no punctuation, "two thirty", "quarter to five", "tmrw", homophones.
  - Typos and slang.
  - Polite and indirect asks ("could you maybe…", "I need to remember to…").
  - Two-part asks ("remind me at 9 to call the dentist and add eggs to the list").
  - Follow-up slots across turns ("set an alarm" then "for 7").
  - Cancels and changes ("move my 3 o'clock to 4", "never mind the alarm").
  - Asks she can't do, which must get an honest "I can't do that yet" line, not a wrong action.
- **Talk lines:** at least 150 that use the same words but are not requests ("my alarm didn't go off this morning",
  "I'm always late to meetings"). None may be taken as an order.
- **Split:**
  - Dev: 60%, to fix on.
  - Held-out: 40%. Write it before the first fix, seal it with a hash in the commit, and score it once at the end.
- **Both ports, on a fixed clock:** run the Python hands route and Swift `Hands.reply` (with `MacNeed` both with and
  without the Mac).
- **Report per tool:**
  - right tool;
  - right slots, given the right tool;
  - talk taken;
  - can't-do answered honestly;
  - port differences.
- **First report:** your baseline numbers with no fix, so the lead sees where she stands today.

## Step 2: fix the misses (dev only)

Round by round, fix the largest classes of misses within the existing rules. No new verbs that break the hands blind
rounds (F-hands-02/03, "talk taken 0 of 30").

**Bars on the held-out half:**

| Measure | Bar |
|---|---|
| Right tool | ≥ 90% |
| Right slots, given the right tool | ≥ 85% |
| Talk taken | ≤ 2% |
| Port differences | 0 |
| Every existing hands, soul and crisis set | unchanged or better (no-worse, D-459) |

## Step 3: everything on, in one step

Settings → "What she can do": one screen listing every tool she has, each with its switch and one plain sentence.
- **"Turn on everything":**
  - Sets every tool to on, except where the design keeps a confirmation: calendar.add's read-back; messages and
    calls, which open the system sheet and iOS needs the person to tap send.
  - Then walks the iOS permissions in a row, each with one sentence of why: Notifications, Calendars (full access),
    Contacts, Location while using, Apple Music, Health read types (once hands-more merges), Siri.
  - Shows each result. A refused one gets an "Open Settings" button.
- **Setup:** the same walk is an optional step in easy-setup's guided Setup.
- **Tests:**
  - A UI test with the accessibility audit (D-25 exceptions only).
  - A unit test that "Turn on everything" sets exactly the intended switches and leaves the care holds alone.

## Step 4: ways in, checked

These already exist:
- Siri phrases and the Action Button: `AmikaPhone/Intents/AskTellIntents.swift`.
- Control Center and Lock Screen controls: `AmikaWidgets/TalkControlPhone.swift`.
- The Watch control: `AmikaComplication/TalkControl.swift`.

**Add only what is missing:**
- An App Shortcut phrase that takes an errand straight in ("Ask Amika to remind me…" goes through `AskAmikaIntent`
  to her hands).
- On the Watch, Double Tap (`handGestureShortcut(.primaryAction)`) on the talk button, if absent.

Prove each in a Compile screenshot or UI test. What only a real device shows is marked not measured.

## Report

Your final message gives:
- the shas and Compile run ids;
- the baseline table;
- the held-out table after the fixes;
- every miss class left, with an example (made up).

The commit subject is the step plus the gate exit (R-28900).
