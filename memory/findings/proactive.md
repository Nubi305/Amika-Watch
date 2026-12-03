---
title: Proactive
type: findings
---
# Proactive

## F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
Spike 2026-12-02 (docs/HOURLY.md, sources there). UNNotificationSound(named:) is not available on watchOS (Frameworks Engineer: 'not currently'), so a Watch notification at :00 gives only the system tap+chime and text; Amika speaks on the Watch when the user taps it (pre-rendered clip). iPhone notifications mirrored to the Watch play the default sound there. Time Sensitive Notifications capability: paid programs only. No public real-time wrist detection; WKInterfaceDevice.batteryState (charging/full) is the proxy, needs isBatteryMonitoringEnabled. Background refresh: a few seconds, ~4/hour only with a complication on the active face, no speaker audio. Smart-alarm extended runtime session: foreground-armed, one at a time, alarm UI: rejected for hourly. Watch-scheduled local notifications are Watch-only (not routed to an unlocked iPhone).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-heart-01 Heart B5 holds with a steady clock; clock set-back gaps
heart-b 86a9451 merged into the lead. Event-sequence probe (exhaustive depth 5/7 plus 60-150k random runs, 4 time zones): 0 sends with Health Context off, 0 double check-ins with a steady clock. A Watch clock set back 30-60 s inside the wait can still show two (Moments.swift:238 compares wall times; MomentsWatch.swift:172 can move the ledger backwards). Source: docs/reviews/v15-heart-r6.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->
