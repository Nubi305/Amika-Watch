---
title: Ship
type: findings
---
# Ship

## F-ship-10100 TestFlight: signed .ipa needs check_ipa --signed; App Store Connect refuses audio in the Watch's WKBackgroundModes (ITMS
Run 50416736434 archived and signed every target with extension_app_group=off (so automatic signing with the API key works once the extensions skip the group) but check_ipa.py refused the four embedded.mobileprovision files a signed build carries; --signed now allows exactly <bundle>.app|appex/embedded.mobileprovision in the upload job. Run 50419674578 then reached App Store Connect, which refused the Watch app: WKBackgroundModes value invalid (code 90362). Apple's list for WKBackgroundModes is workout-processing, self-care, mindfulness, physical-therapy, alarm, underwater-depth (one session type, plus workout-processing); background audio is UIBackgroundModes audio. Fixed on the lead 76d87443b; run 50423450271. Warnings, not blockers: built with the iOS 26.5 SDK (iOS 27 SDK required from April 2027); no dSYM for llama.framework.
Why: TestFlight runs 50416736434 and 50419674578

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ship-3400 App Store Connect drops TestFlight builds when App Intent text names an Apple product
App Store Connect refused TestFlight builds 15-21 with ITMS-90626 because an App Intent description said "iPhone". The lead's lint `.github/scripts/lint_intent_text.py` now fails on Apple product names in App Intent text. Say "phone" and "watch" instead.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6372 tool","a9a9b8c5:L6388 agent","a9a9b8c5:L6389 tool"],"by":["claude-code"]} -->

## F-ship-4100 App Store Connect rejects Apple product names in App Intent text (ITMS-90626)
App Store Connect dropped TestFlight builds 15-21 because an App Intent description said 'iPhone' (ITMS-90626). The lint `.github/scripts/lint_intent_text.py` fails on Apple product names in App Intent text. Say 'phone' and 'watch' instead. It passes on `claude/v15-memory-time` at 3f61aef.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L2308 tool","f14121cb:L2326 agent","f14121cb:L2327 tool"],"by":["claude-code"]} -->

## F-ship-20600 Pinning a new mind in PhoneModels/phone_models.json breaks test_check_ipa's size check
After `mind_new` was pinned, `.github/scripts/test_check_ipa.py:370` failed: `assert bars["mind"] == sum(f["size"] for f in mind["files"])` gave `9465637152 == 2489757856`. The gate's scripts pytest step exited 1 (gate3). The size report counts the new mind's bytes into the bar, but the test's expectation counts only the current mind. Fix pending.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1101 tool","7eb367e1:L1110 tool","7eb367e1:L1114 agent"],"by":["claude-code"]} -->

## F-ship-20601 App Store Connect API cannot enable Increased Memory Limit; the App ID needs a portal click
Tried: read Apple's App Store Connect API CapabilityType list (curl of developer.apple.com's capabilitytype.json and a filter for upper-case names). Result: the printed types run from IN_APP_PURCHASE to APPLE_ID_AUTH (APP_GROUPS, HEALTHKIT absent from that print) with no Increased Memory Limit type. Worked instead: the account holder ticks Increased Memory Limit on the App ID in the developer portal (docs/TESTFLIGHT_DAY.md step 3), and the upload job checks the result after signing.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2202 agent","7eb367e1:L2203 tool","7eb367e1:L2206 agent","7eb367e1:L2176 agent","7eb367e1:L2185 tool"],"by":["claude-code"]} -->

## F-ship-20602 memory_entitlement.py crashed on a missing plist
python3 .github/scripts/memory_entitlement.py <missing file> (unverified) raised FileNotFoundError from Path.read_bytes() with a traceback. Fixed by catching OSError and printing 'memory entitlement: not checked'; exit 0 unless --strict. Test: `python3 -m pytest -q .github/scripts/test_memory_entitlement.py` (7 passed).

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2594 agent","7eb367e1:L2595 tool","7eb367e1:L2605 agent","7eb367e1:L2612 agent"],"by":["claude-code"]} -->

## F-ship-4200 App Store Connect rejects App Intent text that names Apple products (ITMS-90626)
App Store Connect dropped TestFlight builds 15-21 because an App Intent description said "iPhone" (ITMS-90626). The lint .github/scripts/lint_intent_text.py fails on Apple product names in App Intent text: say "phone" and "watch". Export compliance is answered NO (ITSAppUsesNonExemptEncryption, D-64800, set by the lead).

<!-- librarian {"since":"2026-12-20","evidence":["e43d8c98:L1828 agent"],"by":["claude-code"]} -->

## F-ship-4000 App Intent text must not name Apple products (ITMS-90626)
App Store Connect dropped TestFlight builds 15 to 21 because an App Intent description said 'iPhone' (ITMS-90626). The lint `lint_intent_text.py` fails on Apple product names in App Intent text; write 'phone' and 'watch' instead. Export compliance: `ITSAppUsesNonExemptEncryption` is NO (D-64800), per the lead.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3072 tool"],"by":["claude-code"]} -->
