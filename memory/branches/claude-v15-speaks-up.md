---
title: Notes from branch claude/v15-speaks-up
type: branch-notes
branch: claude/v15-speaks-up
---
# Notes from branch `claude/v15-speaks-up`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-92200 speaks-up: its new lines live in their own files, not in the speaks-first plan
Decision: the speaks-up rules are in Sources/AmikaCore/SpeaksUp.swift (pure part) and the writing side in Sources/AmikaCore/SpeaksUpWriter.swift; Sources/AmikaCore/SpeaksFirst.swift is only routed to the new path and keeps its existing plan.
Why: the brief gives the new 'now' block lines and the speaks-up rules to this worker, while how she talks inside a conversation belongs to speaks-first's voice (docs/briefs/speaks-up.md, read at L42).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L42 agent","eb38e5c1:L310 agent","eb38e5c1:L329 agent","eb38e5c1:L338 agent"],"by":["claude-code"]} -->

## F-build-92200 A fresh worker container can lack /opt/swift; reinstall the verified 6.2.4 toolchain
`which swift` returned not found and ls /opt (unverified) showed no swift. Worked: download swift-6.2.4-RELEASE-ubuntu24.04.tar.gz and its .sig from download.swift.org, import the keys from https://www.swift.org/keys/all-keys.asc (fetched with curl --compressed), `gpg --verify` gave a good signature (primary fingerprint 52BB 7E3D E28A 71BE 22EC 05FF EF80 A866 B47A 981F), then tar -xzf ... -C /opt/swift --strip-components=1 (unverified). `/opt/swift/usr/bin/swift --version` printed Swift version 6.2.4 (swift-6.2.4-RELEASE).

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L76 agent","eb38e5c1:L77 tool","eb38e5c1:L99 agent","eb38e5c1:L105 agent","eb38e5c1:L106 tool","eb38e5c1:L111 agent","eb38e5c1:L116 tool"],"by":["claude-code"]} -->

## F-eval-92200 The phone-turn mind harness builds with swift build in AmikaCore/PhoneEval after llama.cpp is built
llama.cpp b13004 was built with tools/mind/build_llama_linux.sh into AmikaCore/MindLlama/.llama (LLAMA_DONE 0). Then `PATH=/opt/swift/usr/bin:$PATH swift build --product amika-phone-turn-mind` in AmikaCore/PhoneEval completed in 80.17 s (BUILD_DONE 0). The harness's Linux llama.cpp is found beside the package.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L116 tool","eb38e5c1:L121 agent","eb38e5c1:L186 tool"],"by":["claude-code"]} -->

## F-eval-92201 Her model file for the PhoneEval harness: gemma-3-4b-it-Q4_K_M.gguf, sha256 checked
Downloaded from https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf into the scratchpad model folder. Size 2489757856 bytes; sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863 (matched). The first background download exited 1 (L100); a foreground retry at L105 succeeded.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L100 tool","eb38e5c1:L105 agent","eb38e5c1:L106 tool"],"by":["claude-code"]} -->

## F-speaks-first-92200 A dated thing the person told books no speaks-first line while event lines are off
Running the speaks-first path on her real mind (Sam run, amika-phone-turn-mind): the person said 'I'm kind of nervous about my presentation on Thursday' and the plan returned `{'lines': [], 'reason': 'event lines off'}` with `{'gate': 'drop', 'reason': 'no opener', 'booked': '', 'pick': None}`. This is D-2233's default (SpeaksFirstPlan.eventLinesDefault = false); the speaks-up rework (D-27851) is what brings these lines back.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L202 tool","eb38e5c1:L208 agent"],"by":["claude-code"]} -->

## F-tools-92200 context-librarian show reports 'no entry' for IDs that exist in memory/branches files
Tried: node .context-librarian/cli.mjs show D-27809 D-27843 R-27805 D-27830 (unverified) (and similar IDs). Each printed `no entry D-27809` (and the same for the others). The same IDs are in memory/branches/claude-v15-batch52.md and other memory/branches/*.md files. Worked: `grep -rn` over memory/ and awk on the branch file by its ## <ID> (unverified) heading.

<!-- librarian {"since":"2026-12-23","evidence":["eb38e5c1:L42 agent","eb38e5c1:L44 tool","eb38e5c1:L48 agent","eb38e5c1:L49 tool","eb38e5c1:L56 agent","eb38e5c1:L57 tool"],"by":["claude-code"]} -->
