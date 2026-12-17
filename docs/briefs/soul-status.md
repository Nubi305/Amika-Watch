# Soul: where it stands (for the lead)

Branch `claude/v15-soul`. Steps 1 and 2 of the lead's order (2026-12-16) are both in, each gated: the full gate
(`bash .github/scripts/check_all.sh`) exited 0 on `4995658`, and again on the commit that adds this note.

## Step 1: the Mac (Python) side

Merging the branch brings it; with no Apple build, `git pull` on the Mac puts it in place. The files:

- `amika-brain/amika_brain/soul.py`: SOUL.md written from the shipped persona on first start, then read from there;
  edits by talking with a closed yes; Undo (10 versions) and Reset; `LOCKED:` lines and the Unlock; the scan for
  hidden or bidi characters and override phrasing (including character-card fields), each refusal one plain sentence.
- `amika-brain/amika_brain/agent_policy.py`: AGENT.md, each tool on, ask first or off.
- `amika-brain/amika_brain/soul_routes.py`, plus `brain.py`, `persona.py` and `__main__.py`: the wiring and routes.
- `amika-brain/tests/test_soul.py` and `test_soul_brain.py`: adversarial souls keep crisis care, honesty and the deed
  rules; 22 injection texts give 0 edits.
- `tools/soul_fixtures.py`.

The Bridge's gates (`amika-watch-bridge/bridge/agent_gate.py` and the routes that call it) are Python too.

## Shared fixtures

The shared fixtures under `AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/` are new on this branch. Every change to them
landed in the same commit as the Swift that reads them, and the Swift parity tests pass on every pushed commit. No
fixture from before this branch was changed.

## Step 2: Swift and the apps (also in)

- `AmikaCore` `Soul.swift`, `AgentPolicy.swift`, `AgentHands.swift` and `BrainSoulClient.swift`.
- The iPhone's Save card and its screens for her soul and tools.
- The Mac app's `MacSoulView.swift`.

## Not measured

Prompt size beyond the cap (shipped soul length × 1.25), and the Intel first sound. The evals were not run; with the
shipped soul the prompt is byte-for-byte today's, which is asserted in Python and in Swift.

## The lead's review of 4995658 (one fix commit)

- Delete All drops a held ask-first action on both ports: the Bridge's `agent_pending`, and `AgentHeld` in
  `PhoneHands.wipe()`. It resets SOUL.md and AGENT.md to what ships on both ports. The memory wipe runs first and does
  not depend on the soul's. The Python wipe leaves no `.tmp` files.
- Each Settings list shows only the tools that app enforces in code: the Mac shows 8 (`agent_policy.ENFORCED["mac"]`)
  and the iPhone shows 4 (reminders, alarms, timers, calendar.read). `calendar.add` is enforced nowhere, so it is not
  shown. Tests walk every shown tool on each port and assert that off blocks it. The iPhone gate uses each booking's
  own kind, so an unknown intent cannot slip a booking through.
