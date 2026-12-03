---
title: Demo
type: findings
---
# Demo

## F-demo-01 The thread screen's reply path skipped the Demo Mode check
Finding: PhoneWiring.sendReply (used by the thread screen) did not check for Demo threads, while PhoneModel.sendReply did. A reply typed on a Demo thread went to the Bridge client and showed a Bridge error. Found by the new DigestReplyUITests flow; fixed by the AmikaCore ReplyOutcome.demo rule (commit 8305fff). The macOS run that confirms the fix is pending (run 46996286665).

<!-- librarian {"since":"2026-12-03","evidence":["b6347fd5:L1113 agent","b6347fd5:L1116 agent","b6347fd5:L1195 agent"],"by":["claude-code"]} -->
