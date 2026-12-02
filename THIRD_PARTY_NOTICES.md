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

## Not bundled

- Live2D Cubism Core and the Cubism Web framework (the optional Live2D view, docs/ALIVE.md) are not in this
  repository or the apps: the Bridge serves the user's own OpenAmika copies at run time, under Live2D's own license.
