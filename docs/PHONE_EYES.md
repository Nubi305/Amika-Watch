# Phone eyes: the real iPhone, seen from the Mac

Two uses of one tool, iphone-cli (`iph`). It runs on the person's Mac and reaches their iPhone over USB, with no app on
the phone. Read docs/reports/iphone-cli.md first. **Nothing is installed until the person says yes**, and then only
the way that report recommends: a build of the pinned tag, with `restart_accessibility = false`.
`tools/device/install_iphone_cli.sh` does exactly that (below).

## Tomorrow, with the phone plugged in

Run these in order, in Terminal on the Mac, from the Amika-Watch folder. Every command here is one the person runs
after saying yes; nothing in this repo runs them by itself.

**Not checked:** nobody has run these steps on this iPhone 17 Pro Max with iOS 27.2.1, or with this Mac. The phone's
prompts below are Apple's prompts as they appear on recent iOS versions. The words on iOS 27 may differ a little.
If a prompt looks different from the description, or asks for anything else (a profile, an Apple ID, a VPN), stop and
don't accept it.

**Before you start:**
- Amika is already on the iPhone (Xcode or TestFlight). This doesn't install her.
- Rust 1.88 or newer is on the Mac: `rustc --version`. If it isn't, installing it (https://rustup.rs) is the person's
  own decision, then `rustup update`.
- Use a cable, not Wi-Fi. Keep it plugged in for the whole session.

**1. See the install, then do it** (a few minutes; nothing touches the phone yet):

```
tools/device/install_iphone_cli.sh --dry-run    # prints every step and file; changes nothing
tools/device/install_iphone_cli.sh              # prints each step, then does it
```

- **What it does.** Everything goes under `~/Amika-Private/iphone-cli`, owner only (0700): the source at tag
  `v0.1.17`, checked to be commit `a614a2c7…`, then built with `cargo build --release --locked`. It writes
  `config/config.toml` with `restart_accessibility = false`, `idle_exit_secs = 300` and `screen_video = false`. Then it
  writes `bin/iph`, a small wrapper that points iph at that config and refuses `connect`, `--fix-wifi` and `--ip`
  (USB only).
- **What it doesn't do.** No sudo, no PATH change, no Homebrew, and it never runs iph.
- **What it fetches.** The clone comes from github.com. cargo fetches the crates in `Cargo.lock` from crates.io and
  keeps them in `~/.cargo`.
- **If it stops**, it says why. Nothing on the phone has changed. A stop at "macOS only", "Rust is missing" or "not
  the pinned commit" means nothing was built.

**2. Plug the iPhone in and unlock it.** On the phone:
- **"Trust This Computer?"** with "Your settings and data will be accessible from this computer when connected."
  Tap **Trust**.
- **Enter Passcode:** type the phone's passcode.
- If the alert doesn't appear, unplug the cable, unlock the phone, and plug it back in. If it was trusted before, no
  alert shows.
- On a Mac with Apple silicon, macOS may first ask **"Allow accessory to connect?"**. Choose Allow.

**3. Let iph check the phone** (no taps on the phone; `--no-touch-test` keeps it out of Settings):

```
~/Amika-Private/iphone-cli/bin/iph doctor --no-touch-test
```

It prints JSON, like every iph command. `"ok": true` means ready; otherwise its `error` says what is missing. What it
may need from the person:
- **Developer Mode off.** Doctor makes the switch appear; it can't turn it on. On the phone:
  1. Go to **Settings → Privacy & Security → Developer Mode** (near the bottom) and turn it on.
  2. The phone warns that Developer Mode lowers security. Tap **Restart**.
  3. After the restart, unlock the phone. An alert asks **"Turn On Developer Mode?"** Tap **Turn On**, then type the
     passcode.
  4. Run the doctor line again.
- **The developer disk image.** Doctor puts Apple's developer disk image on the phone. The phone usually shows nothing
  for this.
  - Where it comes from: Xcode's own copy if the Mac has Xcode, otherwise the pinned, hash-checked files from GitHub.
  - Mounting asks Apple's signing server to sign the image for this phone. Xcode does the same.
  - To fetch nothing, open Xcode once with the phone connected (**Window → Devices and Simulators**) before this step.
- **The phone locked.** The output says `phone_locked`. Unlock the phone and run it again.

Never add `--fix-wifi`, and never post or attach doctor's or `iph diagnose`'s output anywhere: they hold the phone's
identifiers.

**4. Walk Amika on the phone:** section 1, "The device walk". It is one command and needs no copy of this
repository on the Mac.

**5. The Watch stays by hand:** docs/WATCH_CHECK_16.md, steps 1-12.

**Afterwards:**
- **Her eyes stay as they are.** `iphone.now` is off, and `iphone.look` asks first, until AGENT.md says otherwise
  (section 2).
