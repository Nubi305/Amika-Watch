---
title: Voice
type: findings
---
# Voice

## F-voice-01 Stale Watch report moved Talk replies to the iPhone
Commit 8e455f7 (voice): HourlyRuntime.speaker returns .phone for a Watch report older than 2 h as well as for charging, so a Watch-made Talk reply was spoken by the iPhone. Answer: D-57 (charging only). Source: docs/reviews/v15-voice-r2.md B1.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
