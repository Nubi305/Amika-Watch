# Task: install-week (branch claude/v15-install-week)

Nothing of Amika has run on the user's devices yet, so every acceptance criterion waits on installing: an Intel Mac
whose newest Xcode is 26.3, an iPhone 17 Pro Max on iOS 27.2.1 and its Apple Watch, with a free Apple ID (apps
re-signed every 7 days). The gap audit of 2026-12-03 found these faults in `resideload.sh` (lines at 8e3c015e):

- :158 keeps only iPhones whose devicectl `pairingState` is `paired`. An Xcode that cannot serve an iOS version
  reports the phone as `unsupported`, so the script says "No iPhone found" (:180), even for `--way-1b`, which does
  not need devicectl to install.
- :308 looks only for a `pymobiledevice3` command on PATH; the documented `pip install --user` puts it in
  `~/Library/Python/3.x/bin`, which is not on PATH. `python3 -m pymobiledevice3` would work.
- `xcrun devicectl manage ddis update` (the developer disk image step a new iOS needs) is never tried or suggested.
- Only way 1b checks that the signing profile lists the Watch; nothing registers the Watch for the profile, and the
  steps never turn on Developer Mode on the Watch.
- The renewal agent uses `StartInterval` 518400 with `RunAtLoad` false (:125-126): the firing is missed while the
  Mac sleeps and the count restarts at each login, so day 7 can pass with no re-sign. Its PATH lacks xcodegen, so
  after a `git pull` it can build a stale project.

## What to build

1. Find and install: an `unsupported` iPhone still gets way 1b; the installer is found as a module when the command
   is not on PATH; `--check` names the ddis update step before way 1b when the Xcode cannot serve the iOS.
2. The Watch: a one-time step registers the Watch for signing (`xcodebuild -scheme AmikaWatch -destination
   id=<watch udid> -allowProvisioningDeviceRegistration`), way 1 also checks that the profile lists the Watch, and
   the docs walk through Watch Developer Mode.
3. Renewal that survives a sleeping Mac: a daily `StartCalendarInterval` with `RunAtLoad` true, `--auto-way` doing
   nothing while the profile has more than 48 h left and reinstalling below that, and a PATH that includes xcodegen
   and the installer's folder.
4. docs/INSTALL.md says exactly this, in order, for this Mac, iPhone and Watch.

## How it is checked (the judge)

- At least 7 new cases in `amika-watch-bridge/tests/test_install_resideload.py` (fake devicectl, xcodebuild and
  pymobiledevice3), one per point above: (a) `unsupported` + `--way-1b` installs to its UDID; (b) module importable,
  no command on PATH → `python3 -m pymobiledevice3 apps install --udid <udid> build/Amika.ipa`; (c) `--check` prints
  the ddis step before way 1b; (d) way 1 with a profile lacking the Watch's UDID exits 1 with "does not list this
  Watch"; (e) the registration run's exact command; (f) the plist (daily calendar interval, RunAtLoad true, PATH);
  (g) `--auto-way` above and below 48 h.
- shellcheck clean, `check_all.sh` green before every push.
- Whether iOS 27.2.1 accepts any of these routes: not measured until the user's device session. Say so.

## Files you own

`resideload.sh`, `tools/device_ready.py`, docs/INSTALL.md (the install and renewal sections),
`amika-watch-bridge/tests/test_install_resideload.py`, `test_device_ready.py`. Not `setup-mac.sh` (other workers
edit it this wave). No macOS CI is needed.
