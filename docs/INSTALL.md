# Install Amika Watch: from zero to Amika on your wrist

What takes part: the **PC** that runs OpenAmika (Windows + NVIDIA, spec 17.4), which also runs the **Bridge**, and
your **iPhone** with its paired **Apple Watch**. **No Mac is needed:** GitHub's macOS machines build the app (next
section), and you sign and install it from Windows. With a Mac you can build and re-sideload it yourself instead
("Re-signing every 7 days", Mac). The scripts here set up the Bridge.

What was checked: the scripts' logic is tested on Linux (`tests/test_install_*.py`: install.sh and uninstall.sh run
for real in a temp folder, resideload.sh against fake Xcode tools), and the CI jobs `install-windows` and
`install-macos` run install.ps1 / install.sh for real on GitHub's clean Windows and macOS machines (start the Bridge,
`/health` 200, 401 without the key, second run changes nothing, uninstall removes the autostart). Not measured: a
run on your own PC or Mac, a real build and install on a real iPhone with a free Apple ID, the CI-built `.ipa`
signed with WatchBridge, the WinSW service under a
real Windows account with a Microsoft-account password, the resideload agent firing after 6 days, and WatchBridge.

## No Mac (Windows): the app built by CI

This is the main path when you have no Mac (D-019: CI is the Mac). It is **a candidate, not tested with Amika**:
nobody has installed the CI-built app with WatchBridge on a real iPhone and Watch yet (**not measured**). Until the
checklist below passes on your devices, treat it as an experiment.

1. **Get the app.** On GitHub: the repo > Actions > **IPA** > the newest green run (it builds on every push to `main`;
   none recent, or older than 7 days: **Run workflow**, optionally with your own bundle prefix, e.g. `com.amika4821`,
   or set it once as the repository variable `AMIKA_BUNDLE_PREFIX` under Settings > Secrets and variables > Actions >
   Variables). The artifact is public and shows the prefix in its bundle IDs: pick one that is **not your real name**.
   Under Artifacts, download **Amika-unsigned-ipa** (GitHub asks you to be signed in) and unzip it:
   `Amika-unsigned.ipa`. It is unsigned: it holds the iPhone app with the Watch app, the widgets and the complication
   inside, and the run's log lists every file in it and checks them (`.github/scripts/check_ipa.py`).
   **It is public:** on a public repo anyone can download that artifact. It holds only this open-source app as built
   from the repo: no API key, no Apple team ID, no signing identity, no private art (D-009).
2. **Amika's own art:** CI-built apps never contain it (it is private, D-009). Put the art tools' output in the
   Bridge's `ART_PACK_DIR` (default `art/out/alive`): the iPhone downloads it from the Bridge and passes the Watch its
   part; see docs/ALIVE.md, ["Art from your PC"](ALIVE.md#art-from-your-pc) (that work is on its way from the alive
   session; **not measured** on a device). Without it, or until it lands, **the CI-built app shows the drawn face**.
