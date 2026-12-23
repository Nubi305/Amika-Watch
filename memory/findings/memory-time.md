---
title: Memory time
type: findings
---
# Memory time

## F-memory-time-4100 MemoryUITests testMemoryAuditAtTheLargestTextSize fails: no fact row on screen at XXXL
Compile 50522203813 (claude/v15-memory-time fd1e9c8, probe AmikaPhoneUITests/MemoryUITests): 10 passed, one failed: testMemoryAuditAtTheLargestTextSize, MemoryUITests.swift:37 'no fact on the memory screen'. Its screenshot (phone-memory-xxxl) shows the demo banner, the search field and the 'She may still hold this in other words' note filling the screen; openFromSettings waits 10 s for a memoryFact without scrolling, and List does not create rows off screen. The memory-time promises section is not on that screen (empty in the seed) and that header predates the branch (d46a40d), so the cause is not this branch. No earlier run of this test was found in recent ci.yml or Compile runs, so whether it ever passed is not measured. Fix (not done): swipe up in openFromSettings until a fact exists, as openFromHome does.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-memory-time-4101 memory-time recall time after S1–S5 (memory-long recall_ms, model-free, Linux)
Measured on claude/v15-memory-time at 0d05dca and fd1e9c8 against the pre-memory-time tree 9d7432c, old and new run in turn, two runs each, seed 1. Swift median: old 23.55 and 25.0 ms, new 28.1 and 31.9 ms (max old 39.9/52.4, new 65.5/44.5). Python median: old 1.75 and 1.95 ms, new 3.2 and 3.35 ms. in_prompt was 21 in every run. The one-write use-count change (D-4105) did not visibly reduce the extra time. An earlier timing had shown old at 19.85/19.3 ms (Swift) and 1.4/1.4 ms (Python), on a less busy machine. Not measured on a phone.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L2011 tool","f14121cb:L2016 agent","f14121cb:L2247 agent"],"by":["claude-code"]} -->

## F-memory-time-4102 F-memory-time-4100 fixed: MemoryUITests scrolls to the first fact; Compile 50568679767 green
MemoryUITests.openFromSettings now swipes up (at most 6 times, 5 s wait each) until the first memoryFact exists. At 68152bd (gate exit 0), Compile 50568679767 succeeded with the probe AmikaPhoneUITests/MemoryUITests: all 11 tests passed, testMemoryAuditAtTheLargestTextSize included.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-memory-time-4103 A greeting counts only when it stands alone
follow_up_moment(message) returns 'greeting' only for a bare greeting: 'Hi!' is a greeting, but "Hi. I can't go on.", "Hi! I can't go on.", 'Morning, I feel hopeless' and 'hey, I want to die' return None. So words of crisis never reach the follow-up path through the message itself; only calm=False covers the flagged turn. The first version of the test (a greeting with crisis words) passed on the old memory.py, so it did not test the fix and was rewritten.

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L2877 agent","f14121cb:L2882 tool","f14121cb:L2886 agent","f14121cb:L2872 tool","f14121cb:L2876 agent"],"by":["claude-code"]} -->

## F-memory-time-4104 MemoryUITests XXXL audit: element-less Dynamic Type/Text clipped failure once; now through steadyAudit
Compile 50584727188 (b263b00) failed testMemoryAuditAtTheLargestTextSize on two element-less issues (Dynamic Type unsupported, Text clipped); the element seen at evidence was gone at the audit 73 s later. 956111c moved that test to AuditRules.steadyAudit; Compile 50589784888 green, all 12 MemoryUITests passed, but the XXXL audit found 0 failures on its first attempt, so the retry was not exercised: whether it was a flake or is cured is not measured.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->
