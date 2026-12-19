---
title: Ship
type: findings
---
# Ship

## F-ship-10100 TestFlight: signed .ipa needs check_ipa --signed; App Store Connect refuses audio in the Watch's WKBackgroundModes (ITMS
Run 50416736434 archived and signed every target with extension_app_group=off (so automatic signing with the API key works once the extensions skip the group) but check_ipa.py refused the four embedded.mobileprovision files a signed build carries; --signed now allows exactly <bundle>.app|appex/embedded.mobileprovision in the upload job. Run 50419674578 then reached App Store Connect, which refused the Watch app: WKBackgroundModes value invalid (code 90362). Apple's list for WKBackgroundModes is workout-processing, self-care, mindfulness, physical-therapy, alarm, underwater-depth (one session type, plus workout-processing); background audio is UIBackgroundModes audio. Fixed on the lead 76d87443b; run 50423450271. Warnings, not blockers: built with the iOS 26.5 SDK (iOS 27 SDK required from April 2027); no dSYM for llama.framework.
Why: TestFlight runs 50416736434 and 50419674578

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
