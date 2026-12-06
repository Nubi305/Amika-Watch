# Amika on your iPhone and Apple Watch: quick start

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh)
```

## The first time, in order

1. Make a spare Apple ID, used only for this (once).
2. Open Terminal on your Mac, paste the line above, and answer **y** once (once).
3. If macOS says it can't open WatchBridge, click Open Anyway (once; below).
4. Plug the iPhone into the Mac, tap **Trust**, and turn on Developer Mode (once; below).
5. Turn on the Watch's Developer Mode through WatchBridge (once; below).
6. In WatchBridge, sign in with the spare Apple ID, choose the app and install it (once; then it renews).
7. On the iPhone, trust your spare Apple ID (once; below).
8. Open Amika on the iPhone: it walks you through the rest (her mind, the Watch, the Mac if you want it).

**Every week: nothing, if WatchBridge keeps running** with its "Install & auto-renew" (below).

With a free Apple ID and your Mac. The long version, with every reason and the one-hour checklist, is
[INSTALL.md, "Free Apple ID with your Mac: WatchBridge"](INSTALL.md#free-apple-id-with-your-mac-watchbridge).
Nothing here has been tried on iOS 27 or watchOS 27 yet: every step is **not measured on iOS 27**.

## What the line does

It looks at your Mac (macOS 11 or newer, Intel or Apple silicon), installs **WatchBridge** if it isn't in
Applications, gets the newest build of Amika, checks the build holds the iPhone app, the Watch app, the widgets and
the complication, tells you whether the iPhone is plugged in, then opens WatchBridge and shows the app in Finder.
Running it again is safe: it only does what is missing. `--check` shows where things stand and changes nothing.

- **WatchBridge** is a third-party tool (MIT licence, version 0.1.8), not made or notarized by Apple: it is ad-hoc
  signed, with no developer identity, so macOS may ask you to allow it once (Open Anyway, below). Its author
  publishes no checksums, so the script checks the file is **the same one we read on 2026-12-06** (its SHA-256 is
  pinned in the script) and stops, leaving nothing behind, if it isn't.
- **The build:** with GitHub's `gh` tool signed in, the script downloads it itself. Without it, the script opens the
  build page in your browser (**needs your GitHub login**): click the newest green run, then `Amika-unsigned-ipa`.
  Builds are kept 30 days; when none is left, ask for a new one.
- Your Apple ID and its password never pass through the script: you type them into WatchBridge only.

**Open Anyway.** If macOS says WatchBridge can't be opened because Apple can't check it: System Settings > Privacy &
Security > scroll down > **Open Anyway** (macOS 13 and newer); on macOS 11 and 12: System Preferences > Security &
Privacy > General > **Open Anyway**. Once.

## In WatchBridge

1. **Sign in** with the spare Apple ID.
2. **Developer Mode on the iPhone:** with the iPhone on the cable and trusted, on the iPhone: Settings > Privacy &
   Security > **Developer Mode** > on; it restarts; confirm **Turn On**.
3. **Developer Mode on the Watch:** in WatchBridge, pair the Watch and request the switch; on the Watch: Settings >
   Privacy & Security > **Developer Mode** > on; it restarts; confirm; then WatchBridge's **Check again**.
4. **Choose IPA:** in the file window press **Cmd-Shift-G**, then **Cmd-V** (the script copied the file's path),
   Return, and install. WatchBridge's README says it checks the file holds the iPhone app and the Watch app, installs
   on the iPhone, then on the Watch. Its **Install & auto-renew** (over Wi-Fi, once set up over USB) keeps renewing it.

## On the iPhone

1. Settings > General > **VPN & Device Management** > your spare Apple ID > **Trust**.
2. **Open Amika on the iPhone: it walks you through the rest (her mind, the Watch, the Mac if you want it).**

## Every week

A free Apple ID's install lasts 7 days. **The easy way:** leave WatchBridge running with **Install & auto-renew**
on; its README calls this "Automatic renewal: re-signs before the 7-day expiry ... optional start at login". To have
it start with your Mac, add WatchBridge in System Settings > General > **Login Items**. Your Mac must be awake and
on the same Wi-Fi as the iPhone.

**The backstop:** `install-amika.sh --remind` adds a small reminder (daily and when you log in) that, once the last
install is 5 days old, shows a notification and opens WatchBridge. `--no-remind` removes it. It keeps only the date
of the last install, in ~/Library/Application Support/Amika.

## Her bigger brain on this Mac (optional)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh) --mac-brain
```

After the install it sets this Mac up as her bigger brain (`setup-mac.sh`, cloning the project if needed) and ends
on the pairing code to type into Amika on the iPhone. Without it, everything runs on the iPhone. When Amika is
already on the iPhone, its Setup's **Add my Mac** gives the same line ending in `--mac-brain-only`: only the Mac
part runs.

## Easiest of all: TestFlight (paid Apple Developer account)

With a paid Apple Developer account, Amika comes from **TestFlight**: a tap on the iPhone, no Mac, no weekly
renewal (INSTALL.md, "Way 3"). No such account exists yet, so none of this has run. Both apps have a plain
placeholder icon for now (one flat colour); the real art replaces `AppIcon-1024.png` in each app's
`Assets.xcassets/AppIcon.appiconset`. The TestFlight workflow's first check, `testflight_preflight.py`, stops before
any build if an icon is missing.

**The ten-minute checklist, for the day the account exists** (the account holder does 1 to 4; nothing is ever sent
in a message or put in a file):

1. In App Store Connect > Users and Access > Integrations, make an **API key with the Admin role**; download its
   `.p8` file once (Apple offers it only once) and note its **Key ID** and the **Issuer ID**.
2. In App Store Connect > Apps, **create the app record** once, with the bundle ID `<prefix>.amikawatch`. Answer
   App Store Connect's export compliance question, which only the account holder can declare: "Does Amika use
   encryption other than Apple's own (HTTPS and the system's)?" The project sets no answer in the app for you.
3. Note the paid team's **Team ID** (developer.apple.com > Membership).
4. In the repository's Settings > Secrets and variables > Actions, add the secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`,
   `ASC_KEY_P8_BASE64` (the `.p8` as base64: `base64 -i AuthKey_XXXX.p8 | pbcopy`) and `AMIKA_TEAM_ID`, and the
   variable `AMIKA_BUNDLE_PREFIX` (today's builds use `com.amika26698`).
5. Actions > **TestFlight** > Run workflow. Its first check says what is missing, if anything.
6. When App Store Connect has processed the build, add yourself as a tester; on the iPhone, install the
   **TestFlight** app and accept the invitation. The Watch app comes with it.
