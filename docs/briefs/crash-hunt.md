# crash-hunt: she must not crash when they text her

Branch `claude/v15-crash-hunt`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile (workflow 441901642) when at most one Compile run is in progress repo-wide.

## Why (the most urgent work in the project)

The person installed TestFlight build 28 (lead 4c259e679) on their iPhone 17 Pro Max (iOS 27). They report: "She keeps
crashing", "when I text her", and "nothing seems to work on her". Every CI run is green, so the crash is on a path the
tests never run. The likely ones:

- **The real engines on a real device**: her mind (llama.cpp with Metal), the crisis screen model, her Kokoro voice
  on the Neural Engine, the VAD. UI tests use fake engines, so none of these run in CI with real files.
- **Release-only behaviour**: the TestFlight build is Release; the tests run Debug. Swift 6's runtime actor-isolation
  checks trap when a callback from a background thread (llama's token callback, AVAudio, Core ML, URLSession,
  MetricKit) runs `@MainActor` code; optimisation changes timing; `precondition` still traps in Release.
- **State only a real install has**: the mind not downloaded yet, half downloaded, or downloaded; Apple Intelligence
  off; a just-imported private art pack (phone-full, 250 frames); no App Group on the extensions (TestFlight builds
  ship with `extension_app_group=off`, D-606); no paired Mac.
- **Memory**: the mind (2.5 GB) + the crisis screen + the voice + her art; a jetsam kill looks like a crash.

A crash-reader for TestFlight crash reports is being built on `claude/v15-crash-intake`, and the person was asked
for the crash report from their iPhone. When either arrives, the lead sends it to you. Don't wait for it.

## What to build

1. **Reproduce on CI.** A Compile probe (or a job of its own) that builds the iPhone app in the **Release**
   configuration for the simulator and runs the real text path with real files:
   - a small real GGUF placed where the downloaded mind goes (`tools/mind/fetch_test_models.sh` has small models);
     if the simulator cannot run the Metal path, say so and run the same engine code on core-mac instead;
   - the real crisis screen model and the real Kokoro voice files (bundled today; the ipa-room worker is moving the
     voice to the downloads, so read it from wherever it lives on the lead);
   - type several messages, including a long one, an emoji-only one, one sent while she is still answering, and one
     right after launch; then the same with no mind downloaded and with Apple Intelligence unavailable;
   - after each, check that the app process is still alive and print any crash report (`crash_reports.py`).
   Do the same for her Lite path and with a full-body art pack imported (made-up art, never the private pack).
2. **Fix every crash or trap it finds**, each with a test that fails before the fix. Look especially for callbacks
   into `@MainActor` code from other threads, force unwraps and `fatalError`/`precondition` on the turn path, and
   anything that assumes the App Group container exists.
3. **Crashes and Hangs reachable in TestFlight builds.** The app already saves MetricKit diagnostics
   (`DeviceDiagnostics`, `DiagnosticsSection`, "Share Diagnostics"), but the section sits on the debug screen. Make it
   reachable in a Release build from Settings, so the person can share a crash from the app. Nothing is sent
   anywhere without their tap (D-188).
4. **Never a dead end.** When she can't answer (no mind, no Lite, an engine error), the chat says so in one plain
   line with what to do; it never crashes and never spins forever. The crisis card and helplines always work, with no
   model at all (R-022).

## Done when

- The Release probe runs the real text path with real files and the app survives every case, with the run id in your
  report. Every crash it found is fixed with a test.
- Crashes and Hangs can be shared from Settings in a Release build.
- Gate exit 0, Compile green (R-003). A Fable reviewer says MERGE.

Rules: R-002 claim only what was checked (say what ran on CI and what only a device can show), R-003, R-004 never
force-push, R-022 crisis with no regression, R-97200 test waits, R-024 no real date in tests, R-2201, D-009 (made-up
art only), D-188 (no third-party crash SDK), D-27801/D-27802 (the late-flag wait list stays as it is). Push only to
`claude/v15-crash-hunt`.
