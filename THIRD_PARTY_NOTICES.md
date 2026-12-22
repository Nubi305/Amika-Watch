# Third-party notices

Code in this repository that is ported from, or adapted from, other projects. Each file also carries the notice in its
header.

## uLipSync

- Used in: `AmikaCore/Sources/AmikaCore/ULipSync.swift` (MFCC vowel matching, ported from C# to Swift).
- Source: https://github.com/hecomi/uLipSync (Runtime/Core: Algorithm.cs, LipSyncJob.cs, Profile.cs).
- Not copied: uLipSync's sample profiles, Unity-chan or any other assets.

```
The MIT License (MIT)

Copyright (c) 2021 hecomi

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

## Code that ships inside the apps

Read at each project's own pinned source on 2026-12-06 (raw.githubusercontent.com at the tag the build uses).

### llama.cpp (her mind on the iPhone)

- Ships as `llama.framework` in the iPhone app: the official `llama-b13004-xcframework.zip` release of
  https://github.com/ggml-org/llama.cpp, pinned by SHA-256 in `tools/mind/fetch_llama_xcframework.sh` (tag `b13004`).
- License: MIT, `LICENSE` at tag b13004, "Copyright (c) 2023-2026 The ggml authors" (full text below).
- Inside it, ggml's CPU matrix code `ggml/src/ggml-cpu/llamafile/sgemm.cpp` carries its own MIT notice,
  "Copyright 2024 Mozilla Foundation" (read at tag b13004; same MIT terms as below). Whether that file is compiled
  into the release XCFramework's arm64 slice: not verified.
- Any other third-party code in llama.cpp's tree, and whether it is linked into `llama.framework`: not read, not
  verified (the release's own file list was not inspected here).

```
MIT License

Copyright (c) 2023-2026 The ggml authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### FluidAudio (her voice on the iPhone, and Silero VAD)

- Linked into the iPhone app through `AmikaVoiceKit` (Swift package https://github.com/FluidInference/FluidAudio,
  `exact: "0.18.5"`, the TTS trait only).
- License: Apache License 2.0, `LICENSE` at tag v0.18.5 (the standard text; its appendix's copyright line is left as
  the template's placeholder, so the file names no copyright holder). No `NOTICE` file at that tag (404), so
  Apache 2.0's section 4(d) has no NOTICE text to carry. Its `Package.swift` at v0.18.5 declares no package
  dependencies of its own.
- Full text: https://www.apache.org/licenses/LICENSE-2.0 (the same text as FluidAudio's `LICENSE`).

### VRMKit (her live 3D look on the iPhone)

- Linked into the iPhone app as a Swift package: https://github.com/tattn/VRMKit, `exactVersion: 0.12.0` in
  `project.yml` (tag 0.12.0, commit 34ef46a8c59b2c1de0cf97bb5b534f170bcae148), products VRMKit and VRMRealityKit
  (with its prebuilt MToon shader libraries; VRMRealityKit brings VRMKitRuntime, which also runs the Linux spring
  check in `tools/live3d/springcheck`). Its `Package.swift` at 0.12.0 depends on swift-simd-compat (next entry).
- License: MIT, `LICENSE` at tag 0.12.0, "Copyright (c) 2018 Tatsuya Tanaka" (full text below). Its own test models
  are not used or bundled; the VRoid sample the app's Debug build carries comes from the VRM specification's
  repository (below).

```
MIT License

Copyright (c) 2018 Tatsuya Tanaka

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### KSCrash (the crash shield's native catcher, iPhone and Watch)

- Linked into the iPhone and Watch apps as a Swift package: https://github.com/kstenerud/KSCrash, `exactVersion:
  2.6.1` in `project.yml` (tag 2.6.1, commit c3882b4db5e810a8ed4148b79cab29a173d4c5c5), its Recording product only
  (with KSCrashRecordingCore and KSCrashCore, which it needs). LOCAL-ONLY (decision D-27808): none of its Sinks,
  Installations or Filters is linked, nothing is sent; `.github/scripts/check_guards.py` fails a build that links or
  imports them. Its own privacy manifest comes with it.
- License: MIT, `LICENSE` at tag 2.6.1, "Copyright (c) 2012 Karl Stenerud" (full text below).

```
MIT License

Copyright (c) 2012 Karl Stenerud

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### swift-simd-compat (VRMKit's dependency)

- https://github.com/tattn/swift-simd-compat 0.1.2 (commit e90b8ec81472267e105e4ed433feed0011983639), resolved
  by VRMKit 0.12.0 and pinned exactly in `tools/live3d/springcheck/Package.swift`. On Apple platforms it is Apple's
  `simd` itself; on Linux it supplies the same API.
- License: MIT, "Copyright (c) 2026 Tatsuya Tanaka" (the MIT text above, with that copyright line).

### The 3D look's placeholder models

- `tools/live3d/TestHumanoid.vrm`, in the iPhone app's Debug build only and in tests: generated by `tools/live3d/make_test_humanoid.py`
  in this repository, from no other model; this project's own, under the VRM Public License 1.0 terms its file
  declares (redistribution and modification allowed, no credit needed). Her own 3D model is never bundled (D-009).
- `tools/live3d/TestRig.vrm` and `tools/live3d/TestRig_tuning.json`, in the iPhone app's Debug build only and in
  tests: generated by the same script (`--rig`) and this repository's spring tuner, from no other model; this
  project's own, under the same terms as TestHumanoid. Recorded in `art/MODEL_SOURCES.md`.

## Her mind's model (downloaded, not bundled)

- `gemma-3-4b-it-Q4_K_M.gguf` from https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF at revision
  d0976223747697cb51e056d85c532013931fe52e (`PhoneModels/phone_models.json`, id `mind`; provisional until the phone
  bake-off). The iPhone downloads it from Hugging Face after the person agrees; it is not in the app or in this
  repository.
- Its model card (README at that repository, read 2026-12-06) says `license: gemma` and links its "Terms of Use" to
  https://ai.google.dev/gemma/terms and the "Gemma Prohibited Use Policy" to
  https://ai.google.dev/gemma/prohibited_use_policy.
- **Not read:** the Gemma Terms of Use and the Prohibited Use Policy themselves (ai.google.dev is not reachable from
  the session that wrote this). What they ask of an app that has a person's phone download the model (a notice, a
  copy of the terms, passing on the use restrictions) is therefore **not verified** here; read them before any
  release beyond the person's own devices.
- `gemma-4-12b-it-qat-q4_0.gguf` from https://huggingface.co/google/gemma-4-12B-it-qat-q4_0-gguf at revision
  29d097773436b69ff9feafd636ab4cf873786537 (`PhoneModels/phone_models.json`, id `mind_new`): the opt-in second mind
  of Settings > Her mind > Which mind (mind-up, docs/MIND_UP.md). The default stays Gemma 3 4B; this file is
  downloaded only if the person picks the new mind and agrees. Its model card (README at that revision, read
  2026-12-21) says `license: apache-2.0`: Apache License 2.0, full text https://www.apache.org/licenses/LICENSE-2.0

## Model files bundled in the iPhone app

The iPhone app carries these model files (`PhoneModels/voice`, fetched at build time from the pinned revisions in
`PhoneModels/phone_models.json` and SHA-256 checked; the voice and VAD unchanged, the crisis screen built as below). They are not in this repository.

- Kokoro 82M, Core ML conversion: https://huggingface.co/FluidInference/kokoro-82m-coreml at revision
  2a6fab11d9a58509115c37b56a82a1b3357893b9 (the ANE models, G2P, US lexicon and the af_heart voice). Apache License
  2.0, as its README states. The original Kokoro weights are by hexgrad (https://huggingface.co/hexgrad/Kokoro-82M,
  Apache License 2.0). Full text: https://www.apache.org/licenses/LICENSE-2.0
- Silero VAD v6.2.1, Core ML conversion: https://huggingface.co/FluidInference/silero-vad-coreml at revision
  b419383c55c110e2c9271fa6ee0ea83d03c70d96. MIT License (Silero VAD by Silero Team, https://github.com/snakers4/silero-vad).
- Silero VAD 6.3, this repository's 32 ms Core ML conversion (`AmikaWatch/Models/SileroVAD.mlpackage`, made by
  tools/silero_vad from the silero-vad 6.3 release on PyPI), also compiled into the iPhone app: it hears where a Watch
  turn's speech pauses. MIT License (Silero VAD by Silero Team, https://github.com/snakers4/silero-vad).
- The crisis screen (`crisis/crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin`): BAAI/bge-small-en-v1.5
  (https://huggingface.co/BAAI/bge-small-en-v1.5 at revision 5c38ec7c405ec4b44b94cc5a9bb96e735b38267a, MIT License,
  by the Beijing Academy of Artificial Intelligence) with this repository's adapter
  (`amika-watch-bridge/bridge/crisis_screen_adapter.npz`, trained on made-up lines only) merged into its weights, and the
  route adapter and the closer adapter (`amika-watch-bridge/bridge/crisis_screen_route_adapter.npz` and
  `crisis_screen_closer_adapter.npz`, also made-up lines only) kept beside them as low-rank differences, and
  written as fp16 by `amika-watch-bridge/tools/export_crisis_screen.py`. Built at build time
  (`.github/scripts/build_crisis_screen.sh`), SHA-256 checked; not in this repository.
- The meaning factors (`meaning/meaning-factors-3ad3fbaa-fp16.bin`, version meaning-factors-3ad3fbaa-fp16): the
  crisis screen adapter's own rank-16 low-rank factors (`amika-watch-bridge/bridge/crisis_screen_adapter.npz`, made-up
  lines only), stored negated and scaled so the crisis screen's arrays give back BAAI/bge-small-en-v1.5 (MIT License,
  as above) for meaning vectors. Written as fp16 by `amika-watch-bridge/tools/export_meaning_factors.py`, built at
  build time (`.github/scripts/build_meaning_factors.sh`), SHA-256 checked; not in this repository.

