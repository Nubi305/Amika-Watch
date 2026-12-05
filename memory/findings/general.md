---
title: General
type: findings
---
# General

## F-general-01 Follow-up replies drift when any earlier prompt in the run differs
With a stub Ollama (no model), her-day round 2 built byte-identical prompts to the lead's at follow-up u3/u4 before moments, yet run 47444111341 seed 1 replied differently there than lead run 47445632404 (u3, u4 due not raised: 6/8 vs 8/8). The only prompt difference was earlier threads' early-morning scene text (tea words). Likely Ollama's prompt cache carried across threads changes sampling, so a prompt change anywhere in the run shifts other threads' replies; one seed's 1-2 thread swing is noise, not the change's effect. Round 3 reverted the scene (day_care infers tea/coffee from boiling water) so prompts equal the lead's.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-general-02 SegmentStream speaks a tag between curly quotes and drops the sentences around it
Week run 47449961731 (seed 2, splice, d3-04): raw [casual_concerned]"Oh, Sam! That's awful. Are you okay?“[casual_caring]”Let me get you something to help with the pain.” was spoken as 'Oh, Sam! [casualcaring]'. persona.parse_reply parses it right (two segments); persona.SegmentStream (the streamed path) does not, fed in 4-char chunks: split_first False gives only '[casualcaring]'. persona.py is the same as the lead's 4223b52, so this predates her-day; it is outside her-day's files and was reported to the lead, not fixed.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
## F-general-01 A ViewThatFits in AmikaPhone/Views/PhoneViews.swift (the status chips) left its unchosen copy in…
A ViewThatFits in AmikaPhone/Views/PhoneViews.swift (the status chips) left its unchosen copy in the accessibility tree. Run 47437996197's section bisect showed that copy holds the element-less 'Text clipped' at accessibilityXXXL: 2 issues with the chips shown, 0 with only the chips hidden. The same cause was seen earlier as the Digest chip clip in run 47040633621. Not measured on a device; CI bisect only.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L1854 tool","01e77706:L1863 tool","01e77706:L1866 tool","01e77706:L1869 agent","01e77706:L2057 agent"],"by":["claude-code"]} -->
