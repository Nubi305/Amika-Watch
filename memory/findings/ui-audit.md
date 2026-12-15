---
title: Ui audit
type: findings
---
# Ui audit

## F-ui-audit-63900 A full-screen cover over Settings did not stop Settings' texts failing the audit
Compile 47682390407 (cf4a5c2b): at the largest size the export audit failed 'Face ID Lock' 1.76:1 (content still), with Settings' texts still in the accessibility tree behind the sheet. Moving the screens to a fullScreenCover (ed83ab77) still failed: Compile 47685011626 reported 'the audit of export failed (1, content still after 1 attempt(s)); stopping'. The sheet version passed all three tests on Compile 47680111459 (9c4b0f3e). Reverted to a sheet in 8ecd92af.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L5947 tool","2b5c70e6:L6056 tool","2b5c70e6:L6063 tool","2b5c70e6:L6085 agent","2b5c70e6:L6100 tool"],"by":["claude-code"]} -->