- **To undo it all:**
  - Remove `~/Amika-Private/iphone-cli`.
  - Turn Developer Mode off in **Settings → Privacy & Security**.
  - To forget the Mac's trust: **Settings → General → Transfer or Reset iPhone → Reset → Reset Location & Privacy**.
    This also resets every app's location and privacy permissions.

## 1. The device walk (`tools/device/`)

One command the lead runs on the Mac with the iPhone plugged in. It walks Amika on the real phone, screenshots every
screen and writes a plain report. It is mainly for Lite Amika (Foundation Models), which runs neither in the simulator
on an Intel Mac nor in CI.

**Copy it once** (no checkout of the repository; `<sha>` is the commit to run, the folder holds only `tools/device/`):

```
tmp=$(mktemp -d) && gh api repos/Nubi305/Amika-Watch/tarball/<sha> | tar -xzf - -C "$tmp" \
  && mkdir -p ~/Amika-Private/device-walk && cp -R "$tmp"/*/tools/device/. ~/Amika-Private/device-walk/ \
  && rm -rf "$tmp"
```

**Run it:**

```
~/Amika-Private/device-walk/walk.sh --plan    # the steps; touches nothing
~/Amika-Private/device-walk/walk.sh           # the walk
```

- **Python.** `walk.sh` uses `python3`, or `$PYTHON` if set; 3.9 or newer, nothing to install. With Pillow present
  "her face is drawn" is measured; without it that check is "not measured" and the walk exits 2.
- **The app's bundle id** is `AMIKA_BUNDLE_PREFIX` + `.amikawatch`, read from the environment variable
  `AMIKA_BUNDLE_PREFIX`, else from the repository variable through `gh api` (gh signed in), or given with
  `--bundle-id`. It is never written in this repository, and never printed in the report.
