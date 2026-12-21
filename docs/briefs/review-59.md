# review-59 (Fable): crash-hunt's lead merge and sweep

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report:
send_message to the lead's session is refused from worker sessions.

## What to review

Branch `claude/v15-crash-hunt`. Fable said MERGE at `1142ffdee`. Since then:

1. `3f0b60c76`: merge of the lead `26b92e056` (crash-shield + crash-proof). In it, crash-shield's `SubsystemGuard`
   replaces this branch's `MindCrashGuard` (the step-down of her mind after a crash in her work; its UI now says
   Try again).
2. `617b6509b`: sweep: isolation sites 4 and crash-audit item 1 made `@Sendable`; lint checks kept closures and split
   notification adds; the iPhone dSYM kept.

Review the diff `1142ffdee..617b6509b` minus what came from the lead (`git diff 26b92e056...617b6509b` shows what
crash-hunt adds over the lead).

## Checks

1. The step-down still holds after the swap. A crash inside her mind's GPU work moves her to the CPU, and a crash in
   CPU work turns her mind off until Try again or the next build. Only crashes while the app is in front count
   (D-56405). Try again brings her back. Is every case in MindCrashGuardTests still covered by a test against
   SubsystemGuard? Name any case that lost its test.
2. Nothing was lost in the merge: D-56402 (Chat says what's missing when nothing can answer), D-56403 (Crashes and
   Hangs in Settings > About in every build), D-56404 (@Sendable makeRequest, clock, onPrefixSaved), D-56406
   (release probe gated by AMIKA_PROBE).
3. The sweep's @Sendable changes. For each site, is the closure really called off the main actor, and does the
   change compile under Swift 6 strict concurrency? Do lint_isolation and lint_crash bite (turn each new rule off:
   does a test fail)?
4. Crisis screening is untouched (R-022): no change to the order of the crisis screen and her reply on any path.
5. Run `python3 .github/scripts/lint_crash.py`, `python3 .github/scripts/lint_isolation.py` and the Swift tests that
   touch these files (`swift test --filter 'MindCrash|SubsystemGuard|Isolation|NoMac'` in AmikaCore, with
   PATH=/opt/swift/usr/bin:$PATH).

## Verdict

MERGE or NOT YET. List MUSTs (bugs, lost behaviour, missing tests on a stated decision) and SHOULDs, with file:line.
Say what you ran and what you did not (R-002).
