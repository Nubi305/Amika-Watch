---
title: Workers
type: findings
---
# Workers

## F-workers-27800 Workers' send_message to the lead's session is refused (elevated_session_untrusted_device)
From the worker sessions started by the lead, send_message to the lead's session is refused with elevated_session_untrusted_device. Reports arrive only as each worker's final message: read them with list_events (kinds ["result"]) on that session, and tell workers to put the report in their final message.
Why: review-58, steal-sweep, crisis-audit and watch-link each reported the refusal in their final message on 2026-12-21; no r

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
