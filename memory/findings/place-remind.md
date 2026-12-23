---
title: Place remind
type: findings
---
# Place remind

## F-place-remind-3900 PlaceFire had no public initializer, so the app target could not build it
The app `AmikaPhone/Services/PhonePlaceReminders.swift` could not construct `PlaceFire` from AmikaCore because it had no public init. Fix: `public init(id: String, title: String, body: String)` added to `PlaceFire` in `AmikaCore/Sources/AmikaCore/PlaceReminders.swift`; the 100 place and Delete All tests passed after it.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1364 tool","28e86897:L1370 agent","28e86897:L1371 agent","28e86897:L1372 tool"],"by":["claude-code"]} -->
