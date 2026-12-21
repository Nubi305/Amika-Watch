# ipa-room: get the app back under 200 MB with real room to grow

## Why

TestFlight run 50655562666 (lead 88cc173c5, the crisis fix) archived fine, and then `check_ipa.py` refused the
upload: the .ipa is **205.2 MB**, over the **200.0 MB** limit. Build 28 (run 50568447460, lead 4c259e679) was at
exactly 200.0 MB, so any change pushes it over. Since build 28:

| Part | Build 28 | Now |
|---|---|---|
| iPhone app without the Watch app | 178.4 MB | 182.0 MB |
| her voice and VAD (bundled models) | 83.9 MB | 83.9 MB |
| crisis screen (bundled model) | 70.9 MB | 70.9 MB |
| the rest of the iPhone app | 19.3 MB | 22.9 MB |
| Watch app | 21.5 MB | 23.1 MB |

(compressed sizes, from the two upload logs). The growth is new code and resources: VRMKit, VRMRealityKit and
Live3DTune linked into the iPhone app (live-3d), the Watch's SileroVAD.mlpackage now also in the iPhone app (voice-turns;
the iPhone already bundles `silero_vad` from PhoneModels), and the Watch's own growth.

**The 200 MB limit is a bar. Do not raise it, skip it or add an allowance** (AGENTS.md). Fix the size.

## The ruling (lead)

Her Kokoro voice (`kokoro_ane` 82.8 MB, `kokoro_g2p` 1.6 MB, `kokoro_lexicon` 10.4 MB in
`PhoneModels/phone_models.json`) moves from `bundled` to `downloaded`. She can only speak with an on-device mind,
which is already downloaded after install (2.5 GB), so her voice comes with that download. The crisis screen, the
meaning factors and the VAD stay bundled: crisis screening must work the moment the app is installed, with nothing
downloaded (R-022).

## Steps

1. **Measure first.** Add a per-part listing to `check_ipa.py` (or a separate script it calls) that prints the
   largest files and Mach-O binaries in each app, so the next size problem names its cause. Test it in
   `test_check_ipa.py` with a made-up .ipa.
2. **Voice downloads.** Move the three Kokoro entries to `delivery: downloaded` and wire them into
   `AmikaPhone/Services/ModelDownloads.swift` and the setup screens so:
   - when her mind downloads, her voice comes with it (one download, one progress line, honest sizes);
   - when the person uses the Mac as her brain without the mind on the phone, the voice can be downloaded on its
     own (about 95 MB) and the app says so plainly;
   - until the voice is there she replies in text, and nothing pretends to speak; the crisis card, its helplines
     and the check-in never wait on the voice;
   - a failed or paused voice download says so, like the mind's does.
   Remove the Kokoro files from the bundle in `project.yml` and keep `check_ipa.py --models` honest about what is
   bundled and what is downloaded.
3. **The duplicate VAD.** The iPhone app now carries the Watch's SileroVAD.mlpackage and `silero_vad` from
   PhoneModels. Keep one if both are the same model; if they differ for a reason, say why in a comment and keep both.
4. **Tests.** Unit tests for the download plan (voice with the mind, voice alone, text until the voice is there,
   crisis never waiting); update every test and UI probe that assumed a bundled voice. Test waits poll, bounded at
   600 s (R-97200); tests never use the real date (R-024).
5. **Gate and Compile.** `bash .github/scripts/check_all.sh` exit 0, then one Compile. Report the new .ipa size from
   a TestFlight `mode=rehearsal` run if the workflow offers one without upload, otherwise the lead runs the upload.

## Done when

- The .ipa is at most **180 MB** (20 MB of room), measured by `check_ipa.py` on CI, not estimated.
- The crisis screen is still bundled and works with nothing downloaded.
- Gate exit 0, Compile green, every change has tests (R-003).

## Rules that bind this task

R-001 free models only, R-002 claim only what was checked, R-003 tests before push, R-004 branch work, never
force-push, R-022 crisis screening on the phone with no regression, R-97200 test waits, R-024 no real date in tests,
R-2201 they/them in comments and docs, D-009 privacy (no private art or voice in git). Push only to
`claude/v15-ipa-room`. Commit subjects name the step and the gate's exit (R-28900).
