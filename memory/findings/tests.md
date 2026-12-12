---
title: Tests
type: findings
---
# Tests

## F-tests-1401 Three honesty tests fail by the clock: day_care.repair drops 'Did you eat yet?' on a Saturday evening
On 2026-12-05 at 20:21 UTC (a Saturday), amika-brain pytest failed in tests/test_brain_protocol.py::test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote[...Did you eat yet?...], tests/test_bridge_live.py::test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial and tests/test_seam_bridge_paths.py::test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial: the reply lost 'Did you eat yet?'. honesty.repair_text keeps it; the her-day rule (day_care.repair, brain.py:647) drops it as her day given to him, since the weekend evening scene holds the word. The same three fail on a clean eedb04b and on parity-guard's 2c2fa7d, and pass with TZ=America/Los_Angeles or TZ=Asia/Tokyo (12:21 and 05:21 local). The tests do not pin the brain's clock.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-tests-2100 Full AmikaCore suite under load: a 2 s verdict bound missed
Under the full AmikaCore suite (2441 tests in 450 suites) the clean-verdict test with a 2 s bound failed: 'Suite StopPhraseVerdictTests failed after 87.083 seconds with 1 issue.' The clean and flagged cases now use a 120 s bound; the late-verdict case keeps a short bound and expects not a stop.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1074 tool","89d01067:L1079 agent"],"by":["claude-code"]} -->

## F-tests-2101 A new Watch reply needs its tally raised in WatchReplyFenceTests
Adding a reply to the Watch in PhoneModel.swift fails WatchReplyFenceTests: everyReplyToTheWatchPassesTheOneGate() failed after 50.108 seconds with 1 issue. Fix: raise the PhoneModel.swift tally from 10 to 11 and name the new sender in a comment (endTalkQuietly). Fixed in 4116c09.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L598 agent","89d01067:L610 agent"],"by":["claude-code"]} -->

## F-tests-2102 Script tests must run with the gate's interpreter
Plain `python3 -m pytest` on .github/scripts fails with `ERROR .github/scripts/test_watch_reply.py` and `Interrupted: 1 error during collection`. Run with amika-watch-bridge/.venv/bin/python (PY in check_all.sh): 562 passed, 1 skipped.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1497 tool","89d01067:L1499 tool","89d01067:L1511 tool"],"by":["claude-code"]} -->
