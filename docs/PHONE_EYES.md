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

**4. Walk Amika on the phone:**

```
amika-watch-bridge/.venv/bin/python -m tools.device --plan    # the steps; touches nothing
amika-watch-bridge/.venv/bin/python -m tools.device           # launch, Home, Settings, Watch, a typed turn, Lite
```

- **Python.** Use the Bridge's Python because it has Pillow. Plain `python3` works too, but then "her face is drawn"
  is not measured, and the walk exits 2.
- **Finding iph.** The check finds `~/Amika-Private/iphone-cli/bin/iph` by itself. `--iph PATH` picks another one.
- **During the walk,** keep the phone unlocked, on the cable, and leave it alone. It taps and types in Amika by
  itself. If Auto-Lock is short, set **Settings → Display & Brightness → Auto-Lock** longer for the run, then set it
  back.
- **The report** is printed and saved with the screenshots in `~/Library/Application Support/AmikaDeviceCheck/`.
  Exit 0 means every step passed. Read section 1 for the rest.
- **Device day.** Add `--device-day` for its first two steps. It takes up to 10 minutes.

**5. The Watch stays by hand:** docs/WATCH_CHECK_16.md, steps 1-12.

**Afterwards:**
- **Her eyes stay as they are.** `iphone.now` is off, and `iphone.look` asks first, until AGENT.md says otherwise
  (section 2).
- **To undo it all:**
  - Remove `~/Amika-Private/iphone-cli`.
  - Turn Developer Mode off in **Settings → Privacy & Security**.
  - To forget the Mac's trust: **Settings → General → Transfer or Reset iPhone → Reset → Reset Location & Privacy**.
    This also resets every app's location and privacy permissions.

## 1. The device check (`tools/device/`)

The lead runs it on the Mac to check Amika on the real phone. It is mainly for Lite Amika (Foundation Models), which
runs neither in the simulator on an Intel Mac nor in CI.

```
python3 -m tools.device --plan                 # the steps; touches nothing
python3 -m tools.device [--app Amika] [--device-day] [--store DIR] [--iph PATH]
```

Each step starts from a fresh launch, takes one screenshot, and runs three checks on it:
- **her face is drawn:** `amikaFace` is on screen, at least 40 points, and its pixels are not one flat colour;
- **no error banner:** none of the app's error lines, and no "error / failed / went wrong" wording;
- **the text fits:** no text past the screen's edge, and no two text elements on top of each other.

| Step | What it does | Passes when |
|---|---|---|
| launch | opens the app | the three checks pass |
| home | the Amika tab | her face is drawn, and the typed line's field is there |
| settings | the Settings tab | its groups are there |
| watch | Settings > Setup | the Apple Watch line says "Connected." |
| typed_turn | types "What time is it?" on Home and sends it | her new line shows within 120 s; the report gives about how long it took |
| lite | Settings > Her Mind | Lite Amika's line says "Lite Amika is ready on this iPhone." |
| device_day (`--device-day`) | Lab > Device day | it says "Measured on: this iPhone" and the 10 scripted turns finish within 600 s; its numbers-only report is saved as `device-day.txt` |

**Exit codes:** 0 every step passed, 1 a step failed, 2 something was not measured, 3 not set up.

**The report** is `report.md` in the run's folder, also printed. It holds verdicts, plain lines and screenshot file
names. It never holds a phone identifier, her answer, or what was typed.

**Screenshots** stay on the Mac, in `~/Library/Application Support/AmikaDeviceCheck/run-<time>/`:
- each run folder is mode 0700;
- the store keeps the last 5 runs and none older than 7 days (`--keep-runs`, `--keep-days`);
- a store inside the repository is refused.

**What the checks cannot see:** text cut short with "..." (the accessibility label holds the whole text), colours and
contrast, and her face beyond "not a flat colour". Someone looks at the screenshots for those.

**What stays by hand:**
- The Watch: every step of docs/WATCH_CHECK_16.md (1-12). iph reaches the iPhone only.
- Device day steps 3-6 (docs/DEVICE_DAY.md): the pocket day and its evening report.
  The tool does steps 1-2 with `--device-day`.

**How it drives the phone:**
- It runs only `iph read`, `launch`, `tap`, `type`, `screenshot` and `scroll` (`tools/device/driver.py` ALLOWED).
- It never runs `iph script`, `batch`, `record`, `syslog`, `dnd`, `doctor`, `connect` or `devices`.
- It never passes a `--udid`.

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
  - The tool host notes the time of every flagged turn it sees. Both tools refuse until 2 hours after the newest one,
    or while the fixed check-in is still unanswered (`care_checkin_open`), whichever is later.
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
