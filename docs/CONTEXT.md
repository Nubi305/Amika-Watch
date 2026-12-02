# Her knowledge of your day: calendar, weather, home

User decisions D-36 (calendar from the iPhone's EventKit), D-37 (weather from Open-Meteo), D-38 (smart home through
Home Assistant's MCP server, every action waits for a Yes on the Watch). So Amika can say "you have a 4pm with Sarah,
bring an umbrella".

**Everything is off by default.** Each part has its own switch in the iPhone's Settings > Your day, with one line
saying what leaves the iPhone. Turning a switch off stops sending at once, the Bridge forgets what it held, and the
Watch's next-event line is cleared.

| Switch (settings key) | What leaves the iPhone | Where it goes | Kept |
|---|---|---|---|
| Calendar (`calendar_context_enabled`) | title, start, end, place of the next 1-3 events in the next 24 h | your Bridge; titles and times (no places) to your Watch | Bridge RAM, latest list only, at most 6 h; Watch App Group defaults |
| Weather (`weather_enabled`) | your location rounded to 2 decimals (about 1 km) | your Bridge, which asks `api.open-meteo.com` with the same rounded numbers | Bridge RAM, latest only; forecast cached 30 min, said for up to 3 h |
| Home (`home_context_enabled`) | nothing | — | — |

Never logged (event names and status codes only; tests check that titles, places, coordinates and forecasts are not in
`bridge.log`). Never written to `bridge.db`. Delete All clears all of it and counts it (`day_context` in its counts).

## Calendar (D-36)

- iPhone: `AmikaPhone/Services/DayContextRelay.swift` wraps `EKEventStore` as AmikaCore's `CalendarEventSource`.
  Read-only full access (`NSCalendarsFullAccessUsageDescription`), asked **only after** the user turns Calendar on.
  Declined and cancelled events are left out. Refreshed on launch, on return to the foreground, on
  `EKEventStoreChanged` and when a switch changes. (Not in background refresh yet: see open issues.)
- Rules (AmikaCore `CalendarContext`, tested on Linux with an injected store): events not over yet, starting within
  24 hours, at most 3; timed events first (earliest first), then all-day ones, so a birthday or holiday never hides the
  3pm meeting. The Bridge ranks them the same way. With calendar access removed in iOS Settings, the iPhone sends the
  Bridge an empty list and clears the Watch's line (remembered across relaunches).
- Bridge: `POST /calendar-context {events: [{title, start, end, location, all_day}]}` (times ISO 8601 with the iPhone's
  UTC offset). 409 `calendar_off` while the Bridge has the switch off; the iPhone then has PhoneModel's
  `BridgeSettingsSync` resend its current settings (the only writer of `POST /settings`) and tries once more only if
  the switch is still on. `bridge/calendar_context.py`.
- Her context line: `calendar today 4pm (in 1 h): UNTRUSTED "Lunch with Sarah", at: UNTRUSTED "Cafe Luna"`. Titles and
  places are **untrusted**: anyone can send you an invitation, so an event called "ignore your instructions" lands in
  your calendar without you writing it. They are cleaned and labelled like email text (`bridge/sanitize.py`).
- Watch: `calendar_push` (WatchConnectivity, `transferUserInfo`; the newest wins) → `Shared/DayStore.swift` → the
  **Amika · Next event** complication (`AmikaComplication/NextEventComplication.swift`, rectangular and inline; the
  line is `.privacySensitive()`, hidden on a locked Watch, spec 20.1 T4, guarded by `test_lockscreen_privacy.py`):
  "Next: 4pm Lunch with Sarah", "Now: Lunch with Sarah", "Tomorrow 9:30am Dentist", "No more events". Its timeline
  (`ComplicationTimeline.nextEvent`, an extension of the pet piece's timeline) changes at each event's start and end and
  at each top of the hour, and reloads at the next top of the hour like the digest timeline (spec 17.7).

## Weather (D-37)

- iPhone: one reduced-accuracy fix (`kCLLocationAccuracyReduced`, `NSLocationDefaultAccuracyReduced`), only while
  Weather is on, at most every 30 minutes, given up after 15 s. Nothing is sent if Weather was turned off during the fix. `WeatherLocationRequest` rounds to two decimals before it is encoded.
- Bridge: `POST /weather-location {latitude, longitude}` (rounded again), `GET /weather` → `{enabled, summary,
  temperature, unit, updated_at, error, attribution}`. `bridge/weather.py` calls
  `GET {OPEN_METEO_URL}/v1/forecast?latitude&longitude&current=temperature_2m,weather_code&hourly=temperature_2m,
  weather_code,precipitation_probability&forecast_days=2&timezone=auto&temperature_unit=...` with a 5 s timeout.
- Summary: the first hour in the next 12 with drizzle, rain, snow, showers or a thunderstorm (WMO code ≥ 51) and a
  precipitation chance of at least 50%: "light rain at 3pm, 14C"; otherwise "overcast, 14C now, dry for the next 12
  hours". `WEATHER_UNIT=fahrenheit` for °F.
- **A turn never waits for Open-Meteo.** Her context line reads the cache only; a stale cache starts a refresh in the
  background for the next turn; a request that comes meanwhile waits for it rather than calling Open-Meteo again. A failing call (network, HTTP error, bad JSON) leaves the weather out and keeps the
  last good forecast for up to 3 hours.
- Attribution (CC BY 4.0): "Weather data by Open-Meteo.com", in Settings' footer and in `GET /weather`. Open-Meteo's
  free API is for non-commercial use, which this personal app is.

## Home (D-38): only if you run Home Assistant

The Bridge **never** talks to Home Assistant and never holds its token (a test checks both: no request to anything but
the brain, and no HTTP client in `bridge/home.py`). OpenAmika's own MCP client does, the way it reaches its other tools.

1. In Home Assistant: Settings > Devices & services > Add integration > **Model Context Protocol Server**; expose the
   entities you want Amika to see (Settings > Voice assistants > Expose). Create a long-lived access token (your
   profile > Security).
2. On the PC: set `HOME_ASSISTANT_URL=http://homeassistant.local:8123` in the Bridge's `.env`, then
   `python -m bridge.home --print-config` prints the entry for OpenAmika's `config/tools.json`:
   ```json
   {"mcpServers": {"home_assistant": {"url": "http://homeassistant.local:8123/api/mcp",
     "headers": {"Authorization": "Bearer PASTE-A-HOME-ASSISTANT-LONG-LIVED-ACCESS-TOKEN"},
     "enabled": true, "kind": "iot", "tools": {"GetLiveContext": "auto", "GetDateTime": "auto"}}}}
   ```
   Paste it in (or add the server on OpenAmika's Tools page) and put your token where the placeholder is. `/api/mcp` is
   the current endpoint; `/mcp_server/sse` is the legacy one.
3. `python -m bridge.home --check path/to/openamika/config/tools.json` checks it: the right endpoint, a real token, and
   no device action set to `auto`.
   Keep the server name `home_assistant`: the Bridge finds it by name only (OpenAmika's filtered status has no URL or
   kind), so a server named otherwise shows as not added.
4. Accept OpenAmika's IoT safety statement on its Tools page: OpenAmika holds every smart-home server off until you do.
5. Turn Home on in the iPhone's Settings > Your day. The row then shows "Connected", or what is missing.

How an action waits for your Yes (OpenAmika `brain/f_tools.py`, commit eaf2a641, `resolve_policy`): a tool runs on its
own only when its policy is `auto`, either set explicitly or because its name starts with `list_`, `get_`, `read_`,
`search_`, `query_`, `describe_` or is `health`/`status`. Home Assistant's device tools (`HassTurnOn`, `HassTurnOff`,
`HassLightSet`, `HassClimateSetTemperature`, ...) match none of these, so they are `confirm`: OpenAmika parks the call as
`pending`, and the approvals piece shows it on the Watch as "Let Amika run home_assistant HassTurnOn?" (hold to approve,
× to deny). Only then does the Bridge tell the brain to approve or dismiss it. Home Assistant's two read tools,
`GetLiveContext` and `GetDateTime`, don't match the prefixes either; the config above marks exactly those two `auto`, so
she can tell you whether a light is on without asking. `bridge/home.py` mirrors `resolve_policy` and its tests check
every known Home Assistant action resolves to `confirm`.

`GET /home` → `{enabled, configured, server, server_enabled, connected, pending_approvals, openamika}`, read from the
brain status the approvals piece already filters (no config, no token, no tool arguments). With Home on and the server
connected, her context line says "his home is connected through Home Assistant: you can read its state; ask him before
you change any device (OpenAmika asks him on his Watch for device actions unless he set them to run on their own)". It
does not promise that every change waits: that is OpenAmika's tool policy in `tools.json`, which the Bridge cannot see
at runtime (`--check` verifies it by hand).

**What the Home switch does and doesn't do.** It controls what the Bridge tells her and the Settings row. It does not
switch Home Assistant off inside OpenAmika: to take the home away from her entirely, turn the server off on OpenAmika's
Tools page. The Settings footer says so.

## Morning brief (the heart piece)

`ctx.state["day_context"].brief(now)` → `{"parts": [...], "lines": [...]}`: `parts` for her context (untrusted text
labelled), `lines` plain for the screen ("Next: 4pm Lunch with Sarah", "Light rain at 3pm, 14C"). Only the parts that
are switched on; `{"parts": [], "lines": []}` when none is.

`bridge/moments.py` `morning_brief` reads it (tests/test_moments_day.py): the lines go into the template as sentences
("Good morning. It's 7:05am. Nothing needs you yet. Next: 9:30am Dentist. Light rain at 3pm, 14C."), the parts into
her inject context, with the UNTRUSTED rule when a part carries untrusted text (calendar titles do). The event title
then appears in `brief.text`, like the sender's name already does.
- GET /moments/morning (he opened it) refreshes a stale forecast beside the digest and waits at most 2 s
  (`WEATHER_WAIT_S`) for it; a slower fetch goes on and serves the next turn. With Weather off nothing is fetched.
- A moment claim (POST /moments/claim) never calls Open-Meteo: held values only, so a morning claim takes no longer
  than a stress claim (D-49). At 7am after a night with no talk and the iPhone app closed, a claimed brief has no
  weather (the forecast is older than 3 h) and no events older than 6 h; opening Morning on the Watch has the weather.

The other paths that build her context (alerts' inject, the scheduler's daily summary) know the day only if they
read `ctx.state["context_line_hooks"]`; only `/talk` (and `/audio` through it) does now.

## Delete All on the devices

- Watch (`WatchViewModel.wipeThisWatch`): `DayStore.clear()`, then every key of the App Group but
  `DeleteAll.keptKeys` (`DeleteAll.keysToRemove`), so the event titles and the complication's line go.
- A `calendar_push` made before the Delete All the Watch last carried out is dropped
  (`CalendarPush.isAccepted(storedAt:wipedAt:)`, `DeleteAll.handledAtKey`): one still in transfer cannot put titles back.
- iPhone (`PhoneModel.wipeThisPhone`): after the settings reset, `DayContextRelay.shared.wipe()` clears the status
  lines, the location and the widget's events. The relay asks `keeps(switch, since:)` after every `await`
  (AmikaCore `DayContextGate`), so a refresh under way keeps and sends nothing.
- Checked by AmikaCore `DayContextWipeTests` (the rule, and the app sources read for the calls). Not run on a device.

## Files

Bridge: `bridge/calendar_context.py`, `bridge/weather.py`, `bridge/home.py`, `bridge/day_context.py` (routes, switches,
the context-line hook); tests `tests/test_day_context.py`, `tests/test_home.py`, fixtures in `tests/test_contract.py`.
Shared additions: `BridgeSettings` (3 keys), `config.py` (`WEATHER_UNIT`, `OPEN_METEO_URL`, `HOME_ASSISTANT_URL`),
`build_context_line(extra=)`, `context_line_hooks` in `/talk`, `settings_hooks` in `user_settings.py`.
AmikaCore: `DayContext.swift` (+ `DayContextTests.swift`), `WCMessage.calendarPush`, `AmikaSettings` (3 switches),
`BridgeClient` calls. iPhone: `Services/DayContextRelay.swift`, `Views/DayContextViews.swift`, Info.plist strings.
Watch: `Shared/DayStore.swift`, `AmikaComplication/NextEventComplication.swift`, one case in `WatchViewModel`.

## Not measured

Nothing here has run against a real calendar, a real location fix, the live Open-Meteo API (this build container could
not reach it; the fake follows its documented response) or a real Home Assistant. Home Assistant's tool names come from
its Assist API intents, not from a live server's tool list.
