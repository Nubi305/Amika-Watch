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

## F-install-05 Installer round 2 and the default bundle prefix checked on CI: pin run 47601668457 and IPA run 47601673607 on 4ec81a40
On the lead at 4ec81a40. WatchBridge pin run 47601668457: pin job green (both pinned files still match their size and SHA-256), installer job green on the macOS runner; its log shows round 2's lines: the standard-account refusal (This account can't add apps to .../Applications), '(test) would open' for WatchBridge and for the .ipa shown in Finder, and the browser download found under Application Support/Amika/ipa/browser. IPA run 47601673607, dispatched with no bundle_prefix input: PREFIX com.amika26698 (the new default), check_ipa 'ok (iPhone app, Watch app, extensions, nested IDs, app icons; ...)', .ipa 169.4 MB (limit 200), artifact 15967905490, publish job skipped (AMIKA_PUBLISH_IPA not set). This is the newest installable build until easy-setup and phone-turn merge. Not measured: the script on the user's Mac, WatchBridge's own behaviour, anything on the iPhone or Watch.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-install-06 The installer's round-3 lines pass on a real macOS runner (run 47610241948 on 051e78f7)
WatchBridge pin run 47610241948 on the lead 051e78f7 (macOS 26.7.2, Apple silicon): pin job and installer job green. install_amika_macos_check.sh printed 'install-amika.sh on macOS: all checks passed'. Seen in the log: the placeholder bundle ID (com.yourname.amikawatch) is refused with 'so it can't install. Use a newer build, or ask for one.'; with an empty Downloads the script waits ('Waiting for it in Downloads...') and takes Amika-unsigned-ipa.zip and Amika-unsigned.ipa when they appear; older builds are removed; the bundle ID is read with the Mac's own PlistBuddy; a WatchBridge file that is not the pinned one is refused by size and SHA-256. Not checked on any runner: a real iPhone on USB, WatchBridge's own sign-in and install, Developer Mode and Trust on the phone.
Why: R-002: what was checked on macOS and what was not

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-install-07 TestFlight readiness without an account: privacy manifests were missing; a free install's memory does not carry over
phone-ship checked Apple's upload rules offline on the built .ipa (.github/scripts/appstore_check.py and macho_scan.py, 62 tests; docs/TESTFLIGHT_RULES.md lists each rule with Apple's page). Found and fixed: no bundle had a privacy manifest; Config/Privacy/*/PrivacyInfo.xcprivacy now declare the required-reason APIs the four bundles use (UserDefaults, SystemBootTime, FileTimestamp; DiskSpace in the iPhone app), copied by project.yml. No purpose string was missing. testflight.yml has a rehearsal job that archives as for the App Store with signing off and runs every offline check; run 47630574319 on its branch is green. Needs the account and is not measured: signing, the profiles' entitlements, the app record, the upload. Apple: 99 USD a year; their own Apple Account with two-factor sign-in and legal name; Apple's only timing words are to contact them if no confirmation came within 24 hours. A paid team's install cannot upgrade a free team's install (iOS refuses across teams), so the free install is deleted and her iPhone memory with it; the phone has no export or import today (D-427 builds it). Whether a paid team can register the bundle ids a free team used is not measured; the checklist will tell the user to pick a new AMIKA_BUNDLE_PREFIX, which also lets both installs sit side by side for the move.
Why: phone-ship's report at 4cc27523, merged at e7f221ee; what the user must know before buying the developer account.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-install-08 context-librarian init is refused by the auto-mode classifier until the user confirms
The first `node /home/user/context-librarian/.context-librarian/cli.mjs init` in Amika-Watch was denied by the Claude Code auto mode classifier ('Destructive or Unwanted Actions'). The agent asked the user through AskUserQuestion, and the user chose 'Yes, run init (Recommended)'. The same command then ran with exit 0. init writes .context-librarian.json, a copy of cli.mjs, AGENTS.md, skills, and the hooks in .claude/settings.json and .mcp.json that run the CLI at session start, on each prompt, and at compaction.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L51 tool","ca86516d:L75 agent","ca86516d:L83 person","ca86516d:L90 agent","ca86516d:L94 tool"],"by":["claude-code"]} -->

## F-install-09 A workflow artifact from GitHub's run page needs a GitHub login, even on a public repo
Downloading a build from GitHub's run page needs a GitHub login even on a public repo. So the Mac install line cannot fetch the app without a login unless the app is published as a public download (D-418's public step, off until AMIKA_PUBLISH_IPA=1 is set).

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L36534 agent"],"by":["claude-code"]} -->
