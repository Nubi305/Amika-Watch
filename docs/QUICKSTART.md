# Amika on your iPhone and Apple Watch: quick start

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh)
```

**From nothing installed to her first reply on your Watch: 11 steps by hand, once** (10 if your Mac doesn't ask about
WatchBridge). Amika's own setup on the iPhone counts as one of them. After that, nothing each week while WatchBridge
keeps running.

**If you may buy the paid Apple Developer account later:** the TestFlight app can't replace this one (another team
signs it), so her memory moves by hand: Settings > Privacy & Data > **Export her memory…** here, and **Bring her
memory from a file…** there, with a passphrase ([TestFlight day](TESTFLIGHT_DAY.md)). Not measured on a phone.

You need a Mac, your iPhone and its cable, your Apple Watch, and a free Apple ID. Nothing here has been tried on
iOS 27 or watchOS 27 yet: every step is **not measured on iOS 27**.

**Room on the iPhone.** The app is 183.4 MB to download, and about 212 MB once unpacked (the Watch app adds about
35 MB). These sizes are from IPA run 49014852948 on e57f47fa (artifact 16633759840), the build the lead hands over.
The size iOS shows on a phone is not measured. Her mind comes
later, inside the app, as a **2.5 GB** download on Wi-Fi. Before it starts, Amika asks for **3.5 GB** free: the
2.5 GB file and 1.0 GB to spare. While she thinks, her mind took about **3.0 GB** of memory on a test computer
(run 47581414656); on an iPhone it is not measured. If the iPhone gives Amika less than 3.0 GB, she warns you before
the download; she does not stop you.
Without her mind she still answers as Lite: shorter replies, on this iPhone. (The same numbers as the app's own
checks and the .ipa's size report; `.github/scripts/test_check_ipa.py` holds them together.)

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
10. Open Amika on the iPhone: it walks you through the rest (her mind, the Watch, the Mac if you want it). After
    "Say hi" it asks for your helpline country, suggested from your region; Continue keeps the suggestion.
11. Open Amika on the Watch, allow what it asks, and talk to her.

The script ends by saying what is left, and by printing this page's address.

**Ways to reach her, once she is installed** (every one not measured on iOS 27):

- **Siri and Shortcuts:** "Talk to Amika", "Ask Amika" and "Tell Amika" (the app's own phrases), or the same three
  in the Shortcuts app. Asking and telling get her answer without opening the app; when she needs the screen (a crisis
  card, say), the app opens.
- **The Watch:** the Talk button, or Double Tap on it.
- **Licenses:** Settings > About & Debug > **Licenses** lists the work by others that Amika is built with.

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
- **Her memory moves by hand:** the TestFlight build is signed by your paid team, the free install by another one,
  and iOS refuses to put an app from one team over the other's (Apple's TN2319). Export her memory first (Settings >
  Privacy & Data > **Export her memory…**), delete the free install, and bring the file into the TestFlight Amika.
  Not measured on a phone.

**What to do the day the account exists:** [TESTFLIGHT_DAY.md](TESTFLIGHT_DAY.md), every click in a browser and on
the iPhone, no Mac, with what the workflow prints when something is wrong. In short: accept the agreement, register a
**new** bundle prefix (`com.amika26698` stays with the free install), make the app record and an Admin API key, put
four secrets and one variable into the repository, run the TestFlight workflow, answer the export question, add
yourself as a tester, then delete the free Amika and install from TestFlight.

## Optional: her bigger brain on your Mac

Everything runs on the iPhone without this. To let your Mac answer for her too, run the line again with
`--mac-brain` at the end:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh) --mac-brain
```

After the install it sets this Mac up as her bigger brain (`setup-mac.sh`, cloning the project if needed) and ends
on the pairing code to type into Amika on the iPhone. When Amika is already on the iPhone, her Setup's **Add my Mac**
gives the same line ending in `--mac-brain-only`: only the Mac part runs.
