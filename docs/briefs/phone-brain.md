# Task: phone-brain (branch claude/v15-phone-brain, continues claude/v15-lite)

The user's iPhone is an iPhone 17 Pro Max (user, 2026-12-02): it has Apple's on-device model (Foundation Models),
which Lite Amika already uses as a fallback (docs/LITE.md). His Mac is an Intel laptop where her reply starts after
about 8 s (docs/KNOWN_ISSUES.md "Your Mac"). So on his hardware the iPhone is probably the faster mind. Let the
iPhone answer live turns when it is the faster one, as herself: with her memory, her rules and her voice path, not
as a labelled emergency stand-in (docs/DECISIONS.md D-70).

## What to build

1. Who answers this turn: a rule in AmikaCore (plain logic, tested on Linux). A setting with three values: Auto
   (default), Mac, iPhone. Auto chooses the iPhone when its model is available and the Mac's first word has lately
   been slow (median of the last 5 turns over 3 s) or the Mac cannot be reached; it chooses the Mac when the Mac
   is fast, and always for a turn that needs what only the Mac has (a Look, mail and approvals, anything her tools
   do). A turn the iPhone's model refuses or fails goes to the Mac in the same turn, never a canned refusal in
   her voice; if the Mac is not there, Lite's existing error path.
2. Her memory on the iPhone's path. Before the model answers: ask the Bridge for what her brain's recall would put
   in her context for this message (amika-brain memory.py `recall`: core facts, matching facts and turns; no model
   call) through a new authed Bridge route, with a budget of 300 ms; over budget or unreachable: the core facts
   cached on the iPhone from the last good answer (kept like the persona summary, wiped by Delete All). After
   the turn: hand his words and her reply to the Bridge so her brain files the turn as it files its own; queued
   while the Mac is away (AmikaCore RetryQueue), dropped by Delete All.
3. Her rules hold on this path exactly as on the Mac's: the crisis card (phrase backstop on the iPhone, and the
   Bridge's guard screening his words in parallel when the Mac is reachable, D-60, D-68), the medical note, the
   honesty rule (D-65; another session is porting it to AmikaCore: use theirs, do not write a second one), quiet
   hours, who speaks (D-57), unknown-sender mail never read out (D-59), her persona as verbatim excerpts.
4. Streaming: the model's words go out as they come, sentence by sentence, each sentence spoken with the voice
   Lite already has, in the same `talk_reply` shapes a Bridge stream gives the Watch (AmikaCore StreamRelay), so
   the first sound follows the first sentence, and Stop and barge-in work as on the Mac's path.
5. Honest label: a reply made on the iPhone stays marked (the capsule Lite shows), worded "on iPhone" when Auto or
   the user chose it and "lite" when it is the fallback for a failure.
6. The Lab (docs/LAB.md): per brain, the time from the end of his message to her first word and first sound,
   the last 10 turns each, and which one Auto would pick now and why.

## Files you own

AmikaPhone/Services/LiteAmika.swift and the other Lite files, AmikaCore LiteMode.swift and a new BrainChoice.swift
with tests, a new Bridge module for the recall and filing routes with tests. amika-brain's brain.py and memory.py
are another session's: add what you need as a new module there with one registration line, and name it in your
report. In shared app files add calls only (F-voice-02).

## How it is checked

- AmikaCore tests: the choice rule in every case of 1, the cached facts, the queue and Delete All, the label.
- Bridge and amika-brain tests: recall through the route equals recall in the brain for the same message; a turn
  filed through the route is recalled by the Mac's brain on the next turn; nothing of his is logged.
- Every rule of 3 on this path, with a fake model (the seams session's tests are the pattern).
- AmikaCore `swift test`, Bridge pytest, amika-brain pytest, `.github/scripts` pytest, bandit, lint_isolation.py,
  `swiftc -parse` on app files touched.
- Not measurable here: the on-device model exists on no runner or simulator. Say so; the Lab screen is how the
  user gets the numbers on his iPhone.
