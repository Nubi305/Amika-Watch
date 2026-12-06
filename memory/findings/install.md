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
