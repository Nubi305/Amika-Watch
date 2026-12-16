---
title: Review
type: findings
---
# Review

## F-review-28600 Soul batch review: ask-first holds survive Delete All, unknown intents pass ungated, ask-first treated as on, Mac string
Review of claude/v15-batch40 (soul 49956584 + errands step 1 7d2dbc6a on the lead cf97ecb2), 2026-12-16, by an Opus reviewer (Fable quota spent until 2026-12-19). 166 Python soul tests passed; the gate passed; still 4 MUSTs: (1) a held ask-first action survives Delete All on both ports (Bridge hold in ctx.state['agent_pending'], agent_gate.py:142, not a registered store; PhoneHands.wipe never calls agentHeld.forget); (2) AgentHands.tool has no .calendarAdd case and default returns nil, so unknown intents pass ungated, and only 4 of 16 iPhone tool switches are enforced; (3) the Bridge treats ask first as on for look and mail.digest (checks only == refuse); (4) AmikaMac/MacSoulView.swift:25 has an unescaped quoted LOCKED: inside a string literal, so the Mac build breaks and the Linux gate cannot catch it. SHOULDs: soul proposal has no time window; App Intent text counts as the person; floor word list thin and her age read from the editable soul; tag characters and U+2028/2029 pass the scan; SoulStore.write try? claims saves. Batch not merged; Compile 49892416951 cancelled; fixes sent to soul and errands.
Why: An Opus review of soul 49956584 + errands 7d2dbc6a (batch40 4a1c4f9d) found 4 MUSTs the gate and parity tests missed; Fa

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->
