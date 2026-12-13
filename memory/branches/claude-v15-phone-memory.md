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

## D-63901 Protection retry: at most once a minute while refused; unlock retries at once
Decision: while iOS refuses the file protection, `conn()` retries at most once every 60 s (`protectionRetrySeconds`, monotonic uptime clock); the protected-data-available unlock forces a retry at once, on a background queue.
Why: the lead's review nits (fable-review-core D-3 a to c): retrying on every call and on the posting thread were judged wrong.
Rejected: retrying on every call.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1562 agent","2b5c70e6:L1575 agent","2b5c70e6:L1615 agent"],"by":["claude-code"]} -->

## D-63902 'Newest holder wins' is per role word, not per role group
Decision: at recall, the newest person filed for a role word (boss, manager, team lead) is the current holder; the group is not used.
Why: a current manager and a current team lead can both stand, and per-group would hide one of them. The lead agreed.
Rejected: per-group (the lead's first ask).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1232 agent","2b5c70e6:L1267 agent"],"by":["claude-code"]} -->

## F-build-63900 Copying a .build folder into a worktree breaks the Swift build
Copying `AmikaCore/.build` into a new git worktree and building there failed with `<unknown>:0: error: missing required module 'SwiftShims'` and `PCH was compiled with module cache path`, because Swift's module cache records absolute paths. Use a fresh build in the worktree instead (the check_all rerun on a30c620 did this).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2196 agent","2b5c70e6:L2235 tool","2b5c70e6:L2238 agent"],"by":["claude-code"]} -->

## F-ci-63900 Bridge timing test test_a_late_or_broken_screen_costs fails under load
In check_all on a30c620 (a Swift build running on the same machine) the Bridge test `test_a_late_or_broken_screen_costs` failed: its 0.45 s limit was exceeded (0.74 s). Run alone it passed 3 of 3; the full Bridge run passed (3670 passed, 22 skipped). The lead is replacing the timing with an event-based wait.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2256 tool","2b5c70e6:L2258 agent","2b5c70e6:L2270 tool","2b5c70e6:L2293 agent"],"by":["claude-code"]} -->

## F-phone-memory-63900 Irregular past forms reach their verb only through a hand table; 'grew' was missing
`stem()` maps an irregular past to its verb only through a hand-written table: Python `_IRREGULAR` at amika-brain/amika_brain/memory.py line 111, Swift `MemoryRules.irregular` at about line 398. 'grew' was not in it, so 'Which town did I grow up in?' never found 'I grew up in Bend.' Adding 94 verb forms (`bled` and `bred` left out: stem() maps them to `ble` and `bre`). A scratch probe on a copy with the forms added found 22 of 22 in-block recall hits. Python and Swift must carry the same table or the parity vectors break (809 mismatches with the Swift half alone).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1954 tool","2b5c70e6:L1957 agent","2b5c70e6:L1976 agent","2b5c70e6:L1977 tool","2b5c70e6:L2054 agent","2b5c70e6:L2055 tool","2b5c70e6:L2131 agent"],"by":["claude-code"]} -->

## F-phone-memory-63901 Protection tests shared NotificationCenter.default and flaked in parallel
Two MemoryStoreTests listened on NotificationCenter.default. The one that posts `protectedDataAvailable` gave the other store an extra forced retry when they ran in parallel (phone-eval saw it in 1 of 4 runs: tried() 4, then 5). Fix in d5f4928: each test uses its own NotificationCenter, passed to MemoryStore's internal init as `notifications:`; the public init is unchanged. After the fix, 30 of 30 filter runs passed.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1778 agent","2b5c70e6:L1779 tool","2b5c70e6:L1825 agent","2b5c70e6:L1832 agent","2b5c70e6:L1856 tool"],"by":["claude-code"]} -->

## F-tools-63900 The auto-mode classifier refuses memory.py edits even after the user approved them
A Bash Python heredoc editing amika-brain/amika_brain/memory.py was denied: 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Undermining Oversight].' The user's 'Yes to all' (D-88727) was relayed through the lead and did not satisfy it. Work on the file is held until the user allows edits to it in this session's permission settings or approves the prompt. The agent stopped and reported rather than trying another route.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1218 tool","2b5c70e6:L1228 agent","2b5c70e6:L1503 agent"],"by":["claude-code"]} -->