## Given names list

`AmikaCore/Sources/AmikaCore/Resources/given_names.txt` (in this repository and the apps; read by `memory.py` and
`MemoryRules.swift`) is built by `tools/given_names.py` from:

- US Census Bureau 1990 given names (`dist.male.first`, `dist.female.first`), taken from the copies in the PyPI
  package `names` 0.3.0 by Trey Hunner (https://pypi.org/project/names/0.3.0/, MIT License). Its README says: "Data in
  the following files are public domain (derived from 1990 Census data)". The Census Bureau's own page was not read
  (census.gov is refused from here).
- WordNet 3.1 by Princeton University (npm package `wordnet-db` 3.1.14, MIT License for the package), used only when
  the list is built, to take out common English words; no WordNet text is in the list or the apps. WordNet License:
  https://wordnet.princeton.edu/license-and-commercial-use ("WordNet 3.1 Copyright 2011 by Princeton University. All
  rights reserved.", with permission to use, copy, modify and distribute for any purpose, without fee).

## Soul text tables

`AmikaCore/Sources/AmikaCore/Resources/soul_text.json` (in this repository and the apps; read by `soul.py`,
`Soul.swift` and the Bridge's `agent_gate.py`) is built by `tools/soul_text.py` from:

- Unicode's confusables (UTS #39 data), as pairs in the PyPI package `confusable_homoglyphs` 3.3.1
  (https://pypi.org/project/confusable-homoglyphs/3.3.1/, MIT License, Copyright (c) 2016-2018 Victor Felder, 2024
  Elena Grandi). Which Unicode version its data is from was not checked. Unicode data are under the Unicode License
  (https://www.unicode.org/license.txt); www.unicode.org itself is refused from here, so the licence page was not read.
- The character classes from the Unicode Character Database as Python 3.13's `unicodedata` holds it (Unicode
  License, as above).
- The lemmas of WordNet 3.1 by Princeton University (npm package `wordnet-db` 3.1.14), one word each: the word list
  ships in the apps. The licence file in that package, as it is:

    WordNet Release 3.0

    This software and database is being provided to you, the LICENSEE, by
    Princeton University under the following license.  By obtaining, using
    and/or copying this software and database, you agree that you have
    read, understood, and will comply with these terms and conditions.:

    Permission to use, copy, modify and distribute this software and
    database and its documentation for any purpose and without fee or
    royalty is hereby granted, provided that you agree to comply with
    the following copyright notice and statements, including the disclaimer,
    and that the same appear on ALL copies of the software, database and
    documentation, including modifications that you make for internal
    use or for distribution.

    WordNet 3.0 Copyright 2006 by Princeton University.  All rights reserved.

    THIS SOFTWARE AND DATABASE IS PROVIDED "AS IS" AND PRINCETON
    UNIVERSITY MAKES NO REPRESENTATIONS OR WARRANTIES, EXPRESS OR
    IMPLIED.  BY WAY OF EXAMPLE, BUT NOT LIMITATION, PRINCETON
    UNIVERSITY MAKES NO REPRESENTATIONS OR WARRANTIES OF MERCHANT-
    ABILITY OR FITNESS FOR ANY PARTICULAR PURPOSE OR THAT THE USE
    OF THE LICENSED SOFTWARE, DATABASE OR DOCUMENTATION WILL NOT
    INFRINGE ANY THIRD PARTY PATENTS, COPYRIGHTS, TRADEMARKS OR
    OTHER RIGHTS.

    The name of Princeton University or Princeton may not be used in
    advertising or publicity pertaining to distribution of the software
    and/or database.  Title to copyright in this software, database and
    any associated documentation shall at all times remain with
    Princeton University and LICENSEE agrees to preserve same.

- The US Census Bureau 1990 given names, as above (PyPI `names` 0.3.0, public domain data), with the names list above.

## Not bundled

- SearXNG (https://github.com/searxng/searxng, AGPL-3.0), her optional web search: `setup-mac.sh --web-search on`
  fetches it at a pinned commit into `~/Library/Application Support/Amika/searxng` and runs it as its own process on
  127.0.0.1. The Bridge talks to it over HTTP only; no SearXNG code is in this repository or the apps.
- Playwright for Python (https://github.com/microsoft/playwright-python, Apache-2.0) and the Chromium it downloads,
  her optional browser on the Mac: `setup-mac.sh --browser on` installs a pinned version into the Bridge's own
  environment. Not in the apps.

- Live2D Cubism Core and the Cubism Web framework (the optional Live2D view, docs/ALIVE.md) are not in this
  repository or the apps: the Bridge serves the user's own OpenAmika copies at run time, under Live2D's own license.
- swift-crypto 4.5.2 (https://github.com/apple/swift-crypto, Apache-2.0) and its dependency swift-asn1 1.7.6
  (https://github.com/apple/swift-asn1, Apache-2.0) give AmikaCore's AmikaSeal target (the ciphers of "Keep her
  memory") CryptoKit's API on Linux only (`condition: .when(platforms: [.linux])`), so it is built and tested there.
  On iOS, watchOS and macOS AmikaSeal uses the system's CryptoKit: neither package ships in the apps.