3. **Sign and install with WatchBridge** (<https://github.com/AdminZachary/WatchBridge>, MIT, v0.1.8): it signs an
   iPhone app *with* its Watch app from Windows with a free Apple ID and installs it over USB. Its README has the steps.
   **Use a separate Apple ID made only for sideloading, not your main one.** WatchBridge asks for that Apple ID's
   password, and it is a third-party tool, not signed (Windows SmartScreen warns about it): whatever you type there,
   assume the tool could keep. A spare Apple ID costs nothing and holds nothing of yours. Its free signing lasts 7 days
   and allows 3 sideloaded apps at once.
4. **Re-sign every 7 days** from Windows the same way (a day early is safest): "Re-signing every 7 days" below.
5. Then the Bridge and pairing: steps 1-6 and 9-10 of "The path, in steps".

The one-hour test, on your own iPhone and Watch; until every box is ticked, WatchBridge stays "candidate":

- [ ] Use an `.ipa` built with **your own** `AMIKA_BUNDLE_PREFIX` (step 1). Never re-publish a signed `.ipa` or
      upload it anywhere.
- [ ] Windows SmartScreen warns about WatchBridge (it is not signed): note it; continue only with the release you
      checked on GitHub.
- [ ] It signs with the separate free Apple ID (note whether it wants the password or an app-specific password).
- [ ] The nested Watch app and widget extension are signed too: the Watch app appears in the iPhone's Watch app >
      Available Apps > Amika, installs, and launches on the Watch.
- [ ] The complication shows up on a watch face.
- [ ] The App Group is shared: Amika's pet/mood on the complication matches the iPhone app after a sync.
- [ ] The expiry is 7 days (Settings > General > VPN & Device Management), and a re-sign a day later keeps your
      settings and the Bridge key (same bundle IDs).
- [ ] One Watch only: it is tested with one paired Watch.

If every box is ticked, the Windows path works; tell us so it can move out of "candidate". If one fails, the Mac
path ("Re-signing every 7 days") is the fallback, with a borrowed or rented Mac.

## The path, in steps

1. **OpenAmika** on the PC, installed and running as its own instructions say. Amika works without it too (canned
   replies, `OPENAMIKA_MODE=mock`), so you can do the rest first.
2. **Ollama** (free, optional, <https://ollama.com>) for sorting your mail. The installer only checks it and prints
   the `ollama pull` command; it never downloads a model by itself. Only free local models (no cloud models).
   One optional model can be fetched on request, on a Mac or Linux: `./install.sh --guard` downloads the crisis
   guard model (5.1 GB, SHA-256 checked) into Ollama. The crisis card works without it, from a list of explicit
   phrases; the model also catches indirect lines, and can be too slow to help on a laptop without much memory
   (docs/CRISIS.md, "Will it fit on a Mac laptop?").
3. **Nothing to install for Python.** The installer downloads uv (<https://github.com/astral-sh/uv>, one pinned
   release, its SHA-256 checked, into `amika-watch-bridge/.tools/`), and uv installs its own Python (the version in
   `.python-version`, 3.12 or newer) without touching any Python you already have. You need `git` and an internet
   connection for the first run.
4. **Get the code:** `git clone https://github.com/Nubi305/Amika-Watch.git`, then open the `amika-watch-bridge` folder.
5. **Install the Bridge:**
   - Windows (PowerShell in that folder): `powershell -ExecutionPolicy Bypass -File .\install.ps1`
   - Mac: `./install.sh`

   It gets uv, lets uv build `.venv` exactly as `uv.lock` says (every package checked against its hash), writes
   `.env` with a fresh random key (only you
   can read it), checks the port, sets the Bridge to start when you log in, starts it, and reports what it found:
   each of OpenAmika's services (brain :5202, speech :53000, voice :8002, vision :8014) and Ollama as
   `ok`, `missing` or `not checked`.
6. **Firewall.** Windows: the installer asks before it adds a rule, and the rule is for **Private** networks only
   (never Public). Say yes in an Administrator PowerShell, or run the command it prints there later. Your home Wi-Fi
   must be a Private network in Windows. Mac: the installer prints the one manual step (System Settings > Network >
   Firewall > Options > add the Python it names > Allow incoming connections). Never forward the port on your router.
   Away from home: Tailscale (optional, next to "Upkeep" below), never a router port.
7. **No Mac:** skip steps 7 and 8; "No Mac (Windows)" above puts the apps on the iPhone and Watch. **With a Mac:**
   build the apps once: `docs/BUILD_ON_MAC.md` (Xcode, `xcodegen`), or straight to step 8.
8. **With a Mac: put the apps on the iPhone and Watch** (free Apple ID, lasts 7 days): from the repo folder, with the
   iPhone connected and unlocked:

   ```bash
   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.yourname ./resideload.sh
   ```

   Team ID: Xcode > Settings > Accounts > your Apple ID. Pick any prefix that is yours and keep it every week. It
   prints when the app expires. The first time, the iPhone asks you to trust the developer: Settings > General >
   VPN & Device Management > your Apple ID > Trust. The Watch app installs from the iPhone (if not: Watch app on the
   iPhone > Available Apps > Amika > Install).
9. **Pair the iPhone with the Bridge.** At its end the installer prints a QR code (or, on a Bridge without QR pairing,
   the address and key). On the iPhone: Amika > Settings > Pair Bridge, scan it. A new code any time:
   <http://localhost:8000/pair> in a browser on the PC, or `.venv/bin/python main.py --pair`.
10. **Amika for real:** in `.env`, `OPENAMIKA_MODE=live` once OpenAmika runs; mail: README "Messages"; vision:
    README "Vision for Look". The Bridge re-reads keys by itself; for other settings restart it (step "Stop").

**Every 7 days:** sign and install again (Windows: WatchBridge; Mac: `./resideload.sh`), a day early is safest.
Settings and the Bridge key stay.

## Upkeep

| What | Windows | Mac |
|---|---|---|
| Update the Bridge (backup first, `git pull`, `uv sync --locked`, restart) | `.\install.ps1 -Upgrade` | `./install.sh --upgrade` |
| Check the install (a second run changes nothing) | `.\install.ps1` | `./install.sh` |
| Back up `.env` + `bridge.db` | `backup.bat` | `./backup.sh` |
| Stop until next login | close the minimized "Amika Bridge" window | `launchctl unload ~/Library/LaunchAgents/com.amika.bridge.plist` |
| Remove autostart and firewall rule, keep data | `.\uninstall.ps1` | `./uninstall.sh` |
| Remove that and `.env`, `bridge.db`, `.venv`, `.tools`, `logs` | `.\uninstall.ps1 -Purge` | `./uninstall.sh --purge` |

Backups (`~/AmikaBackups`) are never deleted by the uninstallers. uv's own Python and its download cache stay too
(other uv projects may use them; `uv python dir` and `uv cache dir` show where). With `TAILSCALE_URL` set, the
uninstallers print `tailscale serve --https=443 off` rather than run it: Tailscale keeps forwarding to the old port
until you do. Options: `-Yes` / `--yes` (no questions; on Windows
the firewall is then left alone unless `-Firewall yes`), `-NoAutostart` / `--no-autostart`, `-NoStart` /
`--no-start`, `-SkipChecks` / `--skip-checks`. On Linux, install.sh writes a systemd user unit
(`amika-bridge.service`) instead of the launchd agent.

**Windows service instead of the Startup shortcut** (starts at boot, before login, and restarts by itself):
`.\install.ps1 -Service` in an Administrator PowerShell. It downloads WinSW 2.14.2 (`WinSW.NET462.exe`, MIT, pinned by
its SHA-256) to `.tools\AmikaBridgeService.exe` and installs the service `AmikaBridge` **under your own Windows
account, not LocalSystem**, so it reads the same `.env`, uv's Python and `%APPDATA%` as you. It asks for your Windows
password once (for a Microsoft account: that account's password, not the PIN); Windows keeps it, and it is removed from
`AmikaBridgeService.xml` right after the install. Without a prompt (scripts): `$env:AMIKA_SERVICE_PASSWORD` and
`-ServiceUser PC\name`. An empty password is refused (Windows would otherwise run the service as the system
account), and after the install the installer reads back the account Windows stored and removes the service unless it
is yours. The Startup shortcut is removed and its Bridge stopped, so only one Bridge runs. After a crash or a stall WinSW
restarts it after 10 s, 30 s, then every 60 s (the count resets after an hour); its own log is
`amika-watch-bridge\logs\AmikaBridgeService.*.log`. WinSW restarts on every exit code, also on 2 (a broken `.env`
or a taken port), so such a problem repeats every 60 s until it is fixed: look in `bridge.log` when the iPhone never
reaches the Bridge. `.\uninstall.ps1` (Administrator) removes it, and also an
older NSSM service from before.

**Stall watchdog.** Every supervisor above restarts a Bridge that exits, but not one that hangs. The Bridge watches its
own event loop: when it has not run for `WATCHDOG_STALL_S` seconds (default 60, `0` turns it off) it logs
`watchdog_stall` and exits with code 3, and start-bridge.bat (retries every code but 2, five times), launchd
(`KeepAlive`), systemd (`Restart=on-failure`) or WinSW (`onfailure`) starts a fresh one.

## Away from home: Tailscale (optional)

At home the iPhone talks to the Bridge over your Wi-Fi. To reach it from anywhere else, Amika uses Tailscale (D-34):
a private network between your own devices, never open to the internet. The installer **never installs Tailscale**
and never makes an account for you.

1. Make a free Tailscale account yourself at <https://tailscale.com> (the free Personal plan; sign in with Google,
   Microsoft, Apple or GitHub). Tailscale, not Amika, holds that account.
2. Install Tailscale on the PC (or Mac) that runs the Bridge and on the iPhone, and sign in to the **same** account
   on both. Turn on MagicDNS and HTTPS Certificates once: <https://login.tailscale.com/admin/dns>.
3. Run the installer again with the Tailscale step: `.\install.ps1 -Tailscale` (Windows) or `./install.sh --tailscale`.
   It runs `tailscale serve --bg 8000` (your `BRIDGE_PORT`) and writes `TAILSCALE_URL=https://<pc>.<tailnet>.ts.net`
   into `.env` (an existing value is kept), then restarts the Bridge if it was running.
4. Pair again (step 9): the QR now offers the LAN address first and the tailnet address after it. The iPhone tries
   them in that order.

Why `tailscale serve` and not `tailscale cert`: the iPhone talks plain HTTP only to LAN addresses (spec 16.13), so the
tailnet address must be HTTPS. The Bridge has no TLS of its own (`uvicorn.run` without certificates in main.py).
`tailscale cert` would add a certificate and key for the Bridge to load, which you would renew and restart by hand
(they are Let's Encrypt certificates, which expire after 90 days). `tailscale serve` handles HTTPS inside Tailscale,
renews its certificate itself, and passes requests to `http://127.0.0.1:8000`. It also tells the Bridge who is asking:
it sets `X-Forwarded-For` to the caller's tailnet address (Tailscale's source: `ipn/ipnlocal/serve.go`), which the
Bridge trusts only from 127.0.0.1, so the LAN-only guard still judges the real caller. It allows
`100.64.0.0/10` and `fd7a:115c:a1e0::/48` and refuses a public address, for example one arriving through Tailscale
Funnel. The pairing page (`/pair`) is never served through it. See it: `tailscale serve status`. Turn it off:
`tailscale serve --https=443 off`, and empty `TAILSCALE_URL` in `.env`.

**Not measured** until it runs on your machine and iPhone: the `tailscale serve` run itself, the first-time HTTPS
prompt, and the iPhone reaching the Bridge over cellular. Only the installer's logic is tested here, against a fake
`tailscale`, along with the address checks.

## Re-signing every 7 days

A free Apple ID's install lasts 7 days. **AltStore and SideStore do not work for Amika:** they cannot install an
Apple Watch app (altstoreio/AltStore#229), so the Watch half would be missing. Use one of these:

**Mac: `resideload.sh` every 6 days by itself.** Once, from the repo folder:

```bash
AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.yourname ./resideload.sh --install-agent
```

It writes `~/Library/LaunchAgents/com.amika.resideload.plist` (only you can read it: your team ID and prefix live
there, never in git) and launchd runs `./resideload.sh` every 6 days while you are logged in on the Mac. The iPhone
must be reachable then: same Wi-Fi, "Connect via network" ticked in Xcode > Window > Devices, unlocked. A Mac that is
asleep runs it when it wakes. Its output goes to `~/Library/Logs/AmikaResideload/resideload.log`, with the new expiry
date; look there after the first run (**not measured**: launchd firing after 6 days on a real Mac). Stop it:
`./resideload.sh --remove-agent`.

**Windows:** WatchBridge, as in "No Mac (Windows)" at the top, every 7 days (a day early is safest): sign the same
`.ipa` again (download a fresh one if the artifact has expired: Run workflow) and install it over the old one; your
settings and the Bridge key stay because the bundle IDs stay the same.

With a Mac, you can also make a signed `.ipa` yourself (not run here: **not measured**):

```bash
xcodegen
xcodebuild archive -project AmikaWatch.xcodeproj -scheme AmikaPhone -archivePath build/Amika.xcarchive \
  -allowProvisioningUpdates DEVELOPMENT_TEAM=$AMIKA_TEAM_ID AMIKA_BUNDLE_PREFIX=$AMIKA_BUNDLE_PREFIX
cat > build/ExportOptions.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>method</key><string>debugging</string></dict></plist>
EOF
xcodebuild -exportArchive -archivePath build/Amika.xcarchive -exportPath build/ipa \
  -exportOptionsPlist build/ExportOptions.plist -allowProvisioningUpdates
```

(`debugging` is Xcode 15.3+'s name for the old `development` method.) A paid Apple Developer account ($99/year)
makes an install last a year instead.

## When something fails

Every message the scripts print starts with `PROBLEM` and says what to do; here they are with more detail.

**install.sh / install.ps1**

| Message | Fix |
|---|---|
| `Could not download uv from github.com` / `Could not download WinSW from github.com` | No internet, or a proxy blocks github.com. Run the installer again once online. |
| `The downloaded uv does not match its pinned SHA-256` / `The downloaded WinSW does not match its pinned SHA-256` | The file is not the release the installer was written for (a broken download, a proxy rewriting it, or tampering). Nothing was installed or run. Try again later; if it repeats, report it with the hash it printed. |
| `The uv archive had no uv program in it` | Same as a hash mismatch that slipped by: delete `.tools` and run the installer again. |
| `No uv build for this system` | uv publishes builds for Windows (x64, ARM64), macOS (Apple silicon, Intel) and Linux (x64, ARM64). Elsewhere, install uv 0.13.10 yourself and point the installer at it: `AMIKA_UV=/path/to/uv ./install.sh` (Windows: `$env:AMIKA_UV='C:\...\uv.exe'`). |
| `uv sync failed` | Usually no internet (uv downloads Python and the packages the first time). If it says the lockfile needs updating, `pyproject.toml` and `uv.lock` disagree in your clone: `git status`, `git checkout -- pyproject.toml uv.lock`, run again. |
| `uv sync finished but there is no .venv` | Delete the `.venv` folder (an old one made by `python -m venv`) and run the installer again. |
| `Could not write .env` / `No .env.example in ...` | Run the script from inside `amika-watch-bridge` of a full clone; check you can write to that folder. |
| `Port 8000 in use by X, change BRIDGE_PORT in .env` | Stop X, or put another port in `.env` (`BRIDGE_PORT=8010`) and the same port in the iPhone's Settings, then run the installer again. |
| `The Bridge did not answer on /health.` | Its own message says why: Windows, the minimized "Amika Bridge" window (or `%APPDATA%\AmikaBridge\logs\bridge.log`); Mac, `~/Library/Logs/AmikaBridge/launchd.log`; Linux, `journalctl --user -u amika-bridge`. A bad `.env` lists every problem at once. |
| `The backup failed, so nothing was updated.` | `--upgrade` / `-Upgrade` backs up before `git pull`. Fix what backup.sh / backup.bat said (disk full, `BACKUP_DIR` not writable), then upgrade again. |
| `git pull failed` | Local changes in the clone (`git status`; keep `.env`, it is not tracked) or no network. Nothing else was changed. |
| `Tailscale was not set up` | Only with `--tailscale` / `-Tailscale`; the lines above it say why. **not connected (NeedsLogin / Stopped)**: open Tailscale, sign in, turn it on. **no MagicDNS name**: turn on MagicDNS at login.tailscale.com/admin/dns. **tailscale serve failed**: on Linux, `sudo tailscale set --operator=$USER` once; elsewhere follow the link it printed to turn on HTTPS. **BRIDGE_HOST is ...**: set `BRIDGE_HOST=0.0.0.0` (serve connects to 127.0.0.1). The Bridge still works at home meanwhile. |
| `not set  Tailscale is not installed` | Not a problem: Tailscale is optional. "Away from home" above says how to add it. |
| `The folder path contains a pipe or an ampersand character` | Mac/Linux only: move the clone to a folder whose path has neither. |
| `A Windows service needs an Administrator prompt` | Only with `-Service`: open PowerShell with "Run as administrator", or drop `-Service` for the Startup shortcut. |
| `An older AmikaBridge service (NSSM) is installed` | Run `.\uninstall.ps1` in the Administrator prompt (it removes the NSSM service), then `.\install.ps1 -Service`. |
| `The service runs as your Windows account and needs its password` | `-Service -Yes` cannot ask: drop `-Yes`, or set `$env:AMIKA_SERVICE_PASSWORD` for that one run. |
| `No password given, so no service was installed` | You closed the password box. Run again and type your Windows password, or use the Startup shortcut (no `-Service`). |
| `The password was empty` / `No password for the service account` | Windows cannot run a service as an account without a password, and without one the service would run as the system account, which the installer refuses. Give your Windows account a password (Settings > Accounts > Sign-in options), or use the Startup shortcut (no `-Service`). |
| `The AmikaBridge service runs as ..., a Windows system account` / `-ServiceUser ... is a Windows system account` | The service must run as your own account, never LocalSystem, LocalService or NetworkService. Run `.\uninstall.ps1` in the Administrator prompt, then `.\install.ps1 -Service` again. |
| `The AmikaBridge service runs as ..., not ...` | It was installed for another account. Pass that account with `-ServiceUser`, or run `.\uninstall.ps1` and then `.\install.ps1 -Service` as yourself. |
| `The service was installed as '...', not ...` | Windows stored a different account than asked for, so the installer removed the service again. Check the `-ServiceUser` spelling (`PC\name`), then run again. |
| `WinSW could not install the service` | Usually a wrong password (a Microsoft account wants its account password, not the PIN). Nothing else changed; run again. |
| `not set  adding a firewall rule needs an Administrator prompt` | Run the two `New-NetFirewallRule` lines it printed in an Administrator PowerShell. |
| `not set  no systemd user session here` | Linux without systemd: start it yourself (`.venv/bin/python main.py`); the installer started it this time. |
| Windows: "running scripts is disabled on this system" | Use `powershell -ExecutionPolicy Bypass -File .\install.ps1` (applies to that one run only). |
| `missing  OpenAmika ...: nothing answers at http://127.0.0.1:5202` | OpenAmika (or that one service) is not running on this PC. With `OPENAMIKA_MODE=mock` Amika still answers with canned replies; start OpenAmika and set `OPENAMIKA_MODE=live`. If OpenAmika uses other ports, set `OPENAMIKA_BRAIN_URL` etc. in `.env`. |
| `missing  Ollama: Ollama is not installed` / `not answering` / `... is not pulled` | Install Ollama, start it (`ollama serve`), and run the `ollama pull` it printed. Without it the digest still works; every thread stays NEEDS REPLY. |
| `... is an Ollama cloud model; only free local models are allowed` | Set `OLLAMA_MODEL` to a local model (e.g. `qwen2.5:3b`) and pull it. |
| iPhone cannot reach the Bridge although `/health` is fine on the PC | Firewall (step 6), same Wi-Fi, no VPN on the phone: README "Finding the Bridge" has the whole list. |

**resideload.sh**

| Message | Fix |
|---|---|
| `This needs a Mac with Xcode` | Run it on the Mac. The apps cannot be built on Windows or Linux. |
| `Xcode is missing.` | Install Xcode from the App Store, open it once (it installs its components), then `sudo xcode-select -s /Applications/Xcode.app`. |
| `xcodegen is missing` | `brew install xcodegen` |
| `No team: set AMIKA_TEAM_ID` / `AMIKA_TEAM_ID must be 10 capital letters or digits` | Xcode > Settings > Accounts > your Apple ID: the Team ID (10 characters, not your email). Put `export AMIKA_TEAM_ID=...` in `~/.zshrc` so you don't retype it; never commit it. |
| `Set AMIKA_BUNDLE_PREFIX to a prefix of your own` / `AMIKA_BUNDLE_PREFIX must look like com.yourname` | A prefix of your own, e.g. `com.yourname123`, the same every week (a new one makes a second app). |
| `No iPhone found.` | Cable in, iPhone unlocked, tap Trust, Developer Mode on (Settings > Privacy & Security > Developer Mode, then restart the iPhone). |
| `More than one iPhone is connected.` | `AMIKA_DEVICE_ID=<udid> ./resideload.sh` with the udid it listed. |
| xcodebuild: "No Account for Team" / "No profiles for ..." | Sign in to your Apple ID in Xcode > Settings > Accounts, then run again (`-allowProvisioningUpdates` makes the profile). |
| xcodebuild: "maximum App ID limit" or "3 apps" | A free Apple ID may register 10 App IDs per 7 days and have 3 sideloaded apps at once. Keep the same prefix; remove other sideloaded apps; or wait. |
| devicectl install fails, or the app will not open: "Untrusted Developer" | iPhone: Settings > General > VPN & Device Management > your Apple ID > Trust. |
| `launchctl could not load` | `--install-agent` only: `launchctl list | grep amika` and `plutil -lint ~/Library/LaunchAgents/com.amika.resideload.plist`; remove it with `--remove-agent` and install again. |
| `iPhone app expiry: could not read the profile` | The app is installed; only the date could not be read. Xcode > Window > Devices and Simulators shows it. |