- **Finding iph:** `~/Amika-Private/iphone-cli/bin/iph` (the install script's), or `--iph PATH`.
- **During the walk,** keep the phone unlocked, on the cable, and leave it alone: it taps and types in Amika by itself.
- **Device day:** add `--device-day` for its first two steps (up to 10 minutes more).

**Not checked on the Mac:** the copy and the walk ran here only against the fake phone (`tools/device/fake.py`) and
the copy command against GitHub from Linux.

| Step | What it does | Passes when |
|---|---|---|
| preflight | `iph doctor --no-touch-test`, then the front app | every required check passes (touch is skipped by design); no call screen in front. It notes Auto-Lock: set it longer for the run, then back |
| launch | opens Amika by its bundle id | Amika is in front; the screen checks pass |
| setup | only if first-run setup shows: each step forward, "Later" for her mind, "Just the iPhone" for the Mac | setup ends on Home; it never taps the demo, the model download or "Add a Mac" |
| build | Settings > About & Debug > Debug Info | the "iPhone and Watch app" row gives version and build, e.g. "1.2 (34)" |
| home, chat, settings, appearance | each tab or page | it shows; her face where she is; the screen checks pass |
| working | the "Is she working?" page | this build has none: the report says "not in this build", neither pass nor fail |
| lite | Settings > Her Mind | "Lite Amika is ready on this iPhone." |
| turn-hi, turn-reminder, turn-abilities | types "hi", "remind me to drink water in 10 minutes", "what can you do?" in Chat | she replies within 120 s; the report gives her reply, the time to her first words and to her whole reply; for the reminder, whether she booked it ("I'll remind you", said only once iOS has it pending) |
| device_day (`--device-day`) | Lab > Device day | "Measured on: this iPhone" and the 10 scripted turns finish within 600 s |

Every screen gets three checks: **her face is drawn** (`amikaFace` on screen, at least 40 points, not one flat
colour), **no error banner** (none of the app's error lines, no "error / failed / went wrong" wording) and **the text
fits** (nothing past the screen's edge, no two text elements on top of each other).

**Permission prompts:** only notifications, microphone and speech recognition are allowed, the ones Amika needs. Any
other is declined and named in the report by its kind only.

**It stops, with a plain line, when:** the phone is locked ("Unlock the phone"), a phone or VoIP call is in progress
(the phone refuses input then), Amika isn't installed, or setup can't be finished. A stopped walk is a fail.

**The reminder turn books a real reminder:** it rings on the phone 10 minutes later. That is the last check, by hand.

**The report** is printed and saved as `report.md` next to the screenshots: the verdict, the build number, each step
passed or failed with its screenshots, the typed turns with her replies and times, whether the reminder was booked,
the prompts answered, and what stays by hand. It never holds a phone identifier, the bundle id, or doctor's output
(the walk keeps only doctor's check names and statuses). Mode 0600.

**Exit codes:** 0 every step passed, 1 a step failed or the walk stopped (an `--iph` path with nothing there
stops it too), 2 something was not measured, 3 not set up (no iph found, or no bundle id).

**Screenshots** stay on the Mac, private and never uploaded, in `~/Amika-Private/device-walk/<date>/` (a second run
that day is `<date>-2`):
- each run folder is mode 0700;
- the store keeps the last 5 runs and none older than 7 days (`--keep-runs`, `--keep-days`); it removes only
  folders named by a date, never the walk's own files;
- a store inside a checkout of the repository is refused.

**What the checks cannot see:** text cut short with "..." (the accessibility label holds the whole text), colours and
contrast, and her face beyond "not a flat colour". Someone looks at the screenshots for those.

**What stays by hand:**
- The Watch: every step of docs/WATCH_CHECK_16.md (1-12). iph reaches the iPhone only.
- Device day steps 3-6 (docs/DEVICE_DAY.md): the pocket day and its evening report.

**How it drives the phone:**
- It runs only `iph doctor --no-touch-test`, `read`, `launch`, `tap`, `type`, `screenshot` and `scroll`
  (`tools/device/driver.py` ALLOWED). Any other doctor argument is refused.
- It never runs `iph script`, `batch`, `record`, `syslog`, `dnd`, `diagnose`, `connect` or `devices`.
- It never passes a `--udid`.

**Not measured** (no real phone here): whether `iph read` sees iOS's permission alerts and their button words on iOS
27, the tab bar's role names, and the reply times. The first real run settles them.

## 2. Her eyes on the phone (`amika-watch-bridge/bridge/hands/iphone.py`)

Two tools on the Mac's tool host (docs/MAC_HANDS.md), each gated by its own AGENT.md line.

| Tool | AGENT.md id | Default | What it does |
|---|---|---|---|
| `iphone_now` | `iphone.now` | **off** | Which app is open on the iPhone, or that it is locked, for presence and routing her replies. It keeps only the app's name and bundle id, the latest reading only, in RAM, for 2 minutes. |
| `iphone_look` | `iphone.look` | ask first (always confirmed) | One screenshot, described by her vision model (the Bridge's own Describer, as Look uses), and only when the person asks. She asks first: "I'll take one screenshot, tell you what's on it, and delete it." |

**Floors** (tests in `tests/test_hands_iphone.py`):
- **Never acts on the phone.**
  - The driver, `PhoneEyes`, runs two iph commands, `read --app` and `screenshot -o <file>`, and refuses any other.
  - The module holds no other iph verb, and a test reads its source to check.
  - Her tools never tap, type, launch or send.
- **No screen content kept.**
  - `iph read` returns the whole screen's text. `iphone_now` keeps only the front app's name and bundle id and drops the
    rest as it parses.
  - This is why it is off until the person turns it on. It runs only when called, never on a timer.
- **The look is deleted:**
  - the screenshot goes to a private temporary folder (0700);
  - it is read into memory and the folder is removed before the picture is described;
  - the picture's bytes are wiped after, whether it was described, failed, or had no vision model.
- **Untrusted:**
  - An app's name and the description are data for her to say. They never start an action, and never edit her soul
    or her memory.
  - Both are marked `untrusted` and cut to plain text: an app's name to 80 characters, on one line.
- **Ask first, from the person only:**
  - Only the person's own spoken or typed turn can ask for a look or give the yes.
  - A message, mail, web page, App Intent, listen-ahead turn, another tool or an MCP client cannot.
  - Both tools take no arguments, so a held look can only ever run as the look it asked about.
- **Care episode:**
  - A flagged turn runs neither tool and says nothing of its own; the crisis path speaks.
  - Only the person's own flagged turn (spoken or typed) starts care; someone else's flagged words start nothing.
  - The tool host's own care episode (60 minutes) refuses every tool that acts. Its `on_flag` hook also notes the
    time for the iPhone: both tools refuse until 2 hours after the newest flagged turn, or while the fixed check-in
    is still unanswered (`care_checkin_open`), whichever is later.
  - A flag that arrives while a screenshot is being taken stops the look before it is described.
- **No identifiers:** no UDID, phone name or serial passes through, is kept, or is logged. iph picks the one paired
  phone.
- **Not set up:** with no `iph` on the Mac, both tools say so plainly and run nothing. They look for it in this
  order: `AMIKA_IPH`, then `~/Amika-Private/iphone-cli/bin/iph` (the install script's), then `/opt/homebrew/bin` and
  `/usr/local/bin`.
- **Delete All** drops the kept reading.

**Turning `iphone.now` on:**
- In AGENT.md, `iphone.now: on`.
- The Mac app's Settings lists both switches with the other Mac tools (`AgentPolicy.enforcedMac`).
- With it on, an unlocked phone with any app in front counts as "on the phone" in presence (`whereabouts`).
