---
title: Testflight
type: findings
---
# Testflight

## F-testflight-64800 App Store Connect dropped every TestFlight build 15-21 for ITMS-90626: 'iPhone' in a Watch App Intent description
Every upload from build 15 to 21 reached App Store Connect and was then dropped while processing: 'ITMS-90626: Invalid Siri Support - App Intent description "Saves an idea for Amika. It is sent to your iPhone when it is near." cannot contain "iphone"' (AmikaWatch/Interaction/AppIntents.swift). The API showed no builds at all for the app (testers-mode run 50530016561). The upload step's success says nothing about processing; Apple only e-mails the account holder. Also noted by Apple, not blocking: ITMS-90725, built with the iOS 26.5 SDK; from April 2027 uploads need the iOS 27 SDK (Xcode 27). Fix: the sentence now says 'phone'; lint_intent_text.py in check_all fails on iPhone, iPad, iPod, Siri, Apple, iOS, watchOS or macOS in App Intent text.
Why: Apple's e-mails to the account holder (2026-12-19, read by the lead with the person's go-ahead); the workflow's log said

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-testflight-27800 TestFlight upload 50727461538 failed: the account reached its development-certificate limit; rerun with revoke_ci_dev_ce
Upload run 50727461538 (lead 26b92e056) failed at 'Archive, sign in the cloud': "Your account has reached the maximum number of certificates" for every target, then no development profiles. Each cloud-signed archive makes an Apple Development certificate ('Created via API') whose private key leaves with the runner. The workflow's revoke_ci_dev_certs=yes input (asc_certs.py --revoke-ci) revokes only those CI-made development certificates; the person's own Xcode certificates and all distribution certificates are never touched. Rerun as 50728441085 (build 38).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
