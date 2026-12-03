# Build and test on your Mac

New to Terminal and Xcode, or setting up the whole thing (Bridge, her brain, her voice)? Start with docs/INSTALL.md:
`./setup-mac.sh` first, then its step 2 for the apps. This page is the developer's version: build, test, report.

The Watch and iPhone apps were written in a Linux container that has no Xcode, so **they have not been compiled
yet** (docs/DECISIONS.md D-07). `main` holds only what was tested; the app code is on branch
`claude/epic-brown-wgr4lg` until these steps pass on your Mac.

What was checked on Linux: `AmikaCore` (all the logic: 71 tests pass), the Bridge (70 tests pass), every app
source file parses, and the two view models type-check against AmikaCore under Swift 6 strict concurrency.
Not checked: the SwiftUI screens and the Apple-framework services (WatchConnectivity, AVFoundation, WatchKit).

## 1. Once

On a Mac that cannot run macOS Tahoe (such as a 15-inch 2019 MacBook Pro), update macOS Sequoia to 15.6 or later
(System Settings > General > Software Update; free), then install Xcode 26.3: Xcode 26.4 and later need macOS Tahoe
26.2 (Apple's Xcode system requirements). Xcode 26.3 builds with the iOS and watchOS 26.2 SDKs, the same as CI.
Whether Xcode 26.3 can install the apps on an iPhone or Watch that runs a newer system (26.4 or later, or 27) is not
measured. `./resideload.sh --check` says which way applies (way 1: Xcode installs; way 1b: build here, install the
.ipa with pymobiledevice3, ideviceinstaller or Apple Configurator); docs/INSTALL.md, "When Xcode refuses your iPhone
or Watch", has the order to try and each failure's message.

```bash
xcode-select -p                      # Xcode 26.3 or newer (26.3 is the newest on macOS Sequoia, D-61)
brew install xcodegen
git clone https://github.com/Nubi305/Amika-Watch && cd Amika-Watch
git checkout claude/epic-brown-wgr4lg
```

Create `Config/Local.xcconfig` (git ignores it; never put your team ID in a committed file) with two lines:
`AMIKA_BUNDLE_PREFIX = com.<you>` and `DEVELOPMENT_TEAM = <your team ID>` (Xcode > Settings > Accounts; a free Apple
ID works for 7-day sideloads). Or skip this and use `resideload.sh` with `AMIKA_TEAM_ID` and `AMIKA_BUNDLE_PREFIX` set in
your shell (docs/INSTALL.md).

## 2. Test

```bash
(cd AmikaCore && swift test)                                     # expect 506 passed (Dec 2026)
xcodegen                                                         # writes AmikaWatch.xcodeproj
xcodebuild test -scheme AmikaPhone -destination 'platform=iOS Simulator,name=iPhone 17'
xcodebuild test -scheme AmikaWatch -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)'
```

(Use simulator names from `xcrun simctl list devices`.) Send me the first error of any step that fails; I fix it
here and you run it again. When all three pass, tell me and I fast-forward `main`.

## 3. Try Talk end to end (mock Bridge)

1. On the PC (or the Mac): `cd amika-watch-bridge`, follow its README, run `python main.py`.
2. Run the iPhone app on your phone (it installs the Watch app too). Settings tab: Bridge URL
   `http://<PC-IP>:8000`, the API key from `.env`, then **Save & Test Connection** → "Connected".
3. On the Watch: Tap to Talk, say anything, tap again. Expected: "Thinking...", then a short tone (the mock's
   voice) on the **Watch speaker** and the text "Hi, it's Amika (mock Bridge). I heard: (mock transcript …)".
4. iPhone Camera tab > Look Now: a description comes back (mock text unless `VISION_PROVIDER` is set).

Anything that differs, or doesn't happen, is worth a message: it is the first time this code meets a device.
