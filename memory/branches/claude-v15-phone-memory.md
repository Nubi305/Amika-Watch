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

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88701 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88700 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88702 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88703 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88701 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88704 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88705 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88702 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88706 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88707 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88703 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88708 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88709 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88704 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88710 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88711 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88705 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88712 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88713 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88706 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88714 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88715 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88707 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88716 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88717 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88708 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88718 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88719 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88709 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88720 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88721 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88710 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->

## D-88722 Phone memory files are readable while the phone is locked (iOS and watchOS)
Decision: each time her memory opens, on iOS and watchOS, MemoryStore sets `MemoryStore.fileProtection` = `.completeUntilFirstUserAuthentication` on the store's folder and on its `.sqlite3`, `-wal` and `-shm` files that exist. Files SQLite creates later take the folder's class. macOS and Linux make no protection call. A test checks the source on every platform and reads each file's attribute on an iOS or watchOS device.
Why: the lead's message: "a Watch Talk on a locked phone can read and write them. If that isn't set, set it in the app-side opener with a test".
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L820 tool","2b5c70e6:L822 agent","2b5c70e6:L829 agent","2b5c70e6:L842 agent","2b5c70e6:L860 agent"]} -->

## D-88723 Phone-memory q20 fix: the current role holder is resolved at recall, newest filing wins
Decision: for the memory-long q20 fix, the current holder of a role is resolved at recall. The newest filing of a role wins. An "old", "former" or "ex-" marker kept at filing (step 2) excludes that person. Steps 1, 2 and 4 of the plan stand. Nothing stored is changed after the fact.
Why: the lead's cross-session message: "Keep what's filed as it was said. Resolve the current holder at recall instead... a wrong guess costs one answer, not his history."
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L1052 tool"]} -->

## F-phone-88711 Phone memory release-build speed at 6481080 (Linux container, not CI, not the phone)
On this Linux container, release build, swift 6.2, 10,100 facts and 5,000 turns over 190 rounds: recall p50 4.89 ms, p95 12.00 ms, max 20.17 ms; filing p50 0.94 ms, p95 1.68 ms, max 62.31 ms. These newer numbers stand in for the 10.74 ms and 1.61 ms in F-phone-12. Parity stayed at 0 mismatches. The cold command `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` took 468 s wall: build 440 s, tests 27 s (9 tests passed).

<!-- librarian {"since":"2026-12-05","evidence":["2b5c70e6:L889 tool","2b5c70e6:L892 agent"]} -->
