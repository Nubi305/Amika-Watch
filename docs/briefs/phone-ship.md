# Task: phone-ship (branch claude/v15-phone-ship)

The goal (docs/PHONE_FIRST.md): everything she needs reaches his iPhone with no Mac, at a known size. Today:
- Kokoro (95.9 MB: Kokoro ANE 82.8, lexicon 10.4, G2P 1.6, Silero 1.1) downloads only from the Bridge
  (`bridge/model_manifest.json`, `LiteVoice.swift:75-104`). Hugging Face is blocked on purpose
  (`models.invalid`, `AmikaVoiceKit.swift:13`).
- No CI step reports the .ipa size: ipa.yml:75-77 prints only the uncompressed total (F-phone-04).
- Her mind will be a GGUF of about 2.5 GB (phone-bakeoff picks the file).
- The crisis screen is about 35-130 MB (phone-crisis).

## What to build

1. **One manifest of the phone's model files:** name, version, URL, SHA-256, size, licence, and bundled or
   downloaded. Generated from or checked against the Bridge's manifest where the same files appear.
2. **Kokoro and the screen model in the app** if the .ipa stays ≤ 200 MB. Otherwise a pinned download like the mind.
   No Bridge needed for her voice.
3. **The download of her mind.**
   - Before the download: her model's size and licence, and Wi-Fi only unless he allows cellular. (App Review
     4.2.3(ii): disclose the size and ask first.)
   - Resumable, with background `URLSession` `resumeData`. The SHA-256 is checked before use.
   - Excluded from backup. Protection `completeUntilFirstUserAuthentication`, so a locked phone can read it.
   - Never logs his data.
   - The URL comes from the manifest. A public host that serves the exact file is allowed: Hugging Face for model
     weights is a deliberate exception to `models.invalid`. Record it as a decision for the lead to confirm.
4. **The first run before her mind arrives:**
   - she answers as "lite" (labelled), or with the Mac if he has one;
   - the download's progress shows on Home and in Settings;
   - the onboarding step is small: ask the lead how it fits phone-amika's screens.
5. **ipa.yml reports the compressed .ipa size and a per-asset table.** check_ipa.py fails above 200 MB. The Watch
   app's own size is reported too.

## How it is checked (the judge)

- ipa.yml run on the lead branch after the merge (the lead dispatches it): .ipa ≤ 200 MB. The table lists every model
  file.
- Tests:
  - resume after a kill mid-download (a fake server);
  - a SHA-256 mismatch rejected and retried;
  - backup exclusion and the protection class set;
  - Delete All keeps or removes the files as Settings says.
- A UI test: with no Bridge, her voice works from the bundled Kokoro.
- AmikaCore `swift test`, `check_all.sh`, `check_guards.py`, `swiftc -parse` on app files you touch.

## Files you own

- `LiteVoice.swift`'s download source.
- The new manifest and a new AmikaCore `ModelFetch*.swift`.
- ipa.yml, check_ipa.py and its tests.
- project.yml resources (model files only).
- The new download views.

Ask the lead before touching onboarding or Home (phone-amika's) beyond a call.
