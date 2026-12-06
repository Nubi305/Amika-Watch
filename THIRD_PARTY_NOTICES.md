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

## Model files bundled in the iPhone app

The iPhone app carries these model files (`PhoneModels/voice`, fetched at build time from the pinned revisions in
`PhoneModels/phone_models.json` and SHA-256 checked; the voice and VAD unchanged, the crisis screen built as below). They are not in this repository.

- Kokoro 82M, Core ML conversion: https://huggingface.co/FluidInference/kokoro-82m-coreml at revision
  2a6fab11d9a58509115c37b56a82a1b3357893b9 (the ANE models, G2P, US lexicon and the af_heart voice). Apache License
  2.0, as its README states. The original Kokoro weights are by hexgrad (https://huggingface.co/hexgrad/Kokoro-82M,
  Apache License 2.0). Full text: https://www.apache.org/licenses/LICENSE-2.0
- Silero VAD v6.2.1, Core ML conversion: https://huggingface.co/FluidInference/silero-vad-coreml at revision
  b419383c55c110e2c9271fa6ee0ea83d03c70d96. MIT License (Silero VAD by Silero Team, https://github.com/snakers4/silero-vad).
- The crisis screen (`crisis/crisis-screen-5c38ec7c-3ad3fbaa-fp16.bin`): BAAI/bge-small-en-v1.5
  (https://huggingface.co/BAAI/bge-small-en-v1.5 at revision 5c38ec7c405ec4b44b94cc5a9bb96e735b38267a, MIT License,
  by the Beijing Academy of Artificial Intelligence) with this repository's adapter
  (`amika-watch-bridge/bridge/crisis_screen_adapter.npz`, trained on made-up lines only) merged into its weights and
  written as fp16 by `amika-watch-bridge/tools/export_crisis_screen.py`. Built at build time
  (`.github/scripts/build_crisis_screen.sh`), SHA-256 checked; not in this repository.

## Given names list

`AmikaCore/Sources/AmikaCore/Resources/given_names.txt` (in this repository and the apps; read by `memory.py` and
`MemoryRules.swift`) is built by `tools/given_names.py` from:

- US Census Bureau 1990 given names (`dist.male.first`, `dist.female.first`): a US Government work, public domain.
  Taken from the copies in the PyPI package `names` 0.3.0 by Trey Hunner (https://pypi.org/project/names/0.3.0/, MIT
  License).
- WordNet 3.1 by Princeton University (npm package `wordnet-db` 3.1.14, MIT License for the package), used only when
  the list is built, to take out common English words; no WordNet text is in the list or the apps. WordNet License:
  https://wordnet.princeton.edu/license-and-commercial-use ("WordNet 3.1 Copyright 2011 by Princeton University. All
  rights reserved.", with permission to use, copy, modify and distribute for any purpose, without fee).

## Not bundled

- Live2D Cubism Core and the Cubism Web framework (the optional Live2D view, docs/ALIVE.md) are not in this
  repository or the apps: the Bridge serves the user's own OpenAmika copies at run time, under Live2D's own license.
