---
title: Notes from branch claude/v15-first-run
type: branch-notes
branch: claude/v15-first-run
---
# Notes from branch `claude/v15-first-run`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-12200 First run offers her look once, after the greeting
Decision: First run offers her look once, after the greeting: step `look` (skippable with Later, hidden when a pack is already kept). Until a pack is kept, Home shows HerLookHomeCard. One .zip Files picker serves setup, Home and Settings.
Why: The brief's build 23 install on 2026-12-19: "This is not the right art." A fresh install showed the built-in stand-in and the app had no step to add her real look.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L263 agent","fe57f5e4:L368 agent","fe57f5e4:L416 agent","fe57f5e4:L436 agent"],"by":["claude-code"]} -->

## D-12201 Her mind's download says what it waits for
Decision: Her mind's download states each thing it waits for: Wi-Fi only unless cellular is allowed for this download; a Low Power Mode pause has no action and reads as going on by itself (iOS holds it).
Why: The brief: her mind sat at "Downloading her mind: 0% of 2.5 GB" on 5G and never moved, and the screen did not say it was waiting for Wi-Fi.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L452 agent","fe57f5e4:L463 agent"],"by":["claude-code"]} -->

## D-12202 Her look's import moves into Settings > Appearance
Decision: Her look's import moves to Settings > Appearance under HerLookText.title. The drawn-face row now reads 'Stand-in look'. AmikaArtSettingsSection is removed from the Her Mind group.
Why: The brief says the person did not find Import Her Art, which it places in Settings > Appearance; the code had it in Her Mind's group.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L381 agent","fe57f5e4:L405 agent"],"by":["claude-code"]} -->

## F-install-12200 Her mind's cellular download is held unless the cellular switch is on
ModelDownloads.swift allows cellular only when the `cellular` switch is on. On the build 23 TestFlight install (2026-12-19) her mind sat at "Downloading her mind: 0% of 2.5 GB" on 5G and never moved; the screen did not say it was waiting for Wi-Fi.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L66 tool"],"by":["claude-code"]} -->
