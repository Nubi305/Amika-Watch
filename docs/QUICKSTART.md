# Amika on your iPhone and Apple Watch: quick start

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh)
```

**From nothing installed to her first reply on your Watch: 11 steps by hand, once** (10 if your Mac doesn't ask about
WatchBridge). Amika's own setup on the iPhone counts as one of them. After that, nothing each week while WatchBridge
keeps running.

You need a Mac, your iPhone and its cable, your Apple Watch, and a free Apple ID. Nothing here has been tried on
iOS 27 or watchOS 27 yet: every step is **not measured on iOS 27**.

## The steps, in order

1. Make a spare Apple ID at account.apple.com, used only for this.
2. On your Mac, open **Terminal** (press Cmd-Space, type Terminal, press Return), paste the line above (Cmd-V), press
   Return, and type **y** and Return when it asks.
3. If your Mac says it can't open WatchBridge, click **Open Anyway** ([how](#if-your-mac-wont-open-watchbridge)).
4. Plug the iPhone into the Mac, unlock it, and tap **Trust**.
5. In WatchBridge, sign in with the spare Apple ID.
6. Turn on Developer Mode on the iPhone ([how](#developer-mode)).
7. Turn on Developer Mode on the Watch, from WatchBridge ([how](#developer-mode)).
8. In WatchBridge, choose the app and install it ([how](#choosing-the-app-in-watchbridge)).
9. On the iPhone, trust your spare Apple ID: Settings > General > **VPN & Device Management** > its name > **Trust**.
10. Open Amika on the iPhone: it walks you through the rest (her mind, the Watch, the Mac if you want it).
11. Open Amika on the Watch, allow what it asks, and talk to her.

The script ends by saying what is left, and by printing this page's address.

## If something needs more

### If your Mac won't open WatchBridge

WatchBridge is ad-hoc signed, with no developer identity, so your Mac may refuse it the first time. Open System
Settings > Privacy & Security, scroll down, and click **Open Anyway** (macOS 13 and newer). On macOS 11 and 12: System
Preferences > Security & Privacy > General > **Open Anyway**. Once.

### Developer Mode

- **iPhone** (on the cable and trusted): Settings > Privacy & Security > **Developer Mode** > on; it restarts; tap
  **Turn On**.
- **Watch**: in WatchBridge, pair the Watch and request the switch; on the Watch: Settings > Privacy & Security >
  **Developer Mode** > on; it restarts; confirm; then WatchBridge's **Check again**.

### Choosing the app in WatchBridge

Click **Choose IPA**. In the file window press **Cmd-Shift-G**, then **Cmd-V** (the script copied the file's path),
then Return, and install. WatchBridge's README says it checks the file holds the iPhone app and the Watch app, and
installs on the iPhone, then on the Watch.

## What the line does

It looks at your Mac (macOS 11 or newer, Intel or Apple silicon), installs **WatchBridge** if it isn't in
Applications, gets the newest build of Amika, checks the build holds the iPhone app, the Watch app, the widgets and
the complication, tells you whether the iPhone is plugged in, then opens WatchBridge and shows the app in Finder.
Running it again is safe: it only does what is missing. `--check` shows where things stand and changes nothing.

- **WatchBridge** is a third-party tool (MIT licence, version 0.1.8), not made or notarized by Apple: it is ad-hoc
  signed, with no developer identity, so macOS may ask you to allow it once (above). Its author publishes no
  checksums, so the script checks the file is **the same one we read on 2026-12-06** (its SHA-256 is pinned in the
  script) and stops, leaving nothing behind, if it isn't. It needs an administrator account on the Mac.
- **The build:** with GitHub's `gh` tool signed in, the script downloads it itself. Without it, the script opens the
  build page in your browser (**needs your GitHub login**): click the newest green run, then `Amika-unsigned-ipa`.
  Builds are kept 30 days; when none is left, ask for a new one.
- Your Apple ID and its password never pass through the script: you type them into WatchBridge only.

The long version, with every reason and the one-hour checklist, is
[INSTALL.md, "Free Apple ID with your Mac: WatchBridge"](INSTALL.md#free-apple-id-with-your-mac-watchbridge).

## Every week

A free Apple ID's install lasts 7 days. **The easy way:** leave WatchBridge running with **Install & auto-renew**
on; its README calls this "Automatic renewal: re-signs before the 7-day expiry ... optional start at login". To have
it start with your Mac, add WatchBridge in System Settings > General > **Login Items**. Your Mac must be awake and
on the same Wi-Fi as the iPhone.

**The backstop:** `install-amika.sh --remind` adds a small reminder (daily and when you log in) that, once the last
install is 5 days old, shows a notification and opens WatchBridge. `--no-remind` removes it. It keeps only the date
of the last install, in ~/Library/Application Support/Amika.

## Easiest of all: TestFlight (paid Apple Developer account)

With a paid Apple Developer account, Amika comes from **TestFlight**: a tap on the iPhone, no Mac, no weekly
renewal; a TestFlight build lasts 90 days (INSTALL.md, "Way 3"). No such account exists yet, so no upload has run.
What can be checked without one is checked on every build: the TestFlight workflow's **rehearsal** archives the app as
for the App Store with signing off and runs every upload rule that can be read from the files
([TESTFLIGHT_RULES.md](TESTFLIGHT_RULES.md)). Both apps have a plain placeholder icon for now (one flat colour); the
real art replaces `AppIcon-1024.png` in each app's `Assets.xcassets/AppIcon.appiconset`.

- **Which Apple ID:** your own Apple Account, with two-factor authentication on and your legal name (Apple's
  enrollment page), not the spare one from step 1. You type its password only on Apple's own pages: no tool and no
  script here ever sees it. The only thing that goes into the repository is the API key, as a secret (step 2).
- **How long:** the membership is 99 USD a year (local prices vary). On timing Apple says only: "If you haven't
  received a membership confirmation within 24 hours of your purchase, contact us."
- **Her memory on the iPhone does not come along:** the TestFlight build is signed by your paid team, the free
  install by another one, and iOS refuses to put an app from one team over the other's (Apple's TN2319). Delete the
  free install first; what Amika keeps on the iPhone goes with it. The app has no export or import of her iPhone
  memory today. Not measured on a phone.

**The ten-minute checklist, once the membership is confirmed** (the account holder does 1 to 4; nothing is ever sent
in a message or put in a file):

1. Enroll at developer.apple.com/programs/enroll with that Apple Account, and wait for Apple's confirmation.
2. In App Store Connect > Users and Access > Integrations > App Store Connect API, request access once, then under
   **Team Keys** generate a key with the **Admin** role; download its `.p8` file (Apple offers it only once) and note
   its **Key ID** and the **Issuer ID**.
3. In App Store Connect > Apps > **+** > **New App**, create the app record once, with the bundle ID
   `<prefix>.amikawatch` (the latest agreement must be accepted first; the bundle ID can't change after the first
   upload). If the bundle ID isn't offered, register it at developer.apple.com > Certificates, IDs & Profiles >
   Identifiers first. Answer the export compliance question, which only the account holder can declare: "Does
   Amika use encryption other than Apple's own (HTTPS and the system's)?" Apple calls the system's own encryption
   "typically" exempt; the project sets no answer in the app for you.
4. Note the paid team's **Team ID** (developer.apple.com > Membership), and in the repository's Settings > Secrets
   and variables > Actions add the secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_BASE64` (the `.p8` as base64:
   `base64 -i AuthKey_XXXX.p8 | pbcopy`) and `AMIKA_TEAM_ID`, and the variable `AMIKA_BUNDLE_PREFIX` (today's builds
   use `com.amika26698`; whether a paid team can register the IDs a free team already used is not measured: if
   Apple refuses, pick another prefix).
5. Actions > **TestFlight** > Run workflow. Its first check says what is missing, if anything.
6. When App Store Connect has processed the build, add yourself as an internal tester (you are an App Store Connect
   user already); on the iPhone, install the **TestFlight** app and accept the invitation. The Watch app comes with it.

## Optional: her bigger brain on your Mac

Everything runs on the iPhone without this. To let your Mac answer for her too, run the line again with
`--mac-brain` at the end:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh) --mac-brain
```

After the install it sets this Mac up as her bigger brain (`setup-mac.sh`, cloning the project if needed) and ends
on the pairing code to type into Amika on the iPhone. When Amika is already on the iPhone, her Setup's **Add my Mac**
gives the same line ending in `--mac-brain-only`: only the Mac part runs.
