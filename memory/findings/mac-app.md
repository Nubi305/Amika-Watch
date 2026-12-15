---
title: Mac app
type: findings
---
# Mac app

## F-mac-app-01 Mac app build fails: the desktop branch lacks the alive-face code
Run 46973143909 (claude/v15-desktop @ 4aa4533, build only, macos-15 / Xcode 26.3) failed at "Build AmikaMac" with 5 errors, all in Shared/AmikaFace.swift, e.g. "cannot find 'AliveFace' in scope" (497:13), and also 'LipSyncClock', 'AliveArtLibrary', 'AliveSpritePlayer' not in scope. The alive merge changed the shared file under the desktop branch.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L9408 tool","ca86516d:L9411 tool","ca86516d:L9415 agent"],"by":["claude-code"]} -->
