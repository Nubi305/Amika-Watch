# Review: claude/v15-context

Independent reviewer (read-only worktree, tests re-run at the commit, probes), 2026-12-02. Branch: origin/claude/v15-context @ d58259b (merge-base with origin/claude/epic-brown-wgr4lg: 471ba43)

**Verdict: fix**

Tests: At d58259b: Bridge pytest 998 passed, 1 skipped (venv has every dependency; the branch adds none). AmikaCore swift test: 520 tests in 81 suites passed. Bandit fails (exit 1, B105 on bridge/home.py:38). lint_plists: OK. swiftc -parse: OK on all 5 new or changed app files. CI run 46907596276 on d58259b: bridge job failure, apple job cancelled. Trial merge with epic-brown: 525 Swift tests and 999 pytest passed. My probes: an all-day event hides the next meeting (Swift probe test, then removed); Delete All count reads day_context 0 (pytest probe, then removed); toggle race reproduced in a swiftc model of the relay. Worktree /tmp/rev2-context removed.

## Blocking

### B1. amika-watch-bridge/bridge/home.py

At d58259b, CI's security scan fails: bandit B105 flags line 38, `TOKEN_PLACEHOLDER = "Bearer PASTE-A-HOME-ASSISTANT-LONG-LIVED-ACCESS-TOKEN"`, and the string is not in bandit-baseline.json. Because the bridge job failed, the Apple job was cancelled, so none of the new app code (DayContextRelay, DayContextViews, NextEventComplication, DayStore) has ever been compiled at this commit.

Failure scenario: `cd amika-watch-bridge && bandit -q -r bridge main.py -b bandit-baseline.json` exits 1 at d58259b (I reproduced this locally). CI run 46907596276: bridge job failure, apple job cancelled. It still exits 1 after a trial merge with epic-brown. The fix is already on the branch: b915fcb adds `# nosec B105`. CI run 46920381779 (head e9fda97) was still queued when I checked, so whether the app code compiles is not known.

### B2. AmikaPhone/Services/DayContextRelay.swift

Turning a switch off can be lost, and stale settings can overwrite newer ones. `refresh()` (lines 127-136) returns at once if a refresh is already running (`guard ... !running`), and the running refresh works from a copy of the settings taken when it started (`let settings = model.settings`). The 409 retries (lines 162-164 and 206-208) then POST that old copy with `updateSettings(settings.bridgeSettings)`.

Failure scenario: On this branch alone: the user turns Weather on, and refresh starts waiting for the location fix, which takes seconds. The user turns Weather off; onChange calls refresh(), which returns because one is already running. The first refresh then POSTs /weather-location, and the Bridge still has weather_enabled=true, so it keeps the rounded location, calls Open-Meteo, and puts the weather in her context line. It stays that way until the iPhone app next comes to the foreground, which can be days for a Watch-first user. After merging epic-brown (BridgeSettingsSync, commit 40c1653), the base POSTs weather off at once, but the relay's /weather-location then gets 409 weather_off, re-POSTs the old copy (weather on) and sends the location again. BridgeSettingsSync already counts the off copy as acknowledged, so it never corrects this. Calendar has the same problem through calendar_off. I reproduced the pattern with a swiftc model of the same guard and copy: iPhone switch false, Bridge weather_enabled true, Bridge location set.

### B3. AmikaCore/Sources/AmikaCore/DayContext.swift

`CalendarContext.next` (lines 47-51) sorts only by start time, so all-day events (which start at midnight) come before timed events and count toward the limit of 3. The complication uses `next(limit: 1)` (line 204), so on any day with an all-day event it shows that event all day and never shows "Next: 3pm ...", which is what the brief asks for.

