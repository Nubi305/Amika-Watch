---
title: Notes from branch claude/v15-phone-memory
type: branch-notes
branch: claude/v15-phone-memory
---
# Notes from branch `claude/v15-phone-memory`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-88700 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88701 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88702 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88703 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88704 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88705 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88706 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88707 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88708 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88709 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88710 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88711 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88712 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88713 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88714 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88715 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88716 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88717 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88718 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88719 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88720 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88721 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88722 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88723 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88724 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88725 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

**Removed 2026-12-06:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L1052 tool"]} -->

## D-88726 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-88727 The user approved the memory.py role fix, the junk-fact filter and her-warmth's pushes to its branch
On 2026-12-05 the user answered "Yes to all" to three questions put to them by name:
- phone-memory edits amika-brain/amika_brain/memory.py and its Swift twin for "who's my boss" (role synonyms, old/former marker, current holder at recall; F-memory-01, q20).
- phone-eval adds the junk-fact filter ("not mentioned", "unknown" ...) to ollama.py facts, MemoryLearnCall.parse and tools/memory_vectors.py, with parity; then F-phone-35.
- her-warmth may push to claude/v15-her-warmth and dispatch character.yml there (its push had been refused by its session's permission check).
Not covered by that answer (not asked in it): the D-243 scorer change and counting "Don't say that." in the crisis scorer's minimizing list; both stay the user's.
Rejected: reading "Nothing is off limits" as approval of specific edits (the permission check refused it as undermining oversight).
Why: Asked directly after the permission check refused my reading of 'Nothing is off limits' as approval; the user replied 'Y

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-88700 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88701 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88702 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88703 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88704 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88705 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88706 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88707 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88708 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88709 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88710 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88711 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## F-phone-88712 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

**Removed 2026-12-06:** deleted from findings/phone.md by hand

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-63900 Keep her memory: MemoryExport and KeepMemoryWords stay in AmikaCore for now; moving them to AmikaSeal is a later cleanup
The lead's decision (2026-12-06, round 15): `MemoryExport.swift` and `KeepMemoryWords.swift` stay in `AmikaCore/Sources/AmikaCore` in the round-15 sha. The Watch links AmikaCore, so it carries code it cannot use (it cannot export or import her memory). Measured share of this work: iPhone +0.2 MB, Watch +0.1 MB installed (IPA 47658246879 on the lead 2bb34773 vs 47657438623 on phone-memory 8dd3149f; check_ipa rounds to 0.1 MB, bytes not measured), inside the ±0.2 MB bar.

Rejected for now: moving them into the iPhone-only `AmikaSeal` target before the review (module move = risk for 0.1 MB). Later cleanup: move them to AmikaSeal (or another iPhone-only target), and move their tests (`MemoryExportTests`, `KeepMemoryWordsTests`, `FableRound15KeepTests`) with them; `MemoryStore.exportMemory/importMemory` reference `MemoryExport`, so the store side needs a seam first.
Why: The lead's call: the Watch's 0.1 MB is not worth a module move before the review.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
