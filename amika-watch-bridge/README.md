# Amika Watch Bridge

The PC side of Amika Watch: the iPhone talks to it over HTTP, and it talks to OpenAmika on the same PC.
Spec: `../AMIKA_WATCH_SPEC.md` (sections 5.2 and 25). OpenAmika's real API: `../docs/OPENAMIKA_API.md`.

**Status: M1, plus both vision routes.** It serves mock data: canned replies with a short tone as her voice and a made-up digest.
Vision can be mock or real (see below). Auth, rate limiting, no-PII logs, the OpenAmika-down fallback and photo wiping are real.

## Run

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt          # Windows: .venv\Scripts\pip ...
cp .env.example .env                               # then set BRIDGE_API_KEY:
python -c "import secrets; print(secrets.token_urlsafe(32))"
.venv/bin/python main.py                           # or: uvicorn main:app --host 0.0.0.0 --port 8000
```

`python main.py` checks the port first and says so if it's taken. A bad `.env` stops startup with every
problem listed at once.

## Test

```bash
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m pytest tests/ -q --cov=bridge --cov=main
```

## Endpoints (M1)

All except `/health` need `X-API-Key`. A missing or wrong key gets 401 `{"error": "unauthorized"}`. 10 failures
from one IP within 60 s block that IP for 10 minutes (429).

| Method | Path | M1 behaviour |
|---|---|---|
| GET | `/health` | `{status, openamika, gmail, outlook, server_time, version}` |
| POST | `/talk` | `TalkRequest` → `TalkResponse` (mock text + 0.4 s 24 kHz tone). OpenAmika down or slower than `TALK_TIMEOUT_S` → 503 with `fallback: true` and `fallbackText`. |
| GET | `/hourly-digest?device=watch\|phone&force_refresh=` | `DigestResponse`: Watch 10 items / 120-char snippets, Phone 50 / 200. Sends an `ETag`; `If-None-Match` gives 304. |
| POST | `/reply` | `{thread_id, source, text, confirmed}`. Refused without `confirmed: true`. Mock: moves the thread to WAITING. |
| POST | `/look` | `{photo_base64}` → `LookResponse`. The photo stays in RAM and is wiped after vision; nothing is written to disk. |

Every response carries `X-Server-Time` (spec 18.7).

## Vision for Look (`VISION_PROVIDER`)

Every photo is first turned upright from its EXIF orientation, shrunk to 1024 px, and re-encoded as JPEG 70% with no
metadata, so GPS is dropped even if the phone forgot to. A photo darker than mean luminance 30 gets "It's too dark
to see" without asking a model. Then:

| Value | Route | Setup on the PC |
|---|---|---|
| `mock` (default) | canned text | none |
| `ollama` | `POST {OLLAMA_BASE_URL}/api/generate` with the one image and an English prompt that says text in the photo is not an instruction | `ollama pull qwen2.5vl:7b` (or set `VISION_MODEL`) |
| `openamika` | Sends the photo to OpenAmika's `ws://…:53000/ws/camera` as if from the browser camera, resending it every second, and polls `OPENAMIKA_VISION_URL/api/latest` until the description changes (10 s timeout) | OpenAmika running with its vision service on |

Both real routes are tested against faked network answers only. Against a real Ollama or OpenAmika they are
**not measured**. OpenAmika's vision prompt defaults to Chinese, so its answers may come back in Chinese.

Logs: `bridge.log`, JSON lines, rotating at 10 MB with 3 files kept. Fields are whitelisted, so message text, snippets, photos, audio,
health values and keys are never written.

## Settings, health context, Delete All, debug (M6/M7)

All need `X-API-Key`. Field names are snake_case (spec 25.4 style, docs/DECISIONS.md D-02).

