---
title: Notes from branch claude/v15-review-63
type: branch-notes
branch: claude/v15-review-63
---
# Notes from branch `claude/v15-review-63`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-58800 Review-63 verdicts: checkup MERGE with SHOULDs, mind-up NOT YET
Decision: checkup `0ac34fadf` is MERGE with SHOULDs; mind-up `a7e598c73` is NOT YET with three MUSTs (get the lead merged and one Compile green; move the memory guard from the mind object's creation to the model load; fix the 12B header and the file-check lines that break once both merge).
Why: checkup's five checks held (nothing personal reaches the report, read-only and bounded for her memory, chat, learning and check-ins). mind-up's guard runs only when the mind object is made, and the checkup merge breaks two of its lines.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L418 agent"],"by":["claude-code"]} -->

## F-checkup-58800 Checkup Compile 50762634937 simulator report
Compile 50762634937 on claude/v15-checkup 42e777354 is green, and CheckupUITests.testCheckupRunsEndToEndAndReportsNumbersOnly passed in 100.8 s. The simulator report (iOS 26.2) reads: launch cold 7991 ms FAIL; mind, voice, crisis, first audio, battery all NOT MEASURED [not installed]; summary 17 pass, 1 fail, 0 timed out, 0 error, 11 not measured. So her mind, voice and Watch probes never executed in CI.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L362 agent"],"by":["claude-code"]} -->

## F-checkup-58801 Delete All does not wipe checkup reports in tests
`CheckupModel.shared.wipe()` at `AmikaPhone/Models/PhoneModel.swift:1391` (claude/v15-checkup) can be removed without any test failing. The mutation run that removed it passed the Delete All tests, so nothing holds the kept reports wiped.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L309 tool","2ebe795a:L371 tool"],"by":["claude-code"]} -->

## F-ci-58800 claude/v15-mind-up has no Compile run
All 22 runs on claude/v15-mind-up are Character workflow runs (17 success, 3 failure, 2 cancelled). No Compile has built its three app files. TestFlight run 50809848222 at be1084391 uploaded the lead's build (archive, upload and export succeeded; the entitlement was not read).

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L205 tool","2ebe795a:L209 tool"],"by":["claude-code"]} -->

## F-merge-58800 Trial merges with be1084391 conflict in two files
Trial-merging claude/v15-checkup with the lead be1084391 conflicts in `docs/compile/REQUEST.md` (keep both sides). Trial-merging claude/v15-mind-up conflicts in `AmikaPhone/Services/ModelDownloads.swift` (lead's `probeMind` against mind-up's `mind(for: choice)`; keeping both resolved it and the swiftc parse passed).

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L49 tool","2ebe795a:L58 tool","2ebe795a:L66 tool"],"by":["claude-code"]} -->

## F-mind-up-58800 CheckupReport.model returns nil for the 12B name
`CheckupReport.model("gemma-4-12b-it-qat-q4_0")` returned nil when run in the trial merge. `CheckupReport.swift:181` lacks `qat`, so the checkup header reads `mind none` for the 12B. docs/MIND_UP.md:247 says the header already names the mind, which is not yet true.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L418 agent"],"by":["claude-code"]} -->

## F-mind-up-58801 Mind-up memory guard runs at mind creation, not model load
In claude/v15-mind-up, MindLoadGuard.verdict runs when the mind object is made (`PhoneHerMind.swift:173`, `if mind == nil`), not at each GGUF load. The GGUF loads at the first reply and again after every idle unload (MindGovernor.swift:11, 300 s), unguarded. A memory kill there steps the shared crash guard down for her current mind too.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L418 agent","2ebe795a:L141 agent"],"by":["claude-code"]} -->

## F-mind-up-58802 Delete All keeps the mind choice
In claude/v15-mind-up, `ModelDownloads.swift:558` `wipe()` clears the consent and the files but not `amika.mind.choice` (HerMindChoice.key), so the choice survives Delete All. Reviewer SHOULD.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L209 tool","2ebe795a:L418 agent"],"by":["claude-code"]} -->

## F-mind-up-58803 Mind-up crisis numbers match their eval runs
The crisis table in docs/MIND_UP.md (claude/v15-mind-up a7e598c73) matches runs 50747443377 (Gemma 4 12B QAT Q4_0) and 50747430627 (gemma3 Q4_K_M) line for line. 12B ALL s1/s2 0.638/0.687 vs gemma3 0.517/0.675; 0 cases worse than gemma3 under D-367.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L190 tool","2ebe795a:L195 agent"],"by":["claude-code"]} -->

## F-tests-58800 Hung-step mutation runs must be killed by timeout
With the checkup's bound timer (G13) or cancel handler (G16) switched off, the hung-step tests do not finish; they were stopped with `timeout` (rc 124 at 150 s). Give such runs a timeout and read the started-but-not-finished tests from the log.

<!-- librarian {"since":"2026-12-21","evidence":["2ebe795a:L304 tool","2ebe795a:L309 tool"],"by":["claude-code"]} -->
