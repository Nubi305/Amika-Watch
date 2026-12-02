# Task: device-day (branch claude/v15-device-day, continues claude/v15-installer)

The user's iPhone is an iPhone 17 Pro Max on iOS 27 (he wrote "iOS 27.2.1 (24B156)", 2026-12-02; an earlier note said
26.1, F-mac-02, now replaced). His Mac is an Intel MacBook Pro that runs Xcode 26.3 at most (F-mac-01; Xcode 27
needs Apple silicon). Apple does not support running apps from Xcode 26 on iOS 27 devices; reports say installing
and launching works and debugging does not. Nothing here has been tried on a device. Make the day he installs
Amika work the first time, or fail with the next step named.

## What to do

1. Find out, with sources dated and linked in docs/INSTALL.md, what works today from Xcode 26.3 on macOS Sequoia
   to an iPhone on iOS 27.x and a Watch on watchOS 26 or 27: pairing the device, registering it with a free
   Apple ID's team, signing, `devicectl device install app`, launching without a debugger, the Watch app
   installing from the iPhone.
2. resideload.sh (the Mac's install path, docs/INSTALL.md step 8): make sure no step needs a debug session or a
   run destination Xcode may refuse; read the phone's and Watch's OS versions (devicectl) and say what to expect
   before building; on each failure print what it means and the next step. Tests with fake xcodebuild/devicectl
   output for each case, as the existing script tests do.
3. A second way that does not depend on Xcode knowing the phone's OS: the unsigned .ipa CI builds (ipa.yml) signed
   and installed on the Mac with a free Apple ID, with free tools, the Watch app included. Decide which tool by
   what its own documentation says about embedded Watch apps and iOS 27; if none can, say so plainly.
4. setup-mac.sh --check: one line for the iPhone and one for the Watch (connected or not, OS version, whether the
   first or the second way applies). Coordinate with the mac-setup session's branch (claude/v15-mac-setup): add
   lines, do not rewrite regions.
5. docs/INSTALL.md: the order to try things on the day, each with the exact message a failure shows, and the
   7-day renewal on iOS 27.
6. A device build of the lead as it is now: start ipa.yml by hand on your branch once it holds the lead, and
   report whether the archive succeeds with Xcode 26.3 and what the .ipa contains.

## Files you own

resideload.sh and its tests, docs/INSTALL.md's Mac and device sections, docs/BUILD_ON_MAC.md, ipa.yml. In
setup-mac.sh only the lines of step 4.

## How it is checked

- Script tests (amika-watch-bridge/tests/test_resideload*.py or where the existing ones live), shellcheck.
- The ipa.yml run id and its result.
- Every claim about iOS 27 carries its source and date or the words "not measured"; nothing here can be
  measured without his devices, and the report says exactly what he should try first.
