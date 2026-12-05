---
title: Notes from branch claude/v15-parity-guard
type: branch-notes
branch: claude/v15-parity-guard
---
# Notes from branch `claude/v15-parity-guard`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-1400 PyPattern translates Python re syntax for ICU in PyRe, PyRegex and Honesty
AmikaCore/Sources/AmikaCore/PyPattern.swift rewrites each Python pattern before NSRegularExpression: \w=[\p{L}\p{N}_], \W its complement, \b/\B as lookarounds on that class, \s=White_Space plus U+001C-U+001F, \Z=\z, (?P<..>), and [ & inside classes escaped; options add useUnixLineSeparators. Used by PyRe (BrainText), PyRegex (MemoryRules) and Honesty.compile. PyRegex.Match now slices by UTF-16 offset (a Python boundary can fall inside a grapheme; Range(_:in:)! crashed there). Honesty.normalise uses pySplit (Python str.split). Not applied: CrisisBackstop, MedicalRule, HandsReminder, AmikaPhoneTurnKit/Pieces.
Why: One shared cause for C-5, B-8, B-10, B-11 (review fable-core): ICU's \w/\b/\s are not Python's

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1400 Non-ASCII parity vectors: amika-brain/tools/record_parity.py and NonASCIIParityTests
amika-brain/tools/record_parity.py writes AmikaCore/Tests/AmikaCoreTests/Fixtures/parity_nonascii.json (about 18k made-up cases: crisis _fine and repair, gives_orders, honesty repair_text, opens_with_greeting/follow_up_moment, the learn parse as json.loads, datetime.fromisoformat) over 8 classes (zero-width, soft hyphen, connector U+203F, emoji FE0F/ZWJ, superscripts, combining, spacing marks, U+001C-1F). amika-brain/tests/test_parity_nonascii.py checks it is current; AmikaCore NonASCIIParityTests replays it: 0 differences on 2026-12-05 after PyPattern, PyJSON and the BrainClock.iso port. Python 3.13 json.loads accepts nesting to 9998; datetime.fromisoformat (C) refuses a trailing separator with no time.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-tests-1400 test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain still flakes under check_all load
On 2026-12-05 (parity-guard, 2c2fa7d) check_all quick failed only in amika-brain pytest at tests/test_ollama.py:210 (assert any(line.startswith('persona read:') ...)); tests/test_ollama.py alone passed 3 of 3 right after, and the full amika-brain pytest passed earlier the same day (1116 passed). D-073's fix does not cover it under load.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
