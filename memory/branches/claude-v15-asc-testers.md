---
title: Notes from branch claude/v15-asc-testers
type: branch-notes
branch: claude/v15-asc-testers
---
# Notes from branch `claude/v15-asc-testers`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-testflight-64800 App Store Connect dropped every TestFlight build 15-21 for ITMS-90626: 'iPhone' in a Watch App Intent description
Every upload from build 15 to 21 reached App Store Connect and was then dropped while processing: 'ITMS-90626: Invalid Siri Support - App Intent description "Saves an idea for Amika. It is sent to your iPhone when it is near." cannot contain "iphone"' (AmikaWatch/Interaction/AppIntents.swift). The API showed no builds at all for the app (testers-mode run 50530016561). The upload step's success says nothing about processing; Apple only e-mails the account holder. Also noted by Apple, not blocking: ITMS-90725, built with the iOS 26.5 SDK; from April 2027 uploads need the iOS 27 SDK (Xcode 27). Fix: the sentence now says 'phone'; lint_intent_text.py in check_all fails on iPhone, iPad, iPod, Siri, Apple, iOS, watchOS or macOS in App Intent text.
Why: Apple's e-mails to the account holder (2026-12-19, read by the lead with the person's go-ahead); the workflow's log said

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-64800 Export compliance: Amika declares no non-exempt encryption (ITSAppUsesNonExemptEncryption NO)
The iPhone app's Info.plist sets ITSAppUsesNonExemptEncryption to NO, and testflight.yml's testers mode answers the same on processed builds still waiting. Amika's only encryption is Apple's own (HTTPS through URLSession, CryptoKit for her memory file), which Apple calls exempt. Rejected: answering by hand on every build. If a later change adds encryption of its own (a non-Apple crypto library or protocol), this must be revisited before upload.
Why: The person, 2026-12-19, after the lead recommended it: 'do as much as you can yourself'

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