Failure scenario: My probe test (AmikaCore, swift test --filter): an all-day "Sam's birthday" today plus Lunch 3-4pm, at 10am. `nextEventEntry` gives "Today: Sam's birthday", and every line of the 24 h timeline is "Today: Sam's birthday". With Vacation (multi-day, all-day), a birthday and a holiday today, `CalendarContext.next` sends [Vacation, Sam's birthday, Holiday], so the 3pm lunch never reaches the Bridge or her context. As far as I know, `predicateForEvents(calendars: nil)` includes the Birthdays and Holidays calendars, so this would happen on most days (not checked on a device). Fix: put timed events first, or give all-day events at most one slot, and have the complication skip all-day events while a timed event is ahead.

### B4. AmikaComplication/NextEventComplication.swift

The new complication and Smart Stack line show event titles, which usually contain people's names ("Next: 3pm Lunch with Sarah"), with no `.privacySensitive()` (lines 49 and 54). Spec 20.1 Threat 4 says a locked Watch's complication shows no names. The base fixed exactly this for digest sender names in 9127a2d and rated it H in SPEC_STATUS. The CI guard `.github/scripts/test_lockscreen_privacy.py` only checks Texts built from `names`, so it passes on the merged tree (8 passed).

Failure scenario: Calendar on, Watch taken off the wrist (locked): the face still shows "Next: 3pm Lunch with Sarah" and "Now: Interview with ...". Fix: add `.privacySensitive()` to both `Text(entry.next.line ...)` and extend the CI guard to cover `entry.next.line`.


## Non-blocking

- Delete All reports the wrong count: DELETE /data returns `counts.day_context: 0` even when 2 events, a location and a forecast were held (my probe through TestClient). The cause: `bridge_settings` is wiped first (stores are sorted by name), its settings hook calls `on_settings(defaults)`, which forgets everything, so `day_context`'s own wipe counts 0. The data is cleared; only the count is wrong, which contradicts CONTEXT.md's 'day_context in the store counts'.
- DayContextRelay.clearWatch() only runs when the in-memory `watchHasEvents` is true. If the user revokes calendar access in iOS Settings (iOS restarts the app), the next launch takes the `.denied` path with watchHasEvents=false: the Watch keeps showing the old titles for up to 24 h, and the Bridge is not told (it keeps the events for up to 6 h with calendar_context_enabled still true).
- LocationOnce.fix() (DayContextRelay.swift:59-73) waits with no timeout. If CoreLocation never calls back (for example, requestLocation() called while authorization is still .notDetermined; not verified), refresh() hangs with running=true and every later calendar, weather, home and switch refresh is dropped until the app is relaunched. Add a timeout (around 15 s).
- Claims that don't match the code: calendar_context.py:21 says the iPhone also sends 'on background refresh' (not built; CONTEXT.md says so); DayContext.swift:219 says calendar_push uses `updateApplicationContext`, but the code uses sendOrQueue (sendMessage or transferUserInfo); the Settings footer says Amika uses these 'in her morning hello', but nothing calls `day_context.brief()` on this branch.
- The Settings copy (DayContextCopy.home) and her context line (home.CONTEXT_PART) both say 'every change waits for your Yes'. That depends on the user's OpenAmika tools.json: GET /home cannot see tool policies (filter_status drops them) and `--check` is a manual step, so the Bridge never verifies it at runtime. The Settings row also doesn't say that turning Home off leaves Home Assistant reachable inside OpenAmika (CONTEXT.md does).
- home.status_from finds the Home Assistant server by name only, because the filtered status has no url or kind. A server registered under another name (for example 'house') is reported as 'Add Home Assistant to OpenAmika's Tools' even when it is connected.
- UNTRUSTED_RULE still says '(an email or a camera)', but calendar titles and places are now labelled UNTRUSTED. The model is still told not to follow them, so this is a wording mismatch only.
- /weather-location awaits refresh() even when a background refresh started by a turn is already running, so Open-Meteo can be called twice at once. This only costs a request.
- Tests and fixtures use New York coordinates (40.71, -74.01), America/New_York and 'Lunch with Sarah'. They look made up and match the base's existing .env.example and fixtures. The lead may want to confirm none of it is the user's real place. The diff has no images, base64 blobs or likeness material.
- Decisions for the lead to number: the printed tools.json marks only GetLiveContext and GetDateTime as explicit 'auto'; events older than 6 h are dropped and 'next' reaches 24 h ahead; a forecast is used for up to 3 h and cached for 30 min; the Home switch only controls her context line and the Settings row, not OpenAmika's access.

## Claims not checked

- Whether the app code compiles (DayContextRelay, DayContextViews, NextEventComplication, DayStore, the WatchViewModel case): never compiled at d58259b (Apple CI job cancelled). I read it for API and isolation errors and found none; `swiftc -parse` passes on all 5 files.
- CoreLocation requestLocation() behaviour when called right after requestWhenInUseAuthorization() while authorization is still .notDetermined: not verified.
- That EventKit's predicateForEvents(calendars: nil) returns the Birthdays and Holidays calendars (this makes the all-day finding common): from general knowledge, not checked on a device.
- Home Assistant MCP tool names (GetLiveContext, GetDateTime, HassTurnOn, ...): CONTEXT.md marks them 'not measured'. I did not verify them against a live HA server.
- The live Open-Meteo API, a real calendar, a real location fix, and WidgetKit redaction on a locked Watch: all not measured (the branch says so for the first three).

## Merge notes

- Merge at least b915fcb (the bandit B105 fix), or the branch head e9fda97, not d58259b. CI run 46920381779 (e9fda97) was queued when I checked; wait for a green apple job.
- Trial merge of d58259b with origin/claude/epic-brown-wgr4lg: no textual conflicts. Merged tree: AmikaCore 525 tests passed; Bridge 999 passed, 1 skipped; .github/scripts 8 passed; bandit still exit 1 until b915fcb.
- Two writers of POST /settings after merge: the base's PhoneModel.pushSettings with BridgeSettingsSync (40c1653) and DayContextRelay.syncSwitches plus its 409 retries. Remove syncSwitches, and send 409 calendar_off / weather_off to `bridgeSettings.forget()` + `syncBridgeSettings()`, the way the base handles health_context_off. That also fixes the stale-copy overwrite.
- Heart (v15-heart): bridge/moments.py morning_brief does not read `ctx.state["day_context"].brief(now)` ({parts, lines}); whichever branch merges second must wire it in. Heart adds 3 BridgeSettings keys (moment_*): expect conflicts in schemas.py BridgeSettings, BridgeOpsModels.swift, Settings.swift and the settings dict in test_contract.py REQUESTS. BridgeOpsTests `body.count == 24` becomes 27; regenerate settings_*.json with UPDATE_FIXTURES=1. Heart also edits app.py (after_features hook, next to the feature loop) and WatchViewModel.
- WatchViewModel.handle switch: perf, voice, crisis, heart, alerts and redteam all add cases near `.quickIdeaAck`. Keep `case .calendarPush(let push): DayStore.write(push)` above `default:`, or the push falls through to ApprovalsWatchModel and is ignored. WCMessage.swift is also edited by heart, crisis, perf, voice and redteam; keep the `calendar_push` type, dictionary and decode cases.
- Config, .env.example, README and features.py: alerts, redteam, installer, bridge-ops and crisis also add fields at the end of Settings/load_settings in config.py and append to FEATURES. Keep `bridge.day_context` before `bridge.hardening` (which must stay last). New env keys: WEATHER_UNIT, OPEN_METEO_URL, HOME_ASSISTANT_URL.
- AmikaPhone/Info.plist adds NSCalendarsFullAccessUsageDescription, NSLocationWhenInUseUsageDescription and NSLocationDefaultAccuracyReduced; alerts, heart and redteam also edit this file, so keep every key (lint_plists.py catches duplicates). No new entitlements; the Watch uses the App Group PetStore already has. AmikaPhone/Views/PhoneViews.swift gets one line, `DayContextSettingsSection(model:)`, which story, crisis, voice and alerts also touch.
- Complication: AmikaComplicationBundle gains AmikaNextEventComplication (kind AmikaNextEventComplication). The timeline is an extension of ComplicationTimeline in DayContext.swift, so ComplicationTimeline.swift itself is unchanged. Extend test_lockscreen_privacy.py to cover `entry.next.line` once .privacySensitive() is added.
- No migration: day_context is RAM-only (StoreSpec with an empty schema); stored bridge_settings rows without the 3 new keys load as off. When a device-side Delete All lands, it must call Shared/DayStore.clear() on the Watch (nothing calls it now, like PetStore.clear()).
- Any new path that builds her context (alerts' inject, heart's moments) has to read `ctx.state["context_line_hooks"]` if it should know the day; only /talk (and /audio through it) does now.
- For the project's notes: bandit runs in CI's bridge job (`bandit -q -r bridge main.py -b bandit-baseline.json`), and a placeholder token string trips B105 (seen on d58259b). In DELETE /data, stores are wiped in name order and bridge_settings' hook forgets RAM stores first, so their counts read 0 (my probe on day_context).
