---
title: Notes from branch claude/v15-watch-alone
type: branch-notes
branch: claude/v15-watch-alone
---
# Notes from branch `claude/v15-watch-alone`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-63600 Watch-alone sync: a lone turn is marked done on the Watch and the Watch acts alone only after the iPhone acknowledges th
Decision: a turn the Watch handles alone keeps its watch-link id and goes to the iPhone marked 'done on the Watch' with what was done. The Watch undoes its deed from a small per-turn ledger. The Watch acts alone only after the iPhone has said it understands the mark. A turn marked done is filed, never run. Why: the brief's 'Sync without doubling' rule, so a message is never lost, doubled or faked (watch-link's guarantees). Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L33 tool","64a08754:L34 tool"],"by":["claude-code"]} -->

## F-build-63600 build_crisis_screen.sh builds the crisis screen file locally in about 13 s
On this Linux PC, RUNNER_TEMP=<scratch>/ccs bash .github/scripts/build_crisis_screen.sh <scratch>/models (unverified) builds `crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin` (77266688 bytes, SHA-256 `e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f`, checked by the script) in about 13 s. The first run creates its own venv and downloads BAAI/bge-small-en-v1.5 at its pinned revision `5c38ec7c405e`. Swift tests read the file through CRISIS_SCREEN_FILE.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L120 agent","64a08754:L171 tool"],"by":["claude-code"]} -->

## F-tools-63600 tail with several files fails: use tail -n per file
tail -3 <file1> <file2> (unverified) with several files failed with `tail: option used in invalid context -- 3`. Use tail -n 3 <file> (unverified) on one file at a time.

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L154 tool","64a08754:L167 agent"],"by":["claude-code"]} -->

## F-watch-63600 Watch-alone research: no on-device Apple model on watchOS; a cloud model is the person's call
Research in `docs/research/WATCH_MIND.md` on `claude/v15-watch-mind` (not run on a Watch; every number from a source): Apple's on-device model is not on watchOS at all. Apple's Private Cloud Compute model from the Watch is a cloud model (the person's words leave the Watch), needs an entitlement Apple grants on request, and is build-later only on the person's decision. A tiny open GGUF model on the Watch would run but is not worth building now. Watch RAM sizes and small-model speeds are unverified (press reports, hobbyist reports).

<!-- librarian {"since":"2026-12-21","evidence":["64a08754:L32 agent","64a08754:L34 tool"],"by":["claude-code"]} -->