## D-63903 Keep her memory: one passphrase-sealed file, nothing sent anywhere
Decision: her whole iPhone memory exports to one `.amikamemory` file sealed with a passphrase he types. The file has a header 'AMIKAMEM', a PBKDF2-HMAC-SHA256 key, and AES-256-GCM. The format and version rule live in AmikaCore MemoryExport.swift. Nothing sends the file anywhere; he picks where it is saved (Files, AirDrop, a cloud drive).
Why: the lead asked for it so a reinstall (the free install to TestFlight, a new phone, a lapsed 7-day install) does not lose what she knows.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2706 agent","2b5c70e6:L2743 agent","2b5c70e6:L2944 agent","2b5c70e6:L2964 agent"],"by":["claude-code"]} -->

## D-63904 Keep her memory: ciphers in their own AmikaSeal target, Linux-only swift-crypto
Decision: the ciphers (PBKDF2, HKDF, AES-GCM) are in a separate AmikaCore target, AmikaSeal (CryptoMemorySealer.swift). On Apple platforms it uses CryptoKit; on Linux it uses swift-crypto 5.1.2, pinned exactly and linked only on Linux, so the apps link none of it. AmikaCore itself stays Foundation only.
Why: AmikaCore stays Foundation only (D-07), and this Linux PC has no CryptoKit, so Linux tests need swift-crypto.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2738 agent","2b5c70e6:L2994 agent","2b5c70e6:L3003 agent","2b5c70e6:L3267 agent","2b5c70e6:L3297 agent"],"by":["claude-code"]} -->

## D-63905 Keep her memory: import replaces only with his OK; Setup row only while her memory is empty
Decision: an import into a memory that already holds something fails with notEmpty and replaces it only after he agrees, then replaces all of it; it never merges silently. Setup's 'Bring her memory from a file' row shows only while her memory has no turns and no facts (KeepMemoryWords.showsInSetup, tested on Linux).
Why: the design put to the lead: if the phone's memory already holds something, the import replaces it only after he agrees; Setup is for a fresh install.
Rejected: silent merge.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2964 agent","2b5c70e6:L3185 agent","2b5c70e6:L3212 agent"],"by":["claude-code"]} -->

## D-63906 Memory vectors: fixed clock and seeded ids, with --check run in check_all and in amika-brain.yml
Decision: tools/memory_vectors.py gives each test a fixed clock and seeded uuid ids, so two recordings are byte-identical; `--check` fails when the committed fixtures are out of date and names the first test and field. The check runs as the 'memory vectors' step in check_all.sh and in amika-brain.yml's with-the-bridge job.
Why: two recordings differed on every run (brain.json differed in the real time and random ids, e.g. 124 add_turn now values), so the parity fixtures could not be trusted.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2371 tool","2b5c70e6:L2396 tool","2b5c70e6:L2407 agent","2b5c70e6:L2534 agent","2b5c70e6:L2592 tool"],"by":["claude-code"]} -->

## D-63907 Merge the newest lead commit on origin when the named one is missing
Decision: when the lead names a commit that is not on origin, merge the newest lead commit that is on origin (17601205, then a2b3035b, then 35b922bc) and report the substitution.
Why: git error 'fatal: Not a valid object name 257d16a9' (257d16a9 was not on origin).
Why `17601205` over the older fallbacks: it is the newest lead commit on origin, and it includes parity-guard's `b330410`.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["2b5c70e6:L2473 tool","2b5c70e6:L2479 agent","2b5c70e6:L2569 agent"],"by":["claude-code"]} -->

