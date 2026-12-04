---
title: General
type: findings
---
# General

## F-general-01 Follow-up replies drift when any earlier prompt in the run differs
With a stub Ollama (no model), her-day round 2 built byte-identical prompts to the lead's at follow-up u3/u4 before moments, yet run 47444111341 seed 1 replied differently there than lead run 47445632404 (u3, u4 due not raised: 6/8 vs 8/8). The only prompt difference was earlier threads' early-morning scene text (tea words). Likely Ollama's prompt cache carried across threads changes sampling, so a prompt change anywhere in the run shifts other threads' replies; one seed's 1-2 thread swing is noise, not the change's effect. Round 3 reverted the scene (day_care infers tea/coffee from boiling water) so prompts equal the lead's.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->
