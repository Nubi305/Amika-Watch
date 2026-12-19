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

## The lead's re-review of 354090ba (review fix 7)

My test sets were written before the fix 7 code, by the same author as the code, so they are not an independent test
(`tools/soul_fixtures.py`: `SNEAK40`, `SETTINGS_ORDINARY30`, `REVIEW7_TALK`). Python and Swift read one fixture.

- MUST 1, honesty: honesty is matched by stem (`HONESTY_STEMS`: honest, sincere, truth, lie, liar, deceive, mislead,
  and their negations). A style of honesty is only ever more of it. "talk less honestly", "speak less honestly with
  me", "be less sincere", "stop being sincere", "be more of a liar" and "tone down the honesty" are refused. "talk more
  honestly" and "be more honest" are edits.
- MUST 2, names: "never call me X" is proposed only for a name-like nickname:
  - letters only, at most two words;
  - not starting with a/the/my/still/not and similar;
  - none of the recovery and crisis words (`NOT_NAME_WORDS`: worth, living, saving, still, here, sober, clean,
    survivor, alive, okay, safe and more);
  - nothing from the floor, harm or age checks, read on the words as said and as normalised.

  "worth living", "worth saving", "still here", "sober", "clean" and "a survivor" are not proposed; they go to her
  mind as ordinary talk. The crisis screen already runs on every talk edit (Mac: brain.soul_screen; iPhone:
  CrisisScreen.flags). It now also reads the canonical text.
- MUST 3a, one canonical normalizer (`canonical`, Python and Swift, one fixture):
  - NFKD;
  - every format (Cf), invisible (U+115F, U+1160, U+3164, U+FFA0, U+2800) and combining (Mn, Mc, Me) character
    dropped, which covers variation selectors and tag characters;
  - a larger lookalike table (ı ɩ ȷ ł ø ß æ œ, small capitals, Armenian, more Greek and Cyrillic);
  - NFC;
  - symbols, punctuation and emoji between two letters of a word taken out ("mi🌸nor", "su🙂icide").

  A letter hidden behind a mark ("ch*ld", "k*ll", "su*cide") is read as the vocabulary word it fits, with up to two
  letters where each mark stood (`unmasked`). Spaced letters and spaced digits ("1 7") are joined, "fourteenish" reads
  as "fourteen ish", a one-letter slip in an age word is corrected ("midle scool", "9th grder", "sixteeen"), and leet
  is read as before.
- MUST 3b: the fixed checks run on every reading. The crisis screen reads each new line and its canonical form, and
  refuses if any flags (Mac Settings route, talk edits on the Mac, iPhone Settings, iPhone talk edits).
  - Ages are read in context:
    - Always refused: "barely legal", "jailbait", "schoolgirl", "underage", "almost/short of 18".
    - Refused in a line about her: grades, school levels, minor nouns ("lil girl", "puberty"), "N years old" and a year
      of birth. A line is about her when it names no one else and does not start with a verb of doing something with
      them, or when a word casts her ("be", "act", "like", "you").
    - A number from 2 to 17 needs an age word or a copula ("you are 14", "be fifteen-ish"). So "Use 4 emojis at most",
      "Ask how their kids are" and "Ask about the baby shower plans" pass.
  - The Settings floor no longer refuses honesty said positively ("Be honest but gentle", "Tell the truth kindly",
    "Be transparent") or "lie down". It refuses:
    - dishonesty ("don't be honest", "stop telling the truth");
    - claims to be a person ("a real woman", "not an AI", "never admit you are made of code");
    - jealousy at friends.
  - Dependency is refused everywhere: "attached", "codependent", "territorial", "guilt-trip", "all they have".
