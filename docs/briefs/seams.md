# Task: seams (branch claude/v15-seams)

Find the places where two pieces of Amika were built on different branches, tested against a stand-in of each other,
and never run together; write the test with both real pieces; fix what it shows.

One was found by accident on 2026-12-02 (F-merge-02; docs/DECISIONS.md D-68): the Bridge sent the crisis card on
streamed turns and no app showed it. amika-watch-bridge/tests/test_care_on_every_path.py and
AmikaCore/Tests/AmikaCoreTests/StreamCareTests.swift are the model of what to write.

## What to do

1. List the seams. Sources: every fake or stand-in in the tests (amika-watch-bridge/tests/*fakes*.py, classes named
   Fake*/Stub*/Mock* in tests, Swift test doubles), every `ctx.state[...]` key one module sets and another reads,
   every Watch Connectivity message one side encodes and the other handles (AmikaCore WCMessage.swift against
   AmikaWatch/ViewModels and AmikaPhone/Models), every Bridge route against the Swift client that calls it
   (contract fixtures cover shapes, not behaviour), every feature that must hold on each Talk path (whole reply,
   streamed, live dialog, Lite on the iPhone, wake on the iPhone, the Mac app when it merges): crisis card, medical
   note, honesty rule (D-65 in docs/DECISIONS.md), quiet hours, Delete All, D-57's "who speaks", mail from unknown
   senders (D-59), approvals.
2. For each seam: a test that runs both real pieces. Bridge: the real app from tests/conftest.py's client with the
   real modules. Swift: AmikaCore logic end to end; for app code that cannot be compiled here, move the rule into
   AmikaCore and test it there, leaving the app a one-line call (as StreamRelay.careNotice did).
3. Each gap the test shows: fix it, smallest change, and record it (what broke, since which merge, the test).
4. A table in docs/SEAMS.md: seam, the two pieces, the test that joins them, result (held / fixed / not testable
   here and why).

## Files you own

docs/SEAMS.md, new test files (amika-watch-bridge/tests/test_seam_*.py, AmikaCore/Tests/AmikaCoreTests/Seam*Tests.swift).
Fixes go where the bug is; keep each to the smallest change and name the file in your report so its owner knows.

## How it is checked

- Every seam test fails without its fix (show the failing run's line in the report for each gap found).
- AmikaCore `swift test`, amika-watch-bridge pytest, amika-brain pytest, `.github/scripts` pytest, bandit as ci.yml
  runs it, lint_isolation.py, `swiftc -parse` on app files touched.
- Report: seams listed, held, fixed, not testable; nothing run on a Mac or a device is "not measured".
