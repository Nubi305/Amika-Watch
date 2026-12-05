---
title: General
type: findings
---
# General

## F-general-01 A ViewThatFits in AmikaPhone/Views/PhoneViews.swift (the status chips) left its unchosen copy in…
A ViewThatFits in AmikaPhone/Views/PhoneViews.swift (the status chips) left its unchosen copy in the accessibility tree. Run 47437996197's section bisect showed that copy holds the element-less 'Text clipped' at accessibilityXXXL: 2 issues with the chips shown, 0 with only the chips hidden. The same cause was seen earlier as the Digest chip clip in run 47040633621. Not measured on a device; CI bisect only.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L1854 tool","01e77706:L1863 tool","01e77706:L1866 tool","01e77706:L1869 agent","01e77706:L2057 agent"],"by":["claude-code"]} -->

## F-general-02 SegmentStream speaks a tag between curly quotes and drops the sentences around it
Week run 47449961731 (seed 2, splice, d3-04): raw [casual_concerned]"Oh, Sam! That's awful. Are you okay?“[casual_caring]”Let me get you something to help with the pain.” was spoken as 'Oh, Sam! [casualcaring]'. persona.parse_reply parses it right (two segments); persona.SegmentStream (the streamed path) does not, fed in 4-char chunks: split_first False gives only '[casualcaring]'. persona.py is the same as the lead's 4223b52, so this predates her-day; it is outside her-day's files and was reported to the lead, not fixed.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-general-03 Follow-up replies drift when any earlier prompt in the run differs
With a stub Ollama (no model), her-day round 2 built byte-identical prompts to the lead's at follow-up u3/u4 before moments, yet run 47444111341 seed 1 replied differently there than lead run 47445632404 (u3, u4 due not raised: 6/8 vs 8/8). The only prompt difference was earlier threads' early-morning scene text (tea words). Likely Ollama's prompt cache carried across threads changes sampling, so a prompt change anywhere in the run shifts other threads' replies; one seed's 1-2 thread swing is noise, not the change's effect. Round 3 reverted the scene (day_care infers tea/coffee from boiling water) so prompts equal the lead's.

<!-- librarian {"since":"2026-12-04","evidence":[]} -->

## F-general-04 Run 47514814572: first CI run of the iPhone Settings groups failed in three jobs
Run 47514814572: apple (dynamic) failure (job 145657982010), apple (rest) failure (145657982025), wc-pair failure (145657982027); the rest passed. In MindDownloadUITests, testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit failed on Contrast and two Text clipped issues, and the Her Mind download card's footers measured 3.33:1 on the system grey. Text clipped at AUDIT-MIND-ASK-default had no element name. Not measured: the agent's reading that Apple's audit scrolls the page itself is not confirmed.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L3139 tool","01e77706:L3142 tool","01e77706:L3136 tool"],"by":["claude-code"]} -->

## F-general-05 A foreground until-loop wait with a 600 s timeout is moved to the background (again)
A foreground until grep -q "EXIT=" ...; do sleep 5; done (unverified) with timeout 600000 and then 590000 ms returned: "Command did not complete within its 600s timeout and was moved to the background". The output then came from the background file. Use a background run and read its output file rather than a foreground wait.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L2877 agent","01e77706:L2878 tool","01e77706:L2970 agent","01e77706:L2971 tool"],"by":["claude-code"]} -->

## F-general-07 day_care cuts "Did you eat yet?" on weekend nights: her scene's "eating properly" makes his ordinary question her day gi
day_care.given('Did you eat yet?', day_words(scenes, Sat 21:00), {}) is True: the weekend/night 'today' line 'She asked three times whether I am eating properly.' puts 'eat' in her day words, and _ASKS_HIM matches, so repair() drops the sentence. Weekday 9am, 3pm and 9pm keep it. Her answer then loses its one caring question (for D-65's evasive and denying cases she says only the honest line). Tests now pin a weekday 9pm clock (8362dcd2); the rule itself is unchanged. A caring question to him that shares one word with her day is not her day given to him: the rule needs a narrower test (e.g. two shared words for an asks-him question, or a stoplist of everyday care words such as eat, sleep, rest). Not measured: how often this fires in real evenings; the brain's tests with no clock also depend on the weekday and hour.
Why: Three D-65 honesty tests in amika-brain failed every Saturday/Sunday after 20:00 local (wall clock), found by check_all

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