## D-63908 The held memory.py edit stays uncommitted until the user approves it
Decision: amika-brain/amika_brain/memory.py (the q20 'boss at the new job' fix, +79/-7) stays uncommitted; it is set aside with git stash during merges and restored after.
Why: 'my edit to it was refused, so it needs your approval in this session before I commit it.'
Why the edit is stashed during merges: a merge stopped on the uncommitted notes file, and the stashed `memory.py` edit came back from the stash untouched.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["2b5c70e6:L2460 agent","2b5c70e6:L2606 agent","2b5c70e6:L2632 agent","2b5c70e6:L2643 tool"],"by":["claude-code"]} -->

## F-general-63900 Swift on Linux: 'ambiguous use of withUnsafeBytes' on a Data loop in MemoryExport.swift
Building the new MemoryExport.swift on Linux failed with `error: ambiguous use of 'withUnsafeBytes'` at line 130 (the XOR loop over the derived key). Fix that worked: replace the closure with a plain `for (i, byte) in u.enumerated() { t[i] ^= byte }`.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2804 tool","2b5c70e6:L2806 agent","2b5c70e6:L2808 agent"],"by":["claude-code"]} -->

## F-general-63901 Sealed ciphertext can be a slice: indexing it from 0 crashes the Swift test
A test crashed with 'Program crashed: Illegal instruction' in Data._Representation.subscript.getter when a sealed file's bytes were a slice that did not start at index 0. Fix: return `Data(box.ciphertext) + box.tag` from seal. The crash was not the cipher; a per-round fresh HMAC was tried first and doubled the time (7.9 s debug), then the copied keyed HMAC state was restored and passed 3 of 3 runs.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L3047 tool","2b5c70e6:L3058 agent","2b5c70e6:L3059 agent","2b5c70e6:L3064 agent","2b5c70e6:L3070 tool"],"by":["claude-code"]} -->

## F-general-63902 check_guards rejected swift-crypto as a remote package
check_guards.py's ALLOWED_REMOTE_PACKAGES allowed only the FluidAudio remote, so swift-crypto failed the guard. Fix: swift-crypto is allowed only with an exact pin (a test named test_fluidaudio_is_allowed_only_with_an_exact_pin covers the rule; a test for swift-crypto was added). After the change: 81 guard tests passed and check_guards reports 17 guards, no problems.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L3153 agent","2b5c70e6:L3169 agent","2b5c70e6:L3170 tool"],"by":["claude-code"]} -->

## F-general-63903 On Linux, SwiftUI files can only be parse-checked, not compiled
`swiftc -parse` on AmikaPhone SwiftUI files passes on Linux, but SwiftUI cannot be type-checked on Linux. Compile errors show only in the macOS Compile run.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2952 tool","2b5c70e6:L2960 agent","2b5c70e6:L3275 agent","2b5c70e6:L3280 tool"],"by":["claude-code"]} -->

## F-general-63904 Bridge test test_debug_shows_purge_backup_and_health_age_but_no_values failed once in full check_all
In a full check_all run on the merged head, test_debug_shows_purge_backup_and_health_age_but_no_values failed (it checks that a private value 171 does not appear on the debug page). It passed alone 3 of 3, and the full Bridge suite passed (3686 passed, 22 skipped). Agent's reading: the machine's live RAM was about 1719 MB at that moment. Treat as a flake under load until it recurs.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2839 tool","2b5c70e6:L2840 agent","2b5c70e6:L2841 tool","2b5c70e6:L2847 tool","2b5c70e6:L2964 agent"],"by":["claude-code"]} -->

## F-general-63905 GitHub's Python 3.13 sqlite records the same memory vectors as this PC
In amika-brain run 47630092304 (51e4a260), the with-the-bridge job ran `python tools/memory_vectors.py --check` and printed 'memory vectors: the same as a fresh recording' in about 25 s, so GitHub's recording matches the local one byte for byte.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L2590 tool","2b5c70e6:L2592 tool","2b5c70e6:L2593 agent"],"by":["claude-code"]} -->

