---
title: Install
type: findings
---
# Install

## F-install-1600 WatchBridge 0.1.8 takes no file on its command line and has no URL scheme; its release files are pinned by our own downl
Read at tag v0.1.8 (src-tauri/tauri.conf.json, Cargo.toml, src/main.rs, src/lib.rs): plugins opener, store, process, updater, dialog; no deep-link, no file associations, main.rs reads no arguments. install-amika.sh therefore opens WatchBridge, reveals the .ipa in Finder and copies its path for Cmd-Shift-G. The release publishes no SHA256SUMS: pins are trust-on-first-download, 2026-12-06: x86_64 dmg 14,177,008 B 9b9701b04c259e74c0acbfc5218a10641abb3b5ec2ed57af1fa578db41fb71a6; arm64 dmg 13,127,308 B b54776a962fa5fba7afa28ea59a35c8333463600eb1e94a131ccd0d70e301eec. Its UI (src/locales/en.json) names renewal 'Install & auto-renew' (over Wi-Fi, app kept running); its start-at-login label reads 'Start WatchBridge in the tray when I sign in to Windows', so a Mac start-at-login switch is not confirmed.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-install-1601 The apps have no asset catalog and no app icon: TestFlight's first upload would be refused
Read 2026-12-06: no *.xcassets anywhere in AmikaPhone or AmikaWatch, no AppIcon or CFBundleIconName. App Store Connect refuses an upload without the app icon. .github/scripts/testflight_preflight.py names it (and the missing ITSAppUsesNonExemptEncryption, a manual answer per build) as testflight.yml's first upload step, before the archive. The fix is in the app targets (owned by the lead): a made-up icon, never her likeness.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-install-04 install-amika.sh and WatchBridge's pinned files checked on a real macOS runner: both green (run 47597902918)
Pin job: WatchBridge-0.1.8-x86_64.dmg (14,177,008 bytes) and -arm64.dmg (13,127,308 bytes) match the SHA-256 pinned in install-amika.sh; each mounts read-only, holds WatchBridge.app with bundle id io.github.adminzachary.watchbridge and version 0.1.8 (the script's XML reading of the version works), copies and unmounts. The app is ad-hoc signed with no team and spctl says rejected: Gatekeeper would refuse a quarantined copy; a curl download carries no quarantine mark, so whether macOS asks on first open is not measured (QUICKSTART keeps Open Anyway). Installer job (added by the lead to watchbridge-pin.yml): install_amika_macos_check.sh ran --check (nothing written), a dry install against a fake server with the real hdiutil, a second run that changes nothing, the reminder agent loaded and removed, and a wrong hash refused with nothing left. Not measured: the script on the user's own Mac (Intel, older macOS), WatchBridge itself, anything on an iPhone or Watch. Open for phone-ship round 2: Safari unzips the browser download (the script waits for a zip that is gone), a leftover WatchBridge.app.partial nests on the next run, /Applications not writable, --help empty from the pasted line, old builds pile up, Developer Mode missing from the four lines.
Why: WatchBridge pin run 47597902918 on 40cb9b5f, macOS 26.7.2 arm64 runner, /bin/bash 3.2.57

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
