---
title: Notes from branch claude/v15-phone-pocket
type: branch-notes
branch: claude/v15-phone-pocket
---
# Notes from branch `claude/v15-phone-pocket`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-20900 Device day report: versioned key=value text, end lines=N, parsed by tools/device_day_report.py
The Lab's Device day (Settings > About & Debug > Lab > On this phone > Device day) gives one numbers-only report the user copies and pastes back: first line 'AMIKA DEVICE DAY v1', key=value lines, '-' = not measured, last line 'end lines=N' so a cut paste is refused. AmikaCore DeviceDayReport writes it; tools/device_day_report.py reads it into B6, B7-run/unlocked/locked, B8, B9-battery/heat, B10 as pass/fail/not measured; anything but where=phone judges nothing. Bar constants are tested equal in Swift and Python (DeviceDayParserTests). Meta is app build, model SHA-256, hardware model id (never the phone's name), iOS version.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-pocket-20900 Phone-first audit of Lab checks 5, 8, 13, 14
Check 5: Watch<->iPhone legs are Mac-free; Bridge stages and budget need the Bridge. Check 8: Mac-free but samples only while the Lab is open, no per-Talk B9. Check 13: iPhone column Mac-free, Mac column needs the Mac. Check 14: Mac-free but lacked miss reasons, memory warnings, prefix path, on-phone B6 and tok/s: Device day (LAB.md check 15) adds them. Jetsam is not visible to the app: relaunches stand in for evictions (not measured directly).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
