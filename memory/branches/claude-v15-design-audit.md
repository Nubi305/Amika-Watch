---
title: Notes from branch claude/v15-design-audit
type: branch-notes
branch: claude/v15-design-audit
---
# Notes from branch `claude/v15-design-audit`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-78200 Motion vocabulary in SPEC: four named timings
Decision: the spec uses four named timings and no others: press (ease in-out 0.15 s), arrive (spring, response 0.35, damping 0.86), settle (spring, response 0.5, damping 0.9), ambient. Why: the motion reading found only 2 of 6 AmikaMotion tokens have callers (press, shimmer), and the other tokens and haptic sites are unused or raw.

<!-- librarian {"since":"2026-12-23","evidence":["033d1f39:L241 subagent","033d1f39:L276 agent"],"by":["claude-code"]} -->

## F-ci-78200 Screenshots in Compile job logs: decode with .github/scripts/screens_from_log.py
Compile job logs carry screenshots as base64 between SCREENSHOT-BEGIN and SCREENSHOT-END lines. `.github/scripts/screens_from_log.py` decodes a saved job log into a folder of .jpg files; run it with python3 -I. Artifacts cannot be downloaded in this environment (blob host blocked), so job logs are the only route to pictures. Job logs exist only after the job finishes. The apple job of Compile 51316919168 had 33 pictures; release screens job 158556315892 had 10.

<!-- librarian {"since":"2026-12-23","evidence":["033d1f39:L54 tool","033d1f39:L60 tool","033d1f39:L80 agent"],"by":["claude-code"]} -->

## F-design-78200 Design audit of batch68 at 7b0a736: today's scores and the worst faults
Design audit (2026-12-23) of `claude/v15-batch68` at 7b0a736, scored from pictures only, 0 to 4 on ten heuristics, worst picture per screen: Home 0.7, Chat 1.1, Chat with the crisis card 1.9, first run 2.0, her checkup 2.2, small widget 2.1, Watch face 2.0, Watch Talk 2.8, Watch not sent 1.7, Watch She sent 1.6, Watch wrist tap 2.7. Worst faults: Home's figure leaves the screen with the keyboard up; the crisis card clips her care line and the field; no message field at the largest text; Digest and Camera tabs show invented content or 'Coming in v2'; Setup fills Home days later. Full list in docs/design/AUDIT.md and docs/design/RUBRIC.md. Not measured: anything moving, heard or on a device; Settings, Memory, Digest, Camera, most first-run steps and widgets had no pictures and were read from code only.

<!-- librarian {"since":"2026-12-23","evidence":["033d1f39:L305 agent","033d1f39:L334 agent","033d1f39:L364 agent"],"by":["claude-code"]} -->

## F-tools-78200 Network allowlist in the design session: most hosts refused; gh api and github.com 403
In the design-audit session most non-Apple, non-GitHub hosts were refused (`connect_rejected`, HTTP 403: mozillafoundation, ftc.gov, arxiv.org, screensdesign.com, ixd.prattsi.org); WebSearch reaches them only as search hits. `gh api repos/<owner>/<repo>` and github.com return 403 here; `git clone --depth 1 --filter=blob:none --no-checkout https://github.com/<repo>.git` works for public repos (stars not measured). Apple HIG pages verify via https://developer.apple.com/tutorials/data/design/human-interface-guidelines/<slug>.json (`smart-stack` is 404).

<!-- librarian {"since":"2026-12-23","evidence":["033d1f39:L240 tool","033d1f39:L312 subagent"],"by":["claude-code"]} -->
