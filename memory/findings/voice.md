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

## F-voice-03 Intel Mac voice numbers: her own voice is slower than real time, Kokoro fp32 is not
Run 46971494324 (macos-15-intel, i7-8700B 4 cores, 14 GB, stand-in voice model). Genie on CPU: RTF mean 1.86 Japanese, 2.45 English (1.5 to 3.8), first sound 2 to 24 s, load 36 to 81 s, peak 5.3 to 5.5 GB. Kokoro fp32: RTF 0.74, first sound 1.4 s, 0.5 GB. Kokoro int8: RTF 1.76 (slower than fp32). Decision D-69: live replies on Intel use Kokoro fp32; her own voice for lines made ahead. The user's 6-core Mac: not measured.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