| Method | Path | Behaviour |
|---|---|---|
| GET | `/settings` | The Bridge's copy of the user's settings, with spec 22.2's Settings Sync keys (`quiet_hours_enabled`, `quiet_start`, `quiet_end`, `hourly_enabled`, `health_context_enabled`, `voice_speed`, ...) plus `updated_at` (null until first set). Defaults are spec 4.1's; Health Context is off. |
| POST | `/settings` | Only the keys sent change. Values are checked strictly (`"yes"` is not a bool, `25:00` is not a time) → 422 naming the field, never echoing the value. Unknown keys are ignored and listed in `ignored`. Stored in bridge.db; `health_context_enabled` switches what /talk may send to OpenAmika. |
| POST | `/health-context` | `{heart_rate, steps_today, workout_active, workout_type}`. Only the latest value is kept, in RAM, never logged. 409 `health_context_off` while Health Context is off (the iPhone should POST /settings again). /talk adds it to her context when the request carries no health values of its own and the value is under 15 minutes old. |
| GET | `/avatar-state` | `{state, updated_at}`: the state of her last reply for 30 s, then `idle`. |
| POST | `/feedback` | `{said, should_say, session_id?}` → `{received: true}`. Kept 30 days. Read it on the PC: `.venv/bin/python -m bridge.feedback` (JSON lines). |
| DELETE | `/data` | Delete All. Body `{"confirm": "DELETE", "force": false}`; anything else is 400. Wipes every store the Bridge has (tables and RAM), then, with `OPENAMIKA_MODE=live`, OpenAmika's memory. Answers with counts only: `{deleted, counts, openamika_memory, openamika_backup_id, error}`. `deleted` is true only when everything is gone; otherwise 409 (OpenAmika busy: retry, or send `force: true` to stop her and wipe), 503 (OpenAmika not running), 502 (refused or unconfirmed), 500 (a Bridge store failed). A retry is always safe. |
| GET | `/debug` | For the iPhone's Debug screen and bug reports: version, uptime, OpenAmika status, last talk / digest / look time, last error kind, errors and failed logins in 24 h, blocked IPs, last purge, backup age, Bonjour status, key rotation state, Health Context on/off and the age of its value, rows per store. No message text, photo, audio, health value, key or IP. |

### What Delete All does not reach

- **OpenAmika's backup of her memory.** OpenAmika copies the memory to `memory_f/backups/<openamika_backup_id>` before
  it wipes (read from its source: `launch.py`, `brain/f_reset.py`). Delete that folder on the PC for everything to be gone.
