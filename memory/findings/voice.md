---
title: Voice
type: findings
---
# Voice

## F-voice-01 Stale Watch report moved Talk replies to the iPhone
Commit 8e455f7 (voice): HourlyRuntime.speaker returns .phone for a Watch report older than 2 h as well as for charging, so a Watch-made Talk reply was spoken by the iPhone. Answer: D-57 (charging only). Source: docs/reviews/v15-voice-r2.md B1.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-voice-02 Rewriting a region of a shared Swift file by slice dropped another piece's code
voice-b commit 243cb9f replaced PhoneVoice (AmikaPhone/Services/PhoneAlwaysListening.swift) from 'func say' to the end of the class with a script and so deleted alive-b's lip-sync (startMouth, VoiceMouth.shared.stop). A merge was clean and took the deletion; review r4 caught it. Restored in ff97bcc with a source-scan test (theIPhonesVoiceStillFeedsHerMouth). When editing a file other pieces also change: replace exact lines, then diff the file against the lead (git diff origin/claude/epic-brown-wgr4lg -- file) and read every removed line.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
