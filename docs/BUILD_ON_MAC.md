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

## 4. Amika on the Mac (the desk companion)

This is the app that lives on your Mac itself: a small Amika on the desk, a full window and a menu bar icon
(docs/MAC_APP.md). You need a Mac with macOS Sequoia 15.6 or later and Xcode 26.3 or later (D-61). You have never used Xcode? Follow each line.

1. **Install Xcode** from the App Store (it is free; about 15 GB). Open it once and let it finish "Installing
   components". Then in Terminal (Spotlight > "Terminal"): `xcode-select -p` should print a path ending in
   `Xcode.app/Contents/Developer`.
2. **Install XcodeGen** (it writes the Xcode project): `brew install xcodegen`. No Homebrew yet? Install it first
   from <https://brew.sh> (one line to paste into Terminal).
3. **Get the code and make the project:**
   ```bash
   git clone https://github.com/Nubi305/Amika-Watch && cd Amika-Watch
   git checkout claude/v15-desktop        # until the lead merges it; then use the lead branch
   xcodegen                               # writes AmikaWatch.xcodeproj
   open AmikaWatch.xcodeproj
   ```
4. **Tell Xcode who you are (once):** Xcode > Settings > Accounts > "+" > Apple Account, sign in with your Apple ID
   (free is enough for a Mac app that only runs on your own Mac). Then create the file `Config/Local.xcconfig` with
   two lines (git ignores it): `AMIKA_BUNDLE_PREFIX = com.<yourname>` and `DEVELOPMENT_TEAM = <your team ID>` (the
   10 characters shown in Settings > Accounts > your name > Team ID). Run `xcodegen` again after creating it.
5. **Run it:** at the top of the Xcode window, click the scheme name (next to the Play button), choose **AmikaMac**,
   make sure the destination says **My Mac**, and press Play (or Cmd+R). The first build takes a few minutes.
   No Apple ID at hand? This also works, signed "to run locally":
   `xcodebuild build -scheme AmikaMac -destination platform=macOS -derivedDataPath build/dd CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=`,
   then `open build/dd/Build/Products/Debug/Amika.app`.
6. **Start the Bridge on the same Mac** (docs/INSTALL.md; by hand: in the `amika-watch-bridge` folder,
   `.venv/bin/python main.py`). In Amika's window press **Pair with the Bridge on this Mac**. Expected: "Paired.
   The key is in this Mac's Keychain." You never see or type the key.
7. **Keep it:** drag `Amika.app` from `build/dd/Build/Products/Debug` (or Xcode > Product > Show Build Folder in
   Finder) into Applications, open it from there, and turn on Settings > "Open Amika when I log in" if you want.

What to try, and what to tell me (none of this has been tried on a real Mac yet; the app compiles with Xcode 26.3 on
GitHub's Mac runner, its UI tests have not finished yet):

- Hold **Control+Space**, say something, let go. macOS asks for the microphone the first time. Expected: "Listening…",
  "Thinking…", then her voice and her words, with her mouth moving. If macOS switches the keyboard language instead,
  Control+Space is taken by "Select the previous input source" (System Settings > Keyboard > Keyboard Shortcuts >
  Input Sources): turn that off, or choose another hotkey in Amika's Settings.
- Speak while she is talking: she should stop and listen.
- Drag her around, quit and reopen: she should be where you left her. Make another app full screen: she should not
  be on top of it.
- Close every Amika window (take her off the desk) and wait for the top of the hour: a notification with her line.
- Unplug nothing, break nothing: but if the Bridge is stopped, Status should say "Bridge offline" with the line to
  start it.

To run its tests yourself: `xcodebuild test -scheme AmikaMac -destination platform=macOS` (the first run asks to
let Xcode control your Mac; the tests click through the app with a pretend Bridge and touch none of your data).
