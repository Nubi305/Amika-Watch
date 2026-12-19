# Brief: place-remind (reminders that fire when they arrive or leave a place)

Branch `claude/v15-place-remind`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

"Remind me when I get home", "when I leave work", "next time I'm at the store": the reminder a phone companion can't
fake, and missing today. Research: `docs/research/REPO_SWEEP_2026-12.md`, idea #2 (OwnTracks MIT, Home Assistant
iOS Apache-2.0; others listed there are ideas only).

## Rules

- D-009 and privacy: no location history is ever stored. Only the regions she was asked to watch, on the iPhone,
  out of backups. Delete All removes every region. Nothing leaves the device.
- AGENT.md: a new tool `places.remind` with off, ask first and on (default ask first). Off asks iOS for nothing.
- R-024: fixed clock. R-97200: bounded waits. Made-up places and coordinates in tests.
- Reminders fire in her words, through the remind-me worker's notification format and proactive gate
  (`claude/v15-remind-me`). Merge the lead when that lands; until then use the plain reminder path.

## What to build

1. **Understand the ask** in both ports:
   - "when I get home", "when I leave work", "when I get to <place>", "next time I'm at <store>";
   - "home" and "work" come from Settings (the person sets them once; she asks the first time);
   - a named place resolves through MapKit (the places tool) and she reads it back for a yes;
   - add made-up rows to the real-task bench (dev only).
2. **Watch it** with `CLMonitor`:
   - circular regions of at least 150 m, on entry or on exit;
   - respect the system's region limit and say so when it is reached;
   - ask for "Always" location with one plain sentence of why, only when the first place reminder is set;
   - show failures (permission off, region monitoring unavailable) in her words and in Settings, never silently.
3. **Fallback:** an App Intent "I'm here" that a Shortcuts automation ("When I arrive at …") can call, so it still
   works when region monitoring is unreliable. Settings explains how, in one paragraph.
4. **Tests:**
   - parsing in both ports;
   - region set up, fired and removed with a fake monitor;
   - permission off;
   - Delete All;
   - a care episode (it still fires, in plain words);
   - the region limit.

## Not measured

Real geofence firing on a device, wake latency and battery. Say so; Developer Mode device tests come later.

## Report

Your final message gives the shas, the Compile run ids and what each item does. The commit subject is the step plus
the gate exit (R-28900).
