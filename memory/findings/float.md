---
title: Float
type: findings
---
# Float

## F-float-92700 iOS draws over other apps only through Picture in Picture
The brief (docs/briefs/float.md) says no app may draw over the Home Screen or other apps except through Picture in Picture. Her float uses AVPictureInPictureController with an AVSampleBufferDisplayLayer content source (iOS 15+). Not measured on a device: whether iOS starts the window on its own when the app is left.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L42 tool"],"by":["claude-code"]} -->

## F-float-92701 UI tests: a UserDefaults value given as a launch argument outranks what the app writes
Compile 50744074219: FloatUITests launched with -amika.float.enabled NO; tapping Let her out called UserDefaults.set(true) but the probe still read off (the argument domain outranks the app's domain), and @AppStorage on the offer never saw Not now. Use a reset flag the app acts on (-AmikaUITestFloatReset removes the keys) when a test needs the app to change the value; launch-argument defaults only for values the test never expects to change.

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-21 known_failure"],"by":["agent"]} -->

## F-float-92702 PiP may only begin in response to user interaction
Apple allows Picture in Picture to begin only in response to user interaction ('only begin PiP in response to user interaction'). So a float started by a stale ask, with no tap, cannot open the window later; the ask must be answered at once or given up (see the float step 7 decision).

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1877 tool"],"by":["claude-code"]} -->
