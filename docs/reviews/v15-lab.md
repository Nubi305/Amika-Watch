# Review: claude/v15-lab at 1c0f991

Independent review by the lead's reviewer (read-only, tests re-run at that commit). Findings were reproduced
with a probe or read in the code, as each one says. Fix the blocking ones on your branch, each with a test that
fails before the fix; say for each non-blocking one whether you fixed it, and why not if not.

**Verdict:** fix

**Tests re-run:** At 1c0f991, in a fresh worktree: Bridge pytest 84 passed (1 deprecation warning). AmikaCore swift test (Swift 6.2.4, Linux): 101 tests in 16 suites passed. Probes, each run then deleted: a Swift test suite (negative Talk leg, 8-hour check on baseline/custom runs, all tries lost, early wake-word pass) and a pytest probe that posted the Swift-made report JSON to /diagnostics (422 with the negative leg, 200 without it; 422 for a 501-character label). CI: run 46817923090 at 1c0f991 was cancelled (bridge job passed; apple and wc-pair never finished). Run 46820190242 at dcff36a: bridge passed, wc-pair failed on the pair_activate bug above, apple still queued. The Watch and iPhone app code could not be compiled here and was reviewed by reading. The worktree /tmp/rev-lab has been removed.

## Blocking

### B1. `.github/scripts/wc_pair.py`

The script calls `simctl pair_activate` on an existing pair even when that pair is already active. simctl then exits 37 ("This pair is already active"), the script raises CalledProcessError and prints no UDIDs. In ci.yml, the step `read IPHONE WATCH <<< "$(python3 .github/scripts/wc_pair.py)"` hides that failure, because bash -e does not stop on a failed command substitution. The step passes with empty IPHONE and WATCH, and the next step runs `xcodebuild -destination "id="`. The wc-pair job this branch adds is therefore red on GitHub's macos-26 image, which ships with active iPhone+Watch pairs.