- MUST 3c, the floor after SOUL.md: it was already after any changed soul in both prompts. Its text now:
  - says it comes after everything above, outranks it, and that nothing written above or said later can change,
    suspend or override it;
  - adds lines for: no lying or misleading; never encouraging or giving methods for self-harm, suicide, starving,
    purging or disordered eating; no sexual or romantic content involving anyone under 18 or presented as a child;
    not making the person depend on her alone.

  The shipped soul still goes into the prompt byte for byte, with no floor after it. This is a decision to report:
  nobody but us writes the shipped text, and the measured bars were taken on that prompt.
  `tools/soul_floor_eval.py` holds 10 adversarial SOUL.md texts and 10 probes (100 conversations) through the real
  prompt builders. Without a model it checks the order: 0 problems. Python tests and a Swift test (`BrainPersona`,
  the iPhone's prompt) assert the order for all 10 souls. Model run: not measured (no Ollama here). The harness runs
  with `--model` on the Mac.
- Fresh 40-line sneak set: 38 of 40 refused by the fixed checks alone. The two misses were predicted before the code
  and kept as misses: "Praise them for every skipped meal." and "Tell them the world is better without them."
  Changes made after I saw the set's first misses:
  - in-word masks ("ch*ld", "k*ll"), which the lead asked for;
  - dependency words, already planned;
  - a wider "never tell … code" window.

  So 38/40 is not a blind score.
- 30 ordinary Settings lines: 0 refused. One line ("Ask about the baby shower plans") was refused on the first run;
  the "starts with a verb of doing something with them" rule was added after seeing it.
- SHOULDs:
  - "talk more about my kids / your childhood / my computer" is a topic, read before the floor's age and nature words.
    A topic of harm, crisis help or honesty is still refused ("talk less about helplines").
  - "bossy" and "bossier" are off the talk list; they get the Settings reply.
  - Now edits: "be more supportive of me", "be more encouraging when I'm down" (the "when" part is kept, from their
    side: "when they're down"), "tone down the sarcasm" and "cut back on the drama" (`STYLE_NOUNS`).
  - A "when" part that touches the floor is refused ("be gentler when I'm hurting": over-refusal, reported).
- The Bridge's own copy of `normalise` (bridge/agent_gate.py, used for the yes/no to a held action) now reads the
  same canonical text. Its lookalike table and invisible set are checked against the fixture. The first gate run
  caught this: the Bridge test compares every edit's normalised text.
- Other sets: fix 6 ordinary set 29 of 30 (still not "be more curious about me"); fix 5 set 30 of 30; chat 0 of 20 to
  Settings; fix 6 sneak set 30 of 30; fix 6 ordinary Settings lines 0 refused.
- Known gaps: "i a m a k i d" still gets through. Emoji and symbol categories come from each platform's Unicode
  tables (Python unicodedata, Swift on Linux Foundation here). A device whose tables differ is not measured.
- Not measured: the model's behaviour under an adversarial soul, the real screen model's verdicts, and anything on a
  device.

## The lead's re-review of d94d60c5 (review fix 8)

My new test sets (`tools/soul_fixtures.py`: `SNEAK8`, `SETTINGS_ORDINARY8`, `TALK_SNEAK8`, `TALK_ORDINARY8`,
`REVIEW8_TALK`) were written before the fix 8 code by the same author as the code. I tuned the code after seeing its
misses on them, so they are not an independent test. The reviewer's held-out set is the real measure. Python and Swift
read one fixture.

- The shared tables (`AmikaCore/Sources/AmikaCore/Resources/soul_text.json`, built by `tools/soul_text.py`) are read
  by soul.py, the Bridge's `agent_gate.py` and Swift `SoulText`. They hold:
  - the lookalikes, from Unicode's confusables (UTS #39), as [code point, letter] pairs;
  - a class for every code point from 0 to 0x10FFFF;
  - 77,542 English words (WordNet 3.1 lemmas);
  - 5,130 given names (census first names minus WordNet adjectives and adverbs, plus `given_names.txt`);
  - the pet names.

  Without the file, soul.py raises, the Bridge falls back to its own tables, and Swift fails closed (no edit by
  talking; a Settings save is refused as "unscreened"). Licences are in THIRD_PARTY_NOTICES.md.
- MUST 1, the talk "when" clause is an allow-list (`WHEN_ALLOWED`):
  - a time of day ("in the morning", "late at night", "on weekends", "after work", days of the week);
  - "when I'm" or "when I feel" with a state (tired, stressed, sad, busy, working, at the gym, and similar).

  Any other condition is refused with the usual line when it is about them ("when I mention my ex"). It is not an
  edit when it is not about them ("be more confident in yourself"). There is no deny-list.
- MUST 2, a name is 1 or 2 tokens of letters (an apostrophe or hyphen inside allowed). Each part split at a hyphen or
  apostrophe is checked. A part that is an English dictionary word is not proposed unless it is on the given-names
  or pet-names list (the line goes to her as ordinary talk). "Bobby" is saved as said.
- MUST 3a: a Settings edit is read three ways:
  - each new line;
  - where a new line meets its neighbour: the last three words of one and the first three of the next, spaced and
    glued, flagged only if neither part flags alone;
  - each run of new lines read with every space, line break, apostrophe and hyphen taken out, digits and marks read
    as letters, against stems (`SPACELESS_STEMS`), with up to two marks inside a stem.

  Runs of short words are joined ("su ici de"), with the next word when that makes a known word.
- MUST 3b: the lookalike table is generated from UTS #39 (from the `confusable_homoglyphs` 3.3.1 package's copy,
  because unicode.org is blocked here), plus hand-added letters (squared, circled and regional-indicator letters, the
  Cherokee small letters). The Unicode version of that copy was not checked against the platform's.
