---
title: Notes from branch claude/v15-reach
type: branch-notes
branch: claude/v15-reach
---
# Notes from branch `claude/v15-reach`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-44900 Reach step 1: Apple-only ends are not run on Linux; they are matched or read from source
Decision: in the made-up day, a call, a message sheet and a MapKit lookup are not run on Linux. A call's or text's name is matched against a made-up contact book with the app's own rule (HandsCompose.match), and the rest is read from source; evals/reach/score.py says which.
Why: the app does not compile on Linux, so its wiring is read from its source (the RouteMirror comment, L114; the test header, L267).

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L114 tool","95bbb99b:L267 tool"],"by":["claude-code"]} -->

## D-44901 Reach step 1: plain 'Good morning!' is the auto-answer row's text and draft
Decision: the auto-answer row in the reach day uses 'Good morning!' as the incoming text and as the stand-in draft.
Why: richer texts were held rather than answered alone: 'Good morning! How are you?' was held as forYou (L339), 'It really was. I'm glad we went.' was held with forYou and claim (L339), and 'Good morning! Hope your day goes well.' was held as unsure (L345, L351). Only bare small talk was sent alone (L366).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L305 agent","95bbb99b:L339 tool","95bbb99b:L345 tool","95bbb99b:L351 tool","95bbb99b:L356 agent","95bbb99b:L366 tool"],"by":["claude-code"]} -->

## F-phone-44900 Apple's CallKit, WatchKit and MapKit pages for reach step 2
CXCallObserver gives calls and a delegate callObserver(_:callChanged:) for state changes; the pages list state only (ringing, connected, ended), nothing about who is calling.
WatchKit openSystemURL(_:) (watchOS 2.0; WKApplication version 7.0) sends tel and message links to the system app, which asks the user before acting.
MapKit: MKDirections calculateETA, MKMapItem openInMaps, and MKLocalPointsOfInterestRequest were read for the places readers; their pages confirm no account or key is needed.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L240 tool","95bbb99b:L245 tool"],"by":["claude-code"]} -->

## F-tests-44900 ReachDayTests fails when its REACH_OUT output folder is missing
Tried: ReachDayTests with REACH_OUT pointing into evals/reach/out/ after that folder had been removed. Error: `Error Domain=NSCocoaErrorDomain Code=4 "The file doesn’t exist."`
Worked: create the folder first; run.sh now runs mkdir -p for its runs folder, and the rerun passed (3 tests).

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L277 tool","95bbb99b:L280 agent","95bbb99b:L282 tool"],"by":["claude-code"]} -->

## F-tools-44900 Apple's developer tutorial JSON pages can be fetched with curl from this machine
curl to developer.apple.com/tutorials/data/documentation/<path>.json returned HTTP 200 for the CallKit, WatchKit and MapKit pages (CXCall, CXCallObserver, CXCallObserverDelegate, openSystemURL, MKDirectionsTransportType, calculateETA, openInMaps), so the pages can be read as text without a browser.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L234 tool","95bbb99b:L245 tool"],"by":["claude-code"]} -->

## D-44902 Reach step 2: a proposed send, call or route waits for a yes that is the very next thing
Decision: a send, a call or a route she proposes happens only on a yes to her question, said as the very next thing within the patience window; anything else drops it. Another person's words are read to the person and never filed in her history.
Why: docs/briefs/reach.md step 2, as the ReachDesk.swift header states: reach asks she read as nothing or wrongly must not act on stale or other people's words.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L593 agent"],"by":["claude-code"]} -->

## F-phone-44901 Call-end offers are not built: PhoneProactive has no CXCallObserver delegate
PhoneProactive reads CXCallObserver for presence only and has no delegate, so the reach table's call-end rows (ce1, ce3, ce6) read nothing. Apple's CXCallObserver page (fetched 2026-12-23) says setDelegate(_:queue:) sets the delegate that receives call changes, and any app can create a CXCallObserver. Not built yet.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L735 tool","95bbb99b:L835 agent"],"by":["claude-code"]} -->

## F-phone-44902 openInMaps(launchOptions:) returns a Bool
Apple's page (fetched 2026-12-23) says openInMaps(launchOptions:) returns true if the Maps app opens the map item and false on an error. The Watch's call left that result unused; it is now assigned to _ (L840) so the compiler stays quiet. Not compiled here.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L836 tool","95bbb99b:L840 agent"],"by":["claude-code"]} -->

## F-tests-44901 Reach go form read 'take me home' and 'back to when we were kids' as a route
Linux test failures on ReachTests: "Expectation failed: (Self.read("take me home") → .go(Optional("home"), AmikaCore.ReachAsk.Mode.drive)) == nil", and the same for "back to when we were kids" and "seriously". The go form's trailing group was changed to take only there or home, and the failing test lines were changed to match; ReachTests then passed.

<!-- librarian {"since":"2026-12-23","evidence":["95bbb99b:L651 tool","95bbb99b:L658 agent","95bbb99b:L680 agent"],"by":["claude-code"]} -->
