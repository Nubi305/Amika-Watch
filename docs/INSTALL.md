# Install Amika Watch: from zero to Amika on your wrist

Three machines take part: the **PC** that runs OpenAmika (Windows + NVIDIA, spec 17.4), which also runs the
**Bridge**; a **Mac** with Xcode, which builds the apps (it can also run the Bridge instead of the PC); and your
**iPhone** with its paired **Apple Watch**. The scripts here set up the Bridge and re-sideload the apps.

What was checked: the scripts' logic is tested on Linux (`tests/test_install_*.py`: install.sh and uninstall.sh run
for real in a temp folder, resideload.sh against fake Xcode tools), and the CI jobs `install-windows` and
`install-macos` run install.ps1 / install.sh for real on GitHub's clean Windows and macOS machines (start the Bridge,
`/health` 200, 401 without the key, second run changes nothing, uninstall removes the autostart). Not measured: a
run on your own PC or Mac, a real build and install on a real iPhone with a free Apple ID, and AltStore.

## The path, in steps

1. **OpenAmika** on the PC, installed and running as its own instructions say. Amika works without it too (canned
   replies, `OPENAMIKA_MODE=mock`), so you can do the rest first.
2. **Ollama** (free, optional, <https://ollama.com>) for sorting your mail. The installer only checks it and prints
   the `ollama pull` command; it never downloads a model by itself. Only free local models (no cloud models).
3. **Python 3.11 or newer** on the machine that runs the Bridge: <https://www.python.org/downloads/> (Windows: tick
   "Add python.exe to PATH").
4. **Get the code:** `git clone https://github.com/Nubi305/Amika-Watch.git`, then open the `amika-watch-bridge` folder.
5. **Install the Bridge:**
   - Windows (PowerShell in that folder): `powershell -ExecutionPolicy Bypass -File .\install.ps1`
   - Mac: `./install.sh`

   It checks Python, makes `.venv`, installs the pinned requirements, writes `.env` with a fresh random key (only you
   can read it), checks the port, sets the Bridge to start when you log in, starts it, and reports what it found:
   each of OpenAmika's services (brain :5202, speech :53000, voice :8002, vision :8014) and Ollama as
   `ok`, `missing` or `not checked`.
6. **Firewall.** Windows: the installer asks before it adds a rule, and the rule is for **Private** networks only
   (never Public). Say yes in an Administrator PowerShell, or run the command it prints there later. Your home Wi-Fi
   must be a Private network in Windows. Mac: the installer prints the one manual step (System Settings > Network >
   Firewall > Options > add the Python it names > Allow incoming connections). Never forward the port on your router.
7. **Build the apps once** on the Mac: `docs/BUILD_ON_MAC.md` (Xcode, `xcodegen`), or straight to step 8.
8. **Put the apps on the iPhone and Watch** (free Apple ID, lasts 7 days): from the repo folder on the Mac, with the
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

**Every 7 days:** run `./resideload.sh` again (a day early is safest). Settings and the Bridge key stay.

## Upkeep

| What | Windows | Mac |
|---|---|---|
| Update the Bridge (backup first, `git pull`, reinstall requirements, restart) | `.\install.ps1 -Upgrade` | `./install.sh --upgrade` |
| Check the install (a second run changes nothing) | `.\install.ps1` | `./install.sh` |
| Back up `.env` + `bridge.db` | `backup.bat` | `./backup.sh` |
| Stop until next login | close the minimized "Amika Bridge" window | `launchctl unload ~/Library/LaunchAgents/com.amika.bridge.plist` |
| Remove autostart and firewall rule, keep data | `.\uninstall.ps1` | `./uninstall.sh` |
| Remove that and `.env`, `bridge.db`, `.venv`, `logs` | `.\uninstall.ps1 -Purge` | `./uninstall.sh --purge` |

Backups (`~/AmikaBackups`) are never deleted by the uninstallers. Options: `-Yes` / `--yes` (no questions; on Windows
the firewall is then left alone unless `-Firewall yes`), `-NoAutostart` / `--no-autostart`, `-NoStart` /
`--no-start`, `-SkipChecks` / `--skip-checks`. Windows service instead of the Startup shortcut (starts before login):
install NSSM (nssm.cc) yourself, then `.\install.ps1 -UseNssm` in an Administrator PowerShell. On Linux, install.sh
writes a systemd user unit (`amika-bridge.service`) instead of the launchd agent.

## AltStore instead of Xcode every week

AltStore (or SideStore) re-signs the app for you: install AltServer on the PC or Mac and AltStore on the iPhone
(altstore.io), then open an `.ipa` of Amika in AltStore. AltServer refreshes it every 7 days while both are on the
same Wi-Fi. It uses your free Apple ID too (same 7-day and 3-app limits). Make the `.ipa` once on the Mac (not run
here: **not measured**):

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
makes a sideload last a year instead.

## When something fails

Every message the scripts print starts with `PROBLEM` and says what to do; here they are with more detail.

**install.sh / install.ps1**

| Message | Fix |
|---|---|
| `Python 3.11 or newer is needed.` | Install Python from python.org (Windows: tick "Add python.exe to PATH"; Mac: or `brew install python@3.13`), open a new terminal, run the installer again. To pick one: `AMIKA_PYTHON=/path/to/python3.13 ./install.sh` (Windows: `$env:AMIKA_PYTHON='C:\...\python.exe'`). |
| `.venv exists but is not a working Python 3.11+ venv.` | Delete the `.venv` folder and run the installer again (it was made by an older Python or is broken). |
| `Could not create .venv.` | Linux: `sudo apt install python3-venv`. Otherwise read the lines above it. |
| `pip could not install requirements.txt` | Usually no internet or a proxy. Run the installer again once online; it picks up where it stopped. |
| `Could not write .env` / `No .env.example in ...` | Run the script from inside `amika-watch-bridge` of a full clone; check you can write to that folder. |
| `Port 8000 in use by X, change BRIDGE_PORT in .env` | Stop X, or put another port in `.env` (`BRIDGE_PORT=8010`) and the same port in the iPhone's Settings, then run the installer again. |
| `The Bridge did not answer on /health.` | Its own message says why: Windows, the minimized "Amika Bridge" window (or `%APPDATA%\AmikaBridge\logs\bridge.log`); Mac, `~/Library/Logs/AmikaBridge/launchd.log`; Linux, `journalctl --user -u amika-bridge`. A bad `.env` lists every problem at once. |
| `The backup failed, so nothing was updated.` | `--upgrade` / `-Upgrade` backs up before `git pull`. Fix what backup.sh / backup.bat said (disk full, `BACKUP_DIR` not writable), then upgrade again. |
| `git pull failed` | Local changes in the clone (`git status`; keep `.env`, it is not tracked) or no network. Nothing else was changed. |
| `The folder path contains a pipe or an ampersand character` | Mac/Linux only: move the clone to a folder whose path has neither. |
| `NSSM is not installed` / `A Windows service needs an Administrator prompt` | Only with `-UseNssm`. Install NSSM, open PowerShell with "Run as administrator", or drop `-UseNssm` for the Startup shortcut. |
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
| `iPhone app expiry: could not read the profile` | The app is installed; only the date could not be read. Xcode > Window > Devices and Simulators shows it. |