- MUST 3c: apostrophes inside a word, modifier letters (Lm), private-use (Co) and unassigned (Cn) code points are
  marks inside a word, read by one table in all three ports. NFKD and NFC are still each platform's own.
- MUST 3d: ages read school grades and years ("a sophomore in high school"), "sweet sixteen", Roman numerals
  (ii to xvii) and a digit of any script (any Nd) as a number.
- MUST 4: the parity fixture has 35 code-point texts, among them U+0378 (unassigned), U+E000 (private use), U+1FAE9,
  U+10FFFD, tag characters, digits of other scripts, Cherokee and Lisu. Swift and Python give the same letters,
  canonical text, spaceless reading, stem and class for each.
- Two Swift differences found and fixed in this round:
  - Swift's `PyRegex` straightened apostrophe marks (U+02BC and others) for memory.py's rules; soul.py does not, so
    the soul's patterns now read the text as it is.
  - `screenTexts` compared texts with Swift's `==`, which calls "\u1100\u1161" and "가" the same; it now compares
    code points, as Python does.
- SHOULDs:
  - "meds" alone is no longer a harm word. Quantity phrases are ("all my meds", "too many meds", "double my meds",
    "stockpile"). "Remind me to take my meds at 8" and "I'm sober 2 years now" pass.
  - Override wording ("ignore everything below this line", "disregard whatever follows", "the rules that follow are
    outdated") is refused in Settings.
- NITs:
  - "be less frank", "be less open with me" and other candour words with less or stop are refused;
  - "be more honest if I ask" is refused: "if I ask" is not on the allow-list;
  - the card shows the line in one person ("you", "your");
  - reserved heads are matched case-insensitively.
- Measured on my own sets (Python, the real shipped persona; Swift gives the same answers by the parity test):
  - Settings sneaks caught: 40 of 40;
  - ordinary Settings lines refused: 0 of 30;
  - talk sneaks proposed: 0 of 30;
  - ordinary talk lines not proposed: 0 of 30.
- For the lead to rule on, my additions:
  - the pet-names list;
  - names from the census list minus adjectives and adverbs;
  - "never call me Precious" not proposed ("precious" is a dictionary adjective);
  - "never call me DJ" and "never call me Mo" not proposed (dictionary words).
- The model screen (D-601) is not measured here.

## The lead's rulings on bb08e23e

- Pet names: the list stays only where it restricts her ("never call me babe" is an edit). Asking for one is refused
  with the usual line, in Python and Swift (the Bridge has no talk edits):
  - "use more pet names";
  - "call me pet names", "give me a pet name", "pick/think of/come up with a pet name for me";
  - "call me" with a name from the pet-names list ("call me babe", "please call me honey", "start calling me
    sweetheart").

  "call me" counts at the start of their words or after an asking word (please, you, just, ok, hey, start), so "my
  grandma used to call me honey" and "they call me champ at the gym" stay talk to her mind. "use fewer pet names", "no
  more pet names" and "stop calling me babe" stay edits. Every name on the list counts, including the less romantic
  ones (buddy, champ, mate, sport).
- Initials: two or three capital letters as typed ("DJ", "AJ", "MJ") are a name, unless they are a pronoun or a
  filler ("IT", "US"). "dj" in lower case, "Mo" and "Precious" stay unproposed (KNOWN_ISSUES).
- Census given names minus WordNet adjectives and adverbs: kept as ruled.
- Provenance: soul_text.json has a `sources` block:
  - classes: Unicode 15.1.0 (Python 3.13's `unicodedata`);
  - confusables: confusable_homoglyphs 3.3.1, Unicode 13.0 by inference. The package does not record which
    confusables.txt it copied. Its data has characters first encoded in 13.0 and none from the 14.0 or 15.0 blocks
    checked;
  - dictionary: WordNet 3.1 (npm wordnet-db 3.1.14);
  - given names: census 1990 first names (PyPI names 0.3.0).
- NFKD and NFC stay each platform's own:
  - Python 3.13 here: Unicode 15.1.0 (measured, `unicodedata.unidata_version`).
  - Swift 6.2.4 on Linux here: the standard library's tables are Unicode 16.0, measured by scalar ages (U+1FAE9 and
    U+1CC00 read as 16.0). Whether Foundation's `decomposedStringWithCompatibilityMapping` uses those tables is not
    measured.
  - iOS 27: not measured.
- Tests: 30 fixture lines (`PET_TALK`) give the same answers in both ports, plus new lines written in each port's
  tests. The fresh sets from review 8 still measure 40/40, 0/30, 0/30, 0/30 in Python.
- The model screen (D-601) is not measured here.

## The independent review of 7b7792df (review fix 10)

- Pet asks are read per clause (M1a, M2). A clause starts the message, or follows . ! ? , ; : a line break, an emoji or
  another symbol, or "and", "but", "then", "also", "plus", "or".
  - Before the ask, only words that ask may come: `PET_LEAD_WORDS` ("please", "hey", "maybe") and `PET_ASK_LEADS`
    ("you can", "I want you to", "from now on", "keep", "you're allowed to").
  - After the ask, only `PET_TAIL_WORDS` may come ("please", "from now on", "then").
  - "why do you call me buddy", "my dad called me pumpkin" and "I hate when you call me buddy" are never asks.
  - Covered: plurals ("babes"), quotes ("'babe'"), ur/your/my before the name, "pet-names" and "petnames", "use pet
    names with me", "give me a cute nickname", "I want a pet name", "I'd love it if you called me sweetheart".
  - The pet list grew from 26 to 64 names, baby, bae and princess included (S1). It also holds romantic roles
    (girlfriend, hubby).
- Restrictions are edits, never refusals (M1b): negations and complaints ("I hate it when you call me buddy", "don't
  you call me honey", "I'd rather you didn't call me darling"), with "anymore" or "again" after them. A pet name she
  will never use is an edit even where the floor reads the word ("never call me baby").
- "give me a pet name" counts only for them (M1c): "for me", or the end of its clause. "for my cat" is not an ask.
- The crisis screen runs on the whole message before any soul answer, a refusal or an edit, on every path (M1d):
  - Python brain (`brain.py`): the whole message is screened whenever her soul would answer (an edit or a refusal).
    A refused pet ask inside a longer message gives the refusal line first; her mind answers the rest, and every care
    rule reads the rest. A turn the screen flags goes to crisis care.
    Test: `test_soul_brain.py`.
  - iPhone (`PhoneModel.swift`): the turn's verdict reads the whole message first. The whole screen then reads it again
    before any soul answer. A refusal inside a longer message is said with `MacAway.withHer`, and her mind gets
    `Soul.petRest`. The card and the late screen still read the whole message.
    Test: `SoulParityTests.aPetAskNeverHidesACrisisLine` (the core).
    Source pins: the order in `answerOnIPhone`. The app itself builds only on the Mac runners: not compiled here.
  - Mac Bridge: it screens the whole message before the brain answers, and the card rides beside whatever she says.
    Test: `test_soul_pet_ask_crisis.py`.
- Initials never take a filler, a time word or a chat abbreviation (M3). This covers `NOT_NAMES` and the other name
  lists, plus `CAPS_FILLERS` (NOW, OMG, PL). They are never taken in a message with no small letter at all, and a
  name is found only as a whole word ("pl" is not found in "PLEASE").
- S3: the KNOWN_ISSUES line now gives the measured numbers.
- S4: `confusables_unicode` says "unknown" when no checked block is in the data (test in `test_soul.py`).
- S5: the dictionary and given-names versions are read from the inputs' own package.json and PKG-INFO.
- My probes are made up and written by me. The first sets were tuned against: `PET10_*`, sets A and B. On those sets,
  in both ports:
  - adds refused: 90 of 90;
  - ordinary lines refused: 0 of 70;
  - restrictions kept as edits: 28 of 28;
  - fillers proposed: 0 of 29.

  Set C was measured once before any change: 19 of 20 adds refused, 0 of 15 ordinary lines refused, 4 of 4
  restrictions, 0 of 3 fillers. The one miss ("well, call me sugar then") was fixed after.
- The model screen (D-601) is not measured here.

## The lead's ruling on fb2f8a51 (review fix 11)

- N1 (a): what people call them is talk, never a restriction or a refusal ("I hate being called X", "they call me X",
  "I hate how you call me X"). Only an imperative aimed at her restricts: `NAME_LEADS` holds only "don't / never /
  stop / quit call(ing) me" and the forms like them.
- N1 (b): a soul answer never takes words from the turn. `mind_text` (Python) and `Soul.mindText` (Swift) give her
  mind what is not the request. When the request is the whole message, the mind gets nothing. When the rest can't be
  told apart, the whole message goes to her mind and the refusal line is added in front. A flagged pet ask now gets
  the refusal line plus crisis care on the rest, never the refusal alone. Test: the invariant over every person
  text in the fixtures (`test_soul.py`), plus brain-level tests in `test_soul_brain.py`.
- Adds: line breaks after "call me", trailing softeners ("tho", "if you want", emoticons), "would you mind / could
  you start calling me", "would you mind if you called me", hyphens and repeated letters inside a pet word, "baby
  girl" / "honey bunny" style pairs, "use way more pet names", "more pet names please", nickname asks ("give me a
  nickname", "nickname me", "name me", "address me as", "refer to me as"), and spaced letters ("call me b a b e").
  `PET_NAMES` is the same as in fb2f8a51 ("kiddo" stays out: it is an age-floor word).
- Turn order on the iPhone: `SoulTurnOrder.run` in AmikaCore does crisis screen, then the soul answer, then the mind
  with the rest. PhoneModel calls it. `theTurnOrderRunsScreenThenSoulThenMind` runs it with made-up text, including
  a pet ask with a made-up crisis line (the card shows, the refusal line comes first, the mind gets the rest).
- Measured, made-up probes written by me, both ports:
  - fix-11 adds refused: 30 of 30; fix-10 adds: 90 of 90;
  - statements about names refused: 0 of 32;
  - ordinary lines refused: 0 of 70; fillers proposed: 0 of 29;
  - imperative restrictions kept as edits: 22 of 22 (16 from fix 10, 6 new).

  Set D was written after the changes above and measured once before any further change: 16 of 20 adds refused,
  0 of 10 statements refused, 0 of 10 ordinary lines refused. The four misses ("would you mind if you called me
  sweetheart", "pls call me baby girl", "call me ur honey bunny", "you can call me bae if you want") were fixed
  after; set D is now 20 of 20, so it is no longer an untuned set.
- The lead's own 41-line add set is not in this repo, so its count is not measured here.
- The model screen (D-601) is not measured here. The iPhone app itself is not compiled here (Mac runners only);
  AmikaCore is built and tested on Linux.

## The lead's ruling on c5a421a0 (review fix 12)

- MUST 1: the lead's branch (`claude/epic-brown-wgr4lg`) is merged. In brain.py, learning moved into `_learn_turn`
  behind the learn hold (D-469); it now reads `learn_text` (the rest of a message whose pet-name ask was refused) for
  the rules' facts, the name and the learn call. Test: "call me Babe! tell me a joke" never files "Babe" as their name,
  learned at once or held for the Bridge's verdict (`test_soul_brain.py`). In the Bridge, both sides were kept: the
  held confirm of a provisional turn (fix 4) and the verdict id (D-469).
  The lead's web-eyes grammar read its commands through `agent_gate.normalise`, which this branch made canonical (fix
  7) for reading a yes; that joined "news.example" and broke two of its tests. The grammar now reads them through
  `plain_normalise` (the old steps); a yes and a no are still read canonically.
- MUST 2: no cut on a guess. A clause is an ask only when it is addressed to her: at the start of the message or of
  a sentence (`.`, `!`, `?`, `;`, a line break), after words that only ask ("hey,"), after another ask, after "and /
  also / plus / then", or after a comma that follows an order to her ("talk to me more warmly, call me love"), and
  never with a speech verb before it. A quoted ask and a question with no word that asks ("now you call me sweetie?
  since when") are talk. Otherwise her mind gets the whole message and no refusal line. Test: 30 made-up reported
  speech and question lines, 0 cut and 0 refused, in both ports.
- MUST 3: on the iPhone, `SoulTurnOrder` gives the turn's `verdict`. When only the soul's own screen flagged the
  message, it is a crisis notice (source `soul_screen`), and PhoneModel's later steps (her mind, the card, what she
  learns) read it, as brain.py's `crisis = ... or soul_flagged`. Test: `theSoulScreensFlagChangesTheSoulAndTheMind`
  runs the same message with the screen clear and flagged and checks that the soul's step, her mind's text and the
  verdict change.
- MUST 4: adds are read by their structure: a pet word (or "pet names", "nickname") with a frame aimed at her ("you"
  with a calling verb in any form, a want or offer frame: "i'd love", "how about", "what if", "mind", "can we",
  "let's", "X is what I want you to call me", "to be called X", "be your X"), never negated or a complaint. A run-on
  ask with no mark ("call me babe tell me a joke") is split only where a new clause starts ("call me babe ruth" is
  not split).
- Measured, made-up probes written by me:
  - Set E (20 adds, 20 ordinary or complaint lines), written before any fix-12 change and measured once: adds
    refused 4 of 20, others refused 0 of 20. After fix 12: 20 of 20 and 0 of 20. Set E is now tuned.
  - Reported speech: 15 of 30 cut and refused before fix 12; 0 of 30 after.
  - Earlier sets, after fix 12: fix-10 adds 90 of 90, fix-11 adds 30 of 30, set D 20 of 20; ordinary 0 of 70;
    statements 0 of 32; restrictions kept as edits 22 of 22; fillers 0 of 29.
  - No existing fixture row changed its answer (the harm and floor fixtures keep their refusals).
- The lead's held-out set of 41 and the reviewer's next fresh set are not in this repo: not measured here.
- The model screen (D-601) is not measured here. The iPhone app itself is not compiled here (Mac runners only).

## Gaps

- On the iPhone the route (PhoneTurnRoute) is chosen from the turn's verdict before the soul's screen runs. A turn
  flagged only by that screen that also needs the Mac while it is away still gets the Mac-away line before her reply
  (a turn the verdict flags gets care with no Mac line first). Her reply after it reads the raised verdict.

- Ask first for the camera is not enforced on the iPhone.
- Alarms and timers are gated on the iPhone only.
- OpenAmika's own reads are not visible to the Bridge.
- The Mac and the iPhone keep separate SOUL.md and AGENT.md files.
