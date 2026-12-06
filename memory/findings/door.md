---
title: Door
type: findings
---
# Door

## F-door-01 The turn door: a macOS-only compile error, a contaminated branch, and round 32
1) phone-turn's door (9b597030, d2e028a8, 0c7dd355, a39f7ffb) passed the Linux gate and failed Compile 47707734792: stored properties in an extension of PhoneModel (onScreened, door). Linux cannot see app-target errors; phone-turn added a Linux test that reads PhoneModel.swift for a var or let with no body in an extension (2cc8e9b5). 2) phone-turn's branch carries true-word's deed rule (not cleared for the lead), so the door reaches the lead by cherry-pick only, in order: 9b597030, d2e028a8, 0c7dd355, a39f7ffb, a58c0a78, 156dce0d, 2cc8e9b5. ways-in merged that branch before the stop arrived (merge, revert, revert of the revert): its work comes over as a net diff of its own files, never a merge. 3) Reviewer round 32 on a39f7ffb (read, plus a model of the wait): 'clear' is reported when the model screen did not run (file missing or bad: the phrase screen's nil counts as clear); a Watch turn's re-queue raises phoneTurnActive only inside its Task so a door caller can get in first; a cancelled caller makes the wait a hot loop and its turn still runs; a Watch turn has no flag up until it streams; for a typed turn the report comes before her words by timing only; kind is 'kept' from the route alone; the door accepts neither, blank, or both of text and pcm. Held by reading: one report per typed turn on every path, every door line carries its turn id, Delete All gives nil.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