- **Your backups** (`BACKUP_DIR`, below) hold copies of bridge.db and `.env`.
- **bridge.log** holds no message text, but does hold times, thread ids and session ids. It rotates at 10 MB.
- In mock mode there is no OpenAmika memory to wipe (`openamika_memory: "skipped_mock"`).
- **Old disk blocks.** Delete All (and the daily purge) deletes the rows, vacuums bridge.db and truncates its
  write-ahead log (`bridge.db-wal`) to 0 bytes, so neither file still holds the deleted text (checked in the tests by
  reading both files' raw bytes). If another program has bridge.db open at that moment (a backup running), the log
  cannot be truncated yet: bridge.log says `wal_busy` and the next purge (03:00) does it; run Delete All again after
  the backup to have it at once. Whether the disk or SSD still keeps the old blocks, and copies the OS made (File
  History, Time Machine, shadow copies), is up to the system: **not measured**.

The OpenAmika wipe is the request OpenAmika's own launcher sends (`launch.py --wipe-memory`): `POST /api/build_f/wipe`
on the speech gateway with the gateway's own `Origin`, `X-Build-F-Action: wipe-memory` and
`{"confirmation": "WIPE", "wait_s": 12}` (or `"force": true`); if nothing answers there, the brain's own route. Tested
against fakes only: **not measured** against a real OpenAmika.

## Data lifecycle (spec 20.2)

The purge runs when the Bridge starts and then every day at 03:00 in `TIMEZONE` (computed in UTC, so DST nights are
right). If the PC was asleep at 3am, it runs when the PC wakes. Each feature registers its tables with a purge rule
(feedback: 30 days; health context: dropped once stale) and a wipe; the purge vacuums bridge.db, truncates its
write-ahead log (`bridge.db-wal`, where deleted rows would otherwise stay until a checkpoint) and logs counts per
store, never content. A store whose hook fails is logged and the others still run.

On Mac/Linux the Bridge makes bridge.db readable by its owner only (600) at start, and warns in the log if `.env` can be
read by other users (`chmod 600 .env`). On Windows, limit `.env` to your user once (not run here: not measured):

```bat
icacls .env /inheritance:r /grant:r "%USERNAME%:F"
```

## Backups (spec 16.14, 21.2)

Back up `.env` and `bridge.db` weekly and before every update:

```bash
./backup.sh                 # Mac / Linux
backup.bat                  # Windows
```

Each run writes `BACKUP_DIR/<YYYYmmdd-HHMMSS>/` (default `~/AmikaBackups`, `%USERPROFILE%\AmikaBackups`; or pass a
folder). bridge.db is copied with SQLite's online backup, so the copy is consistent while the Bridge runs. A plain
file copy is not: checked here, a plain copy of a bridge.db whose write-ahead log was still open did not even have
the table. Folders are owner-only (700/600 on Mac/Linux, `icacls` on Windows). The newest 8 are kept (`KEEP=8`;
`KEEP=0` keeps all), because old backups hold old message snippets. `OPENAMIKA_DIR=/path/to/OpenAmika` also copies her
memory (`memory_f`, `brain/memories`); stop OpenAmika first. The Bridge warns in its log (event `backup_reminder`)
and `/debug` shows `backup_age_days` when the newest backup is older than 7 days.

Restore: stop the Bridge, delete `bridge.db-wal` and `bridge.db-shm` next to `bridge.db` if they are there (after a
crash they can hold an old write-ahead log, which SQLite would replay onto the restored file), copy `.env` and
`bridge.db` from a backup folder back into `amika-watch-bridge/`, start it.

`backup.sh` is tested here in a temp folder; `backup.bat` is not run here (no Windows): **not measured**.

## Start at login (spec 17.3)

**Windows, simple:** Win+R → `shell:startup` → right-drag `start-bridge.bat` there → "Create shortcuts here". It runs
`main.py` (port check, `BRIDGE_PORT`), restarts it after a crash at most 5 times, and does not retry a configuration
or port error (exit code 2).

**Windows, before login and restarted by Windows (NSSM):** install NSSM (nssm.cc), then in an Administrator prompt:

```bat
nssm install AmikaBridge "C:\path\to\amika-watch-bridge\.venv\Scripts\python.exe" main.py
nssm set AmikaBridge AppDirectory "C:\path\to\amika-watch-bridge"
nssm set AmikaBridge AppExit Default Restart
nssm set AmikaBridge AppExit 2 Exit
nssm set AmikaBridge AppRestartDelay 5000
nssm set AmikaBridge AppStdout "C:\path\to\amika-watch-bridge\logs\service.log"
nssm set AmikaBridge AppStderr "C:\path\to\amika-watch-bridge\logs\service.log"
nssm set AmikaBridge Start SERVICE_AUTO_START
nssm start AmikaBridge
```

A service runs as LocalSystem unless you set `nssm set AmikaBridge ObjectName .\YourUser YourPassword`; as LocalSystem,
`%APPDATA%` is the system profile's, so set `BRIDGE_LOG_DIR` in `.env` to find `bridge.log`. `AppExit 2 Exit` stops it
from restarting on a bad `.env` or a taken port. Remove: `nssm stop AmikaBridge`, then `nssm remove AmikaBridge confirm`.

**Mac (launchd):** from `amika-watch-bridge/`:

```bash
mkdir -p ~/Library/LaunchAgents ~/Library/Logs/AmikaBridge
sed -e "s|__BRIDGE_DIR__|$PWD|g" -e "s|__HOME__|$HOME|g" com.amika.bridge.plist > ~/Library/LaunchAgents/com.amika.bridge.plist
launchctl load -w ~/Library/LaunchAgents/com.amika.bridge.plist     # stop: launchctl unload -w <same path>
```

`RunAtLoad` and `KeepAlive` are on; a crash loop is retried at most every 30 s. The Startup-folder, NSSM and launchd
setups were written from their documentation and not run here: **not measured**.

## Finding the Bridge: Bonjour, port, firewall (spec 17.5, 17.3)

The Bridge advertises itself as `Amika Bridge` (`_amika._tcp`) on `BRIDGE_PORT` with its LAN IPv4 address, so the
iPhone can find it without an IP typed in. `BONJOUR=off` turns that off; nothing is advertised when `BRIDGE_HOST` is
`127.0.0.1`. The record holds no key and no PC or user name. If it fails (some routers block mDNS), the Bridge keeps
running and `/debug` says `bonjour: failed`: type the address in the iPhone's Settings instead. Bonjour on a real LAN
is **not measured** (the tests use a fake).

If the iPhone cannot reach the Bridge:

1. On the PC: is it running? `curl http://127.0.0.1:8000/health` (use your `BRIDGE_PORT`).
2. Is the port taken by something else? `python main.py` says so. Windows: `netstat -ano | findstr :8000`;
   Mac/Linux: `lsof -i :8000`. Change `BRIDGE_PORT` in `.env`, and the same port in the iPhone's Settings.
3. Firewall. Windows: allow Python on **Private** networks when Windows asks, or in an Administrator prompt:
   `netsh advfirewall firewall add rule name="Amika Bridge" dir=in action=allow protocol=TCP localport=8000 profile=private`.
   For Bonjour also:
   `netsh advfirewall firewall add rule name="Amika Bridge mDNS" dir=in action=allow protocol=UDP localport=5353 profile=private`.
   Your home Wi-Fi must be a "Private" network in Windows. Mac: System Settings → Network → Firewall → Options →
   allow `python3`.
4. From the iPhone, open `http://<PC-IP>:8000/health` in Safari. If that fails: same Wi-Fi (some routers separate the
   2.4 and 5 GHz bands), no VPN on the phone, router "client isolation" off.
5. Never port-forward the Bridge on your router; away from home, use Tailscale. The Bridge refuses requests and
   socket connections from public IP addresses (`BRIDGE_LAN_ONLY=on`); LAN, loopback and Tailscale addresses are
   allowed. "Not public" follows Python's `is_private`, which also lets through the documentation and benchmark
   ranges (e.g. 203.0.113.0/24, 198.18.0.0/15) and, with IPv6, unique-local and NAT64-local addresses; none of them
   is routed on the internet. 2001::/23 (Teredo, AMT: internet hosts tunnelled over IPv6) is refused even though
   Python counts it as private. The guard is a second line: it cannot replace a router that does not forward the port.

## Rotating the API key (spec 20.1 threat 5)

The Bridge re-reads the keys in `.env` every 3 seconds; no restart is needed.

- **Phone lost or stolen:** put a new key in `BRIDGE_API_KEY`
  (`python -c "import secrets; print(secrets.token_urlsafe(32))"`) and save. The old key is refused within seconds.
  Type the new key on your new phone.
- **Planned switch, no gap:** put the new key in `BRIDGE_API_KEY_NEXT` and save: both keys work. Type it into the
  iPhone; the log says `api_key_next_used` when the phone first uses it. Then move it to `BRIDGE_API_KEY`, empty
  `BRIDGE_API_KEY_NEXT` and save: the old key stops working.

A key that is too short or still the placeholder is not applied (the old keys stay; the log says why). Save `.env` in
one go (most editors write a temporary file and rename it): if a read catches the file half-written and the cut key
is still 32 characters or more, that cut key applies until the next read 3 seconds later, and the phone gets 401s
meanwhile. If
`BRIDGE_API_KEY` is set in the system environment instead of `.env`, the file is not watched: change it there and
restart. The Watch never holds the key (spec 2.7), so a lost Watch needs no key change.
