# Task: easy-install (phone-ship, branch claude/v15-phone-ship)

The user's words (2026-12-05): "make it very easy for to install once everything is complete. I want to easily install
this in my phone so it connects it, gets it completed, and easy connection to my Apple Watch. maybe my Mac as well"

Your half is getting the app onto the iPhone and Watch from the Mac. Today that is nine steps in docs/INSTALL.md
("Free Apple ID with your Mac: WatchBridge", D-402), several of them finding and downloading things by hand. Make it
one pasted line plus only what Apple and WatchBridge themselves require (sign in, Developer Mode, Trust), and the same
line every 7 days. (The other half, the guided setup inside the app, is `docs/briefs/easy-setup.md`.)

## What to build

1. **`install-amika.sh` at the repo root.** Written for the Mac's own `/bin/bash` 3.2, run from a clone or as
   `bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/<branch>/install-amika.sh)`. Every step
   is safe to run again and prints one plain line. It refuses `sudo`. `--check` prints the state and changes nothing.
   - **Looks at the Mac:** macOS version, Intel or Apple silicon, and picks WatchBridge's file for it.
   - **WatchBridge:** if it is not in /Applications, say what it is in two lines (a third-party tool, MIT, the pinned
     version, not notarized by Apple; this script checks its SHA-256) and ask once. Then download the pinned release
     file, check it against the SHA-256 pinned in the script, mount, copy, unmount. A mismatch stops and leaves
     nothing behind. No quarantine attribute is removed from anything the user downloaded themselves.
   - **The app:** the newest green IPA run. In this order: `--ipa <file>`; `gh` when it is installed and signed in;
     the public download when the repository publishes one (item 3); else open the run's page in the browser and wait
     for `Amika-unsigned-ipa.zip` in ~/Downloads, then unzip it. Always check the .ipa's structure (the iPhone app,
     `Watch/*.app`, the extensions); check its SHA-256 whenever one is published beside it.
   - **The devices it can see:** whether an iPhone is on USB; if not, one line saying to plug it in and tap Trust.
   - **Hands over:** opens WatchBridge, shows the .ipa in Finder, and prints the actions left as at most four short
     lines (sign in with the spare Apple ID; choose the file; on the iPhone, Trust; open Amika, it walks you through
     the rest). If WatchBridge at the pinned tag has a command-line or URL way to load the .ipa, use it and say what
     you read. The Apple ID and its password never pass through this script: they are typed into WatchBridge.
   - **`--remind`:** a LaunchAgent (as `resideload.sh` does it: daily, and at login) that, once the last install is
     five days old, shows a notification and opens WatchBridge, which renews when it runs. The script records only the
     install's date, under ~/Library/Application Support/Amika/. `--no-remind` removes the agent.
   - **`--mac-brain`:** the optional bigger brain. After the install it runs `./setup-mac.sh` (cloning the repo if
     there is none) and ends on the pairing code. Off unless asked; the script's last line says how to ask.
2. **Tests** (Linux, fake tools on PATH, as amika-watch-bridge/tests/test_install_resideload.py does):
   - a Mac with no WatchBridge gets the pinned file from a fake server; a wrong SHA-256 refuses and leaves nothing;
   - a second run changes nothing; `--check` writes nothing; `sudo` is refused;
   - each source of the .ipa, in order; an .ipa without the Watch app is rejected;
   - the reminder's plist, and its removal;
   - `shellcheck`, and no bash 4 syntax.
   On macOS: the script's `--check` and a dry run against a fake server in a CI job (the `install-macos` job, or a
   `workflow_dispatch` one). The lead dispatches it.
3. **ipa.yml: a public download, off by default.** A step that puts `Amika-unsigned.ipa` and its `.sha256` on one
   rolling prerelease, only when the repository variable `AMIKA_PUBLISH_IPA` is `1`. It is the user's decision (the
   lead asks them): until then the step does nothing, and a test shows it is inert, as test_testflight_workflow.py
   does for TestFlight.
4. **`docs/QUICKSTART.md`, one page:** the pasted line; what to do in WatchBridge; what to do on the iPhone; the
   weekly reminder; adding the Mac as her bigger brain. Then "Easiest of all": with a paid Apple Developer account
   the app comes from TestFlight with a tap on the phone and no Mac (INSTALL.md "Way 3"), and exactly what the user
   would hand over that day. INSTALL.md's WatchBridge section and the README's top link to it. Keep every "not
   measured on iOS 27" and the one-hour checklist.
5. **TestFlight, made ready (no account exists; nothing runs).** Read testflight.yml against the project as it is
   now (the bundle prefix variable, the Watch app, widgets, complication, the App Group): list what would fail on its
   first real run, fix what can be fixed without an account, and write the ten-minute checklist for the day the
   account exists. Its inert test stays green.

## The judge

- The tests in 2, `shellcheck`, `check_all.sh` exit 0 on a clean build.
- The macOS CI job green (run id in your report).
- The manual steps, counted and listed, before (INSTALL.md's nine) and after.
- **Not measured, and say so:** the script on the user's real Mac, WatchBridge's own behaviour, anything on the
  iPhone or Watch.

## Files

- Yours: install-amika.sh, its tests, ipa.yml and its tests, docs/QUICKSTART.md, docs/INSTALL.md's WatchBridge and
  re-signing sections, the README's top, testflight.yml and its test.
- The lead's: `.github/workflows/compile.yml`, `.github/scripts/check_guards.py`.
- easy-setup (a new session; the lead will send you its id) owns the app's first run and reuses your
  ModelDownloadViews and ModelFetch without restructuring them. Tell it before you change either.

## How you work

- The branch in the pasted line is `claude/epic-brown-wgr4lg` until `main` moves; keep it in one constant that a
  test checks against the doc, so the lead can flip it.
- The script stores no secret, prints none, sends nothing anywhere, and downloads only pinned GitHub release files
  and this repository.
- Never the user's name, Apple ID, serial number or country in any file, test, note, log or message. Made-up text only.
- Claim only what you checked (R-002). No model ids in repo files.
- Merge origin/claude/epic-brown-wgr4lg first (it has moved a long way since your last round); delete the
  non-AmikaCore build folders after the merge (F-build-103). `[skip ci]` on every push.
- Record decisions and findings with `node .context-librarian/cli.mjs save`.
- Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA) with send_message: the head commit, each bar with its number,
  what is not measured.
