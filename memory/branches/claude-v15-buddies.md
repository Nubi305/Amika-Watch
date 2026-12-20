---
title: Notes from branch claude/v15-buddies
type: branch-notes
branch: claude/v15-buddies
---
# Notes from branch `claude/v15-buddies`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-57900 Buddies: WebP committed per bundle, look_buddy a device key, the Mac keeps its own choice
Buddies' art: art/buddies.py converts ArtSource/buddies/<buddy>/<mood>.png to committed BuddyArt/<bundle>/Buddies/<buddy>_<mood>.webp (phone and Mac 512, widgets 256, watch 224, complication 96, quality 82), with BuddyArt/manifest.json holding each source's SHA-256; --check (art pytest) fails a stale, missing or extra file and a set over 6 MB; check_ipa.py counts the set in the .ipa against the same 6 MB. 0.24 MB with neutral only, about 2.1 MB projected with all nine moods. The choice: HerLook in AmikaCore Buddies.swift, stored as amika.look.buddy in the App Group defaults (widgets and complication read it) and as AmikaSettings.lookBuddy, wire key look_buddy, a device key (watchOnlyKeys): sent to the Watch with the settings, never stored by the Bridge. The Mac picks its own buddy in its Settings (no iPhone link there). In care or beside the crisis card a buddy is caring (neutral if not drawn) and still: no breath, no bob, no mouth, only a blink. Rejected: HEIC (no encoder here), the asset catalog (takes no WebP), PNG (several times larger).
Why: docs/briefs/buddies.md steps 1-5; Linux can encode WebP but not byte-identically to a Mac, so outputs are held to source

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-57901 Buddies on the Mac desk: the buddy stands with its bob, no walk
Decision: On the Mac desk a chosen buddy stands and bobs in the bust's margin, with no walk.
Why: The Mac desk has no walk on claude/v15-buddies (desk-life's walk is not on this branch), so the walk could not be reused.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["11f66eef:L442 tool","11f66eef:L447 agent","11f66eef:L448 agent"],"by":["claude-code"]} -->

## F-tests-57900 New notification attachment writers must be listed in DeleteAll's knownStoringCalls
Adding a PNG copy for UNNotificationAttachment in Shared/BuddyFace.swift made AmikaCore's swift test fail: DeleteAllTests found it unlisted. The gate reported 'Test run with 4335 tests in 774 suites failed ... with 2 issues'. Fix: list "Shared/BuddyFace.swift .add(UNNotificationRequest" or the matching key under .notifications in AmikaCore/Sources/AmikaCore/DeleteAll.swift, with a comment that it is a bundled picture copy for iOS to move into the notification store. DeleteAllTests|Buddy then passed 50 of 50.

<!-- librarian {"since":"2026-12-20","evidence":["11f66eef:L713 tool","11f66eef:L722 agent","11f66eef:L736 agent","11f66eef:L737 tool"],"by":["claude-code"]} -->