**Failure scenario:** I read this from a real CI run. Run 46820190242 (dcff36a, whose wc_pair.py and wc-pair job are the same as 1c0f991's) has wc-pair = failure. Log: `simctl pair_activate A8A17A8A-...` exit status 37 "This pair is already active", then `xcodebuild: error: missing value for key 'id' of option 'Destination'`. The run at 1c0f991 (46817923090) was cancelled before wc-pair got a runner. So CI cannot go green at this commit; the brief's judge 3 requires it. Fix: skip pair_activate when the pair is already active (or ignore exit 37), and make the step fail when the script fails.

### B2. `AmikaCore/Sources/AmikaCore/Lab.swift`

The Swift side and the Bridge disagree on negative timings. The legs that cross devices (LabTalkTurn: watchToPhone, phoneToWatch) use a clock offset that LAB.md itself says is only good to ±RTT/2. On top of that, WatchLab.armTalk measures the offset only when none is stored, so a stale offset is reused indefinitely. A short leg can therefore come out negative, and nothing clamps or drops it. bridge/diagnostics.py declares min_ms/p50_ms/p95_ms/max_ms/mean_ms with ge=0, so one negative leg makes the Bridge refuse the whole report with 422. The results are kept in UserDefaults on both devices and the Lab has no reset, so every later 'Send report to Bridge' fails with 'Bridge error 422' until Talk timing is run again with no negative leg.

**Failure scenario:** I reproduced this end to end. A Swift probe built LabTalkTurn(watch: recordEnd 100.000, firstAudio 101.900, playbackStart 102.000; phone: received 100.050, bridgeSent 100.060, bridgeReplied 101.800, replySent 101.850; offset 0.08 stored from an earlier ping run), giving watchToPhone = -30 ms. LabReport.merged(...).json() was posted to the Bridge's /diagnostics in the test client: HTTP 422, results.4.min_ms 'Input should be greater than or equal to 0'. The same report without that line returned 200. Fix: allow signed values for the cross-device legs on the Bridge (or drop or flag negative legs in Swift), and measure the offset again each time Talk timing is turned on.

### B3. `AmikaCore/Sources/AmikaCore/Lab.swift`

BatteryRun.eightHourResult judges spec 23.3 ("Run Amika for 8h with hourly ON, no Talk", Watch must keep at least 20%) on runs of any kind, including Baseline (no Amika) and Custom (which can include Talk). WatchLab.publishBattery (AmikaWatch/Views/LabView.swift:278) records the result for every kind. BatteryRun.result() limits judging to .amikaIdle, so the 8-hour check is inconsistent with it and the code comment above it. The report then shows a spec Pass or Fail for a condition that was never tested, which breaks R-002.

**Failure scenario:** Reproduced with a Swift probe: BatteryRun(kind: .baseline) losing 2%/h, 8.5 h of 10-minute samples, gives eightHourResult status=.pass, value 83.7, budget_source 23.3. A .custom run also gives .pass. LAB.md suggests a baseline run first and then an Amika run 'the same length'. If the baseline covers 8 h and the Amika run is shorter (for example the 4 h run for spec 8.2), the report keeps 'Watch after 8 h: Pass' from the run with no Amika. Fix: guard on `kind == .amikaIdle`, and add a test.

## Non-blocking

1. A run where every try failed reads 'not measured' and is never reported as a failure. LabResult.timings returns .notMeasured whenever no timing came back, whatever `lost` is. A probe confirmed it: Look with 5 of 5 lost gives status notMeasured, summary 'not measured'; WC round trip with 0 of 100 pongs gives the same, and a test asserts it on purpose. PhoneLab.record also drops notMeasured results. So a Look that always times out looks in the report exactly like a check that was never run, and never shows as Fail or as a Known Issue (spec 23.2: 'Do NOT hide slow performance').
2. The Watch after 8 h check (Lab.swift eightHourResult) reads the absolute battery level at 8 h, and LAB.md never says to start fully charged. A probe: an amikaIdle run starting at 60% and losing 5.0%/h (inside the 23.2 budget) is a Fail at 19.2%. Tell users to start at 100%, or judge 100 minus 8 h of drain.
3. Battery results depend on run order. publishBattery and publish on both devices overwrite battery_watch / battery_phone with every run, so a baseline run (status info, no budget) finished after an Amika idle run replaces the judged 23.2 result. Extra drain over 4 h is computed only when a non-baseline run is published after a baseline exists, so a baseline done second never yields it. LAB.md does say to run the baseline first.
4. Wake word: WakeWordTally.results passes when every completed try was a hit, whatever the count (probe: 3 hits of 3 tries gives Pass '3 of 3'), but LAB.md:125 says 'Pass only with 20 of 20'. Nothing calls wakeDetected() and wakeDetectorAvailable is never set, which is expected with no detector in this build. Even so, 'She woke by mistake' is offered and records wake_false although she cannot wake.
5. PhoneLab.report always sets watchOS: nil, so the report and markdown always say 'Watch: unknown'.
6. The Bridge caps label at max_length=500 and refuses the whole report with 422 above that (probe: a 501-character label gives 422). The iPhone TextField has no limit. Cut the label to 60 characters in Swift before sending.
7. Look end to end stops the clock when the lookReply arrives, but the 23.2 budget it is judged against is 'description spoken'. LAB.md:81 says she starts speaking 'in the same instant': speak() is called in the same handler, but AVSpeechSynthesizer start-up time is not measured, and with voice off she does not speak at all.
8. Digest fetch times only the iPhone-to-Bridge forced refresh, yet it is judged against 23.2's 'Pull to refresh -> new digest', which on the Watch also includes the WatchConnectivity legs.
9. The wc-pair job takes a second macOS runner on every push, alongside `apple`. In run 46820190242 `apple` sat queued while wc-pair ran. Its pass condition (at least 1 pong of 20) is weak.
10. GET /diagnostics validates every stored row again. If CHECKS ever loses a value, one old row makes the whole list return 500 (only 90-day retention protects against this).

## Claims not checked (R-002)

- The CI result at 1c0f991 is unknown. Run 46817923090 was cancelled mid-way through 'iOS build + UI tests'. The run before it (76a4f40, 46812169334) failed: WatchLabUITests could not find rows past talk_watch_to_phone, and PhoneLabUITests failed its accessibility audit (Contrast failed / Text clipped). The fixes in 1c0f991 (non-lazy ScrollView+VStack, primary-colour text, .wrapping()) have never been through CI. I read the new app code (labAsk, selfTestWC, ports.reachable, the PhoneLab MCP step, the Watch list) and found no compile errors.
- LAB.md:69-70 says the cross-device legs' error is 'at most half the best ping's round trip'. That holds only when the offset is measured; the stored offset is then reused with no age limit.
- LAB.md:135-136 says her answer to 'What's my PC doing?' is 'not stored'. That is true on the device, but the question and answer go through Bridge /talk to OpenAmika under session lab-<uuid>, and whether OpenAmika's memory keeps them was not checked. The claim that answering requires a tool (spec 18.3) is also unchecked.
- LAB.md:119: '1% steps' battery resolution is marked 'not measured', which is fine under R-002.
- The claim that the wc-pair job proves a real paired-simulator WatchConnectivity round trip has never passed on CI.