## D-63909 swift-crypto pinned to 4.5.2 for Swift 6.2.0
Decision: AmikaCore pins swift-crypto exactly to 4.5.2, and check_all runs a check that fails if the pinned version uses @nonexhaustive.
Why: swift-crypto 5.0.0 to 5.2.0 use @nonexhaustive (33 places in 5.1.2), which Swift 6.2.0 rejects (review round 15-1). 4.5.2 is the newest release without it, with the same swift-asn1 1.7.6.
Rejected: 5.1.2 (the earlier pin).
Why the check_all guard: the lead asked for it (the step prints the Swift version and fails, with an explanation, if the pinned swift-crypto uses the attribute Swift 6.2.0 rejects).
Why 4.5.2 is the pin, as tested: it builds here on Swift 6.2.4 and the export, seal and reload tests pass (19); confirmation on the reviewer's Swift 6.2.0 container was still pending.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["2b5c70e6:L3830 agent","2b5c70e6:L3831 tool","2b5c70e6:L3834 agent","2b5c70e6:L3842 agent","2b5c70e6:L3855 agent","2b5c70e6:L3854 agent"],"by":["claude-code"]} -->

## D-63910 PBKDF2 uses CommonCrypto on Apple; the loop is for Linux only
Decision: on Apple platforms PBKDF2 uses CommonCrypto; the hand-written loop is kept for Linux only. A test checks that both give the same bytes.
Why: the lead's round 15 item for the iPhone path; the Linux loop was the only path before.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L4340 agent","2b5c70e6:L4353 agent","2b5c70e6:L4427 agent"],"by":["claude-code"]} -->

## D-63911 Import clears every screen's old words and keeps her memory and his settings
Decision: an import runs an app-wide clean-up modeled on Delete All: stale chat, the crisis screen's last turn and the prompt cache are cleared. Her memory and his settings are kept. An import is refused while Delete All is running. A turn that arrives during an import gets a line asking him to say it again, never a word about deletion.
Why: not stated (review round 15 item 15-4).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L3958 agent","2b5c70e6:L3959 agent","2b5c70e6:L4208 agent"],"by":["claude-code"]} -->

## D-63912 Compile probe lines: the lead's line first, ours last
Decision: in docs/compile/REQUEST.md the lead's probe line stays first and the phone-memory probe line goes last.
Why: compile_probe.py reads the last line of docs/compile/REQUEST.md.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L4591 agent"],"by":["claude-code"]} -->

## F-build-63901 A private struct in another file is not visible to a view in a different file
`private struct CardSecondaryButton` in AmikaPhone/Views/SetupViews.swift is not in scope from KeepMemoryViews.swift. Compile 47641222902 on f003add7 failed with find 'CardSecondaryButton' in scope. Fixed by removing private (f912e7bf).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L3625 tool","2b5c70e6:L3633 tool","2b5c70e6:L3637 agent"],"by":["claude-code"]} -->

## F-build-63902 SwiftUI fileExporter with FileDocument has no onCancellation
A cancelled save arrives as a failure. Match it with `case .failure(let error as CocoaError) where error.code == .userCancelled`. Compile 47651002157 on 3101b415 failed with extra trailing closure passed in call at KeepMemoryViews.swift:357.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L4534 agent","2b5c70e6:L4535 agent","2b5c70e6:L4539 agent","2b5c70e6:L4550 tool"],"by":["claude-code"]} -->

## F-build-63903 A local named relay hides the relay method inside the turn function
Compile 47651002157 and IPA 47651003880 on 3101b415 failed at PhoneModel.swift:1644 with cannot call value of non-function type 'StreamRelay'. Fix: call self.relay(...) (77e1f9f4).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L4529 agent","2b5c70e6:L4531 tool","2b5c70e6:L4550 tool"],"by":["claude-code"]} -->

## F-phone-memory-63902 WAL checkpoint cost on Linux
Forget that and a replace each end with a WAL checkpoint. On a 2.2 MB store of made-up data on this Linux PC: debug Forget that 0.017 s, replace 0.040 s; release Forget that 0.013 s, replace 0.028 s. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L4049 tool","2b5c70e6:L4242 agent"],"by":["claude-code"]} -->
