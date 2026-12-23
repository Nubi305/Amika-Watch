---
title: Ui audit
type: findings
---
# Ui audit

## F-ui-audit-63900 A full-screen cover over Settings did not stop Settings' texts failing the audit
Compile 47682390407 (cf4a5c2b): at the largest size the export audit failed 'Face ID Lock' 1.76:1 (content still), with Settings' texts still in the accessibility tree behind the sheet. Moving the screens to a fullScreenCover (ed83ab77) still failed: Compile 47685011626 reported 'the audit of export failed (1, content still after 1 attempt(s)); stopping'. The sheet version passed all three tests on Compile 47680111459 (9c4b0f3e). Reverted to a sheet in 8ecd92af.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L5947 tool","2b5c70e6:L6056 tool","2b5c70e6:L6063 tool","2b5c70e6:L6085 agent","2b5c70e6:L6100 tool"],"by":["claude-code"]} -->

## F-ui-audit-01 iPhone Dynamic Type audits fail on Form and List rows after the design restyle; the icon theory was wrong
After the design restyle, LookUITests.testAccessibilityAuditOnEveryScreen, DesignUITests.testAccessibilityAuditInDarkMode and PhoneLabUITests.testLabPassesTheAccessibilityAudit flag "Text clipped" and "Dynamic Type partially unsupported" on the Home status chip, the Camera screen, the Settings Bridge status rows (OpenAmika and the Plain-HTTP warning) and two Lab Form buttons (Send report to Bridge, Export as markdown). Removing the SF Symbol row icon did not fix it: plain text without an icon fails the same way. The design session owns the shared cause.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L3083 agent","ca86516d:L3196 agent","ca86516d:L3236 agent","ca86516d:L3257 agent","ca86516d:L3258 agent","ca86516d:L3272 agent"],"by":["claude-code"]} -->

## F-ui-audit-02 Lead run 47296620287 (bee17035): six iPhone Home audit failures, all on the new full-screen Home
The apple job had 40 passed and 6 failed, all on Home. Causes found: (1) an empty 40×4 accessibility node from the connection-banner slot when no banner shows; (2) 'Contrast failed' on the 'Watch not connected' and '2 need you' chips above the tab bar, although the app's own measurement put them at 5.8 to 5.9:1 against the 4.5:1 minimum; (3) the message field clipping at the largest text size ('Text clipped' on homeInput). phone-amika fixed these in merge 850715c8; the next deciding run has not yet confirmed them.

<!-- librarian {"since":"2026-12-04","evidence":["ca86516d:L21164 tool","ca86516d:L21174 tool","ca86516d:L21241 agent","ca86516d:L21247 agent"],"by":["claude-code"]} -->

## F-ui-audit-03 Easy-setup dark audit: named elements move during the audit, so the audit reads a shifted frame
On the easy-setup probe (run 47615100315 on 9697a95) testNewScreensPassTheAuditDark and testNewScreensPassTheAuditLargestLight failed; Light and LargestDark passed. In dark-home-setup every named element moved +25 pt between the evidence read (06:12:03) and the audit (06:12:08 onward), and 'Watch not connected' changed its own frame and size. Earlier probe 47610355484 (9a41a0d) failed the four testNewScreensPassTheAudit* tests on contrast, with the 'Her mind is ready' notice lines at 17.62:1 and 7.97:1 under the top edge. Not yet fixed; easy-setup was asked to say what moves and why.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L39275 tool","ca86516d:L39299 agent","ca86516d:L38934 tool"],"by":["claude-code"]} -->

## F-ui-audit-3700 Learned-card audit moves its labels during the audit on Compile 50687114529
On Compile 50687114529 (claude/v15-remind-me @ 4be48aa8f) the apple job failed at Probe on `AmikaPhoneUITests.MemoryUITests testLearnedCardAccessibilityAudit` (142.865 s). The audit log shows `AUDIT-STEADY AUDIT [LearnedCard-light-other] still moving after 3 attempt(s), 1 failure(s)`, with labels shifted dy=-39 during the audit. Core-mac was green. Re-run of the failed jobs was dispatched. Not yet fixed on this branch.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6497 tool","9c526a77:L6501 tool","9c526a77:L6602 tool"],"by":["claude-code"]} -->
