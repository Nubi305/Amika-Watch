---
title: Notes from branch claude/v15-her-morning
type: branch-notes
branch: claude/v15-her-morning
---
# Notes from branch `claude/v15-her-morning`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-34700 Her-morning step 1: tomorrow's pack is built in the nightly memory pass and kept as one ready row
Decision: the nightly memory pass (MemoryNight, run on the iPhone while charging) builds tomorrow's pack: the day's events, reminders and routines, the weather, whose birthday it is, the one due follow-up, and what they told her about that day. It is stored as one ready row with the time it was made (AmikaCore TomorrowPack.swift), so her morning line can speak with no app open.
Why: the her-morning brief (docs/briefs/her-morning.md) says she has tomorrow ready before they wake and the morning works with no app open; step 1 of the brief is this pack. Device-only facts (whether iOS runs the pass) are reported as not measured.

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L31 agent","7e5dfe6a:L207 agent","7e5dfe6a:L218 agent"],"by":["claude-code"]} -->

## F-build-34700 AmikaCore full test build on this Linux box is slow: run it in the background with a log
This Linux box has 4 cores and 15 GB RAM (`nproc`, `free -g`). `swift build --build-tests` in AmikaCore/ compiled 412 steps (the build log in the session's scratchpad reached 152/412 and then 258/412). Run it as a background job with `timeout 3000` and a log file, with `export PATH=/opt/swift/usr/bin:$PATH` first. /opt/swift/usr/bin/swiftc -parse <file> (unverified) works as a syntax check on AmikaPhone files, which do not build here (F-build-26802).

<!-- librarian {"since":"2026-12-21","evidence":["7e5dfe6a:L104 agent","7e5dfe6a:L108 tool","7e5dfe6a:L152 agent","7e5dfe6a:L171 agent","7e5dfe6a:L221"],"by":["claude-code"]} -->
