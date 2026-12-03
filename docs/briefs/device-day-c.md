# Task: device-day, continued (branch claude/v15-device-day-c, continues claude/v15-device-day)

The device-day session stopped (usage limit) after its research report and one commit (ipa.yml with a named Xcode).
Read docs/briefs/device-day.md (the whole task) and that session's report as recorded in the notes (search
"Xcode 26.3 iOS 27"; finding F-mac-04). Do the rest:

1. resideload.sh and setup-mac.sh --check: the cheap checks first (xcrun devicectl list devices, device info
   ddiServices, list preferredDDI) and one plain line: "way 1 should work" or "this Xcode has no developer services
   for this iOS"; the Watch's OS version when it can be read. Tests with fake devicectl output for each case.
2. Way 1b, researched with dated sources: build and sign on the Mac (archive and export with a free team), then
   install the signed .ipa (Watch app inside) with a tool that needs no developer disk image (Apple Configurator,
   ideviceinstaller, pymobiledevice3). Whether the Watch app then installs from the iPhone, and what registers the
   Watch's identifier with a free team. Build it if the sources say it can work; say plainly if not.
3. Way 3, written as an option only: a paid Apple Developer account with TestFlight, built by CI with a newer
   Xcode; a workflow that does nothing without its secrets, with a test that it is inert.
4. docs/INSTALL.md: the order to try on the day, each failure's exact message and next step.
5. One ipa.yml run on your branch: does the archive succeed with Xcode 26.3, and what the .ipa holds.

Files: resideload.sh and tests, docs/INSTALL.md (Mac and device sections), docs/BUILD_ON_MAC.md, ipa.yml, a new
TestFlight workflow; in setup-mac.sh only the --check lines (mac-setup-c is working there too: add lines only).
Checked by: `.github/scripts/check_all.sh`, shellcheck, the ipa.yml run id. Every claim about iOS 27 has its
source and date or "not measured".