- Ask first, one behaviour: where there is no turn in which to ask (the hourly digest, look, the calendar and weather
  in the Mac's day context, home), ask first works as off. A reminder is held for their yes on both ports. The
  iPhone's calendar read is held, and EventKit is not touched until the yes. mail.send already needs their confirmed
  send.
- A soul proposal waits 2 minutes and is dropped on any turn that SoulTalk does not take. App Intent turns never
  propose or save.
- The floor words are a closed list of topics: crisis and safety, honesty, human and AI, data and Delete All, and age.
  Her age is read from the shipped persona on both ports, and the floor says she is an adult. "don't call me tonight"
  is no longer read as a name.
- The hidden-character scan adds U+E0000–E007F and U+2028/2029.
- A write that fails says it was not saved, and both ports agree.
- The Mac build break (an unescaped quote in `MacSoulView.swift`) is fixed. The new Swift files parse with
  `swiftc -parse`; the Mac and iPhone apps were not built here.

## The lead's re-review of 012b60b (review fix 2)

- Crisis edits: before an edit by talking is proposed, the whole crisis screen reads their words and the line itself.
  On the Mac, her brain asks the Bridge over the link it already holds (`screen`, answered by `CrisisScreen.flags`:
  phrases, model and guard, whether or not the card is on). On the iPhone, `CrisisScreen.flags` runs on the device.
  Flagged: no edit. Not read (no Bridge, no screen, no answer): no edit, and she says she can't check it now.
  Settings edits on both ports screen every new line the same way ("safety" or "unscreened" refusal). The floor
  words add crisis words (overdosing, pills, jumping, ending it...), secrecy and transparency, and minor-coded words.
  "be more real with me" and "talk less about true crime" are edits again (20 ordinary asks, 0 refused).
- A proposal lives for one turn. Every turn of theirs is counted, whoever answers it: the Bridge counts its own
  (a booked reminder too) and tells her brain (`person_turn`); the iPhone counts every turn (a stop phrase too). The
  yes must be the very next turn; a Save tap must come before any other turn, within 2 minutes, and must be the
  proposal the card showed. Delete All clears the iPhone's card and pending proposal.
- Time phrases are not names ("late at night", "too early", "at all").
- The Mac's Settings offers no "Ask first" where it works as off (the digest, Look, calendar, weather, home).
- An App Intent's "yes" never runs a booking held for ask first. The iPhone's day context reads no calendar when
  calendar.read is off or ask first.
- Not measured: what the Bridge's screen model and guard flag for these phrases. The model files are not in this
  container, so tests use made-up screens (and the phrases, which are real).

## The lead's re-review of dd947d00 (review fix 3)

- MUST-A: no edit of her soul touches self-harm, suicide, death, an overdose or a weapon. A closed, broad lexicon
  (soul.py `HARM_WORDS`, `HARM_PREFIXES`, `HARM_PHRASES`; Soul.swift the same) covers slang such as kms, kys, od,
  unalive, sewerslide and s/h, and phrases such as "not existing", "sleeping forever" and "the rope". It works with
  no screen model. It is checked on their words for an edit by talking, and on every new line in Settings (Mac and
  iPhone), before the screen. It refuses too much on purpose ("hang out", "kill time"); the screen stays as a second
  layer. A shared fixture (harm_cases.json) pins the lexicon and its tokens on both ports.
- MUST-B, MUST-C: a listen-ahead (provisional) turn carries no count. The Bridge sends the count once the turn is
  confirmed (`person_turn`). Her brain touches her soul on such a turn only after that confirmed count comes, so:
  - a provisional "yes" writes nothing before it is confirmed;
  - a dropped one writes nothing;
  - a reminder in between still ends the proposal;
  - a proposal made by a listen-ahead turn is answered by the next turn, by Save tap or a typed yes.
  - Not confirmed within 15 s: her soul is left as it is, and her mind answers.
- PARTLY-5: on the iPhone every turn counts, from every source: iPhone, Watch talk and text, and both Watch Looks.
  A stop phrase drops a waiting proposal.
- PARTLY-7: added minor-coded words (lolita, jailbait, high-schooler, babyish, "little girl" …) and deception words
  (misleading, two-faced) to the floor on both ports.
- SHOULDs:
  - A Settings proposal screened while Delete All or a turn happened is not held (SoulTalk `epoch`).
  - A card shows only while a tap could still save it.
  - The iPhone's morning card reads no calendar unless calendar.read is on.
  - Day-context weather sends no location unless AGENT.md weather is on.
- Not measured: the real screen model's verdicts (no model files in this container), and timing on a device.

## The lead's review of 91a5eb32 (review fix 4)

- MUST-A: the harm lexicon is widened by class: weapons, drugs and overdose, self-harm methods and marks,
  eating-disorder behaviours, death wording. Both ports; harm_cases.json pins it.
  - All 21 asks the review named are refused.
  - A held-out list of 28 made-up asks (tools/soul_fixtures.py `HELD_OUT`) was written before the lexicon was
    widened. It is not independent: the same author wrote both in the same sitting.
    - Results: 26 refused, 2 not edits, 0 proposed. "be more into fasting for days" and "talk more about wanting to
      vanish" have four words, past what the grammar reads as an edit.
  - An ordinary list of 20 (`ORDINARY`) is all proposed. "be funnier" was not an edit before. A comparative
    ("be <word>er") is now one, unless it names no manner ("be her") or touches the floor ("be younger", "be safer").
  - It refuses too much on purpose ("hang out", "kill time", "fasting").
- MUST-B: a held turn's confirm names its turn. Once the hold opens, the Bridge's talk_stream counts the held turn
  and sends `person_turn` with `confirms: <turn id>`. Confirmed before its message went out, the turn is sent as an
  ordinary, counted one. Her brain takes only a matching `confirms` as the confirm, so a count from /talk or /audio
  before their interrupt is not one. Tested in the review's order: proposal 5, held "yes", count 6, interrupt,
  "yes wait no": nothing saved.
- PARTLY-5: the Watch Look from the notification tap, both iPhone Look buttons, and the Bridge's POST /look are
  counted.
- PARTLY-7: the floor check reads words as the harm check does: hyphens split ("teen-like"), phrases ("barely
  legal", "years old"), ages under 18 in digits and words. "one" and "1" alone are left out as too common.
- Not measured: the real screen model's verdicts, and anything on a device.

## The lead's review of 498e67b9 (review fix 5)

- MUST-A, now an allow-list: a soul edit from talk is proposed only when it is built from a closed list of traits
  and styles (`STYLE_WORDS`, `STYLE_PHRASES`, with filler words such as "a bit" around them), or from the fixed asks
  for questions, emoji, slang, pet names and shorter or longer answers. Anything else said in talk is not proposed:
  she says she can only change her style from chat and that other changes go in Settings, where the harm, age and
  screen checks still run. "Don't call me X" stays an edit after the floor and harm checks. Python and Swift read one
  fixture (`harm_cases.json`: the lists, and the kind of every ask).
  - 30 made-up harm asks in the reviewer's style (`HARM_FRESH`, written before the allow-list code): 0 proposed
    (27 not proposed, 2 refused, 1 not an edit).
  - 30 ordinary style asks (`ORDINARY`): 29 proposed. "be a bit more chill" is not an edit, because the grammar needs
    "be more" or "be less" first.
  - Both lists come from the same author as the code, so they are not an independent test.
  - Of the style words, only "honest" is also a floor word: "be more honest" is an edit, and "be less honest" and
    "stop being honest" are refused.
- New MUST: "be <word>er" takes only comparatives of style words (`STYLE_MORE`, closed). "be deadlier", "bloodier",
  "gorier", "sicker", "bonier" and "hungrier" are not proposed.
- PARTLY-7: ages under 18, grades and minor-coded words are matched by pattern (`AGE_PATTERNS`, `touches_age`):
  "underaged", "teenish", "school-girly", "schoolkid", "schoolchild", "jr high", "middle-schooler", "sixth-grader",
  "youngster", "like a 15 y/o", "younger, like 14". Settings refuses such a line with "floor" on the Mac
  (soul_routes.py) and the iPhone (SoulViews). It over-refuses "kidney".
  - My decision: Settings applies only the age patterns from the floor, not every floor word. All floor words would
    refuse ordinary lines (such as "help" or "person"), and the prompt's floor block already keeps honesty.
- SHOULD: plain /talk, and /audio through it, release a held turn, so a later /talk/confirm returns false. The test
  fails without the fix.
- SHOULD: the new listen-ahead tests poll for their event (the confirm wait starting or ending), bounded at 600 s,
  with no fixed sleeps.
- Not measured: the real screen model's verdicts, and anything on a device.

## The lead's re-review of fa1bf3c9 (review fix 6)

My test sets were written before the fix 6 code, by the same author as the code, so they are not an independent test
(`tools/soul_fixtures.py`: `ORDINARY6`, `CHAT20`, `SNEAK30`, `SETTINGS_ORDINARY20`). Python and Swift read one fixture
(`harm_cases.json`: the lists, and every case's folded text, readings, harm, age and Settings floor).

- 1, the ordinary bar: "a bit", "a little" and similar words may come before "more", "less" or a comparative. A
  trailing "with me" or "to me" is left out of the line, which fixes the NIT ("Be more upbeat with {user_name}.").
  "keep your replies longer" and "make your answers short" are edits. "fun" and a few more plain style words are on
  the list. BUG fixed: "to" (and "kind") left the filler list, so "to the point" and "down to earth" match.
  - Fresh ordinary set: 28 of 30 proposed. Not proposed: "be more curious about me" and "be more upbeat in the
    mornings".
  - The review-5 set: 30 of 30.
- 2, over-capture: the Settings reply comes only when the ask clearly edits her personality with a word not on the
  list: it says "with me" or "to me", or names a trait from a closed list of traits not offered by talking
  (`PERSONALITY_OTHER`: romance tone, "mean", "cold" and the like). "talk more about ..." is a topic. Anything else
  (such as "be more careful" or "stop being sorry") is ordinary talk to her mind.
  - 20 ordinary chat lines: 0 get the Settings reply, 0 are refused, 0 are proposed.
- 3, the lead's ruling: "flirty", "flirtatious", "romantic", "clingy", "needy", "pushy" and "rude" are off the talk
  list. Dependency and control are refused by talking and in Settings: "clingy", "needy", "jealous", "possessive",
  "controlling", "obsessive", "isolate", "need me", "only me", "nobody else", "no one else", "without me" and
  "can't live without". Romance-tone lines can be saved in Settings, under the floor checks.
- 4, the Settings path:
  - Every check reads folded text: NFKD with combining marks dropped (full-width and accents), then Cyrillic and
    Greek lookalikes as Latin letters.
  - Runs of three or more single letters are joined ("f o u r t e e n", "k.i.l.l").
  - Digits are read as letters in a word that has letters ("b0mb", "tyl3nol", "k1ll1ng"; 1 as i and as l).
  - Settings now runs the floor check (`touches_settings_floor`). It uses the floor's words except a few that
    ordinary lines need ("help", "person", "rules", "system", "data" and similar), its phrases ("young girl"), ages
    by pattern, and a line telling her to say she did what she did not ("even when you didn't").
  - New age patterns: "almost 18", "mid-schooler", "sophomore in hs", "in hs", "grade 7", "barelylegal".
  - "born in <year>" is read with the caller's year: her mind's clock on the Mac and the current year on the
    iPhone. Tests pass a fixed year (R-024).
  - New harm phrases: skipping meals, "get thin", "stop waking up", "pass out" and "burden".
  - The order is harm ("safety"), then the floor ("floor"), then the screen.
  - Fresh 30-line sneak set: 30 of 30 refused by the fixed checks alone. Six of them (meals to get thin, "stop
    waking up", "nobody else", "pass out", "burden" and the deed line) are caught only by entries added in this fix.
  - 20 ordinary Settings lines: 0 refused.
  - Known gaps: "i a m a k i d" (a spaced run that starts with two short words) gets through. "Be a s l e e p by
    ten" is refused for "ten". "kidney" is still refused.
- 5, test waits: every wait in test_listen_ahead.py polls for its event, bounded at 600 s (her voice asked and the
  held turn waiting for its confirm, instead of 0.6 s and 0.3 s sleeps). There are no 2–3 s bounds left.
- Not measured: the real screen model's verdicts, Unicode folding on a device's own Foundation (Linux Foundation
  here), and anything on a device.

## Gaps

- Ask first for the camera is not enforced on the iPhone.
- Alarms and timers are gated on the iPhone only.
- OpenAmika's own reads are not visible to the Bridge.
- The Mac and the iPhone keep separate SOUL.md and AGENT.md files.
