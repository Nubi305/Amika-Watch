# Install Amika: from zero to Amika on your wrist, with a Mac

This guide is for a Mac laptop and someone who has never used Terminal or Xcode. Your **Mac** runs Amika's Bridge,
her brain and her voice; your **iPhone** and **Apple Watch** run the apps, which you build and install from the same
Mac with a free Apple ID. No Windows PC is needed (docs/DECISIONS.md D-52; the study behind it is
docs/OPENAMIKA_ON_MAC.md). A Windows PC or no Mac at all: "Alternatives" at the end.

Five steps:

1. [Set up the Mac](#1-set-up-the-mac-one-command): one command, `./setup-mac.sh`.
2. [Put the apps on the iPhone and Watch](#2-put-the-apps-on-your-iphone-and-watch) with Xcode (and again before the 7 days
   run out, by itself).
3. [The Mac app](#3-the-mac-app) (being built).
4. [Her private art](#4-her-private-art-on-the-mac), made on the Mac, never uploaded.
5. [Pairing](#5-pairing): scan one QR code.

**A free Apple ID with an Intel Mac and iOS 27** (the setup Amika is built for now, D-402): CI builds the app and
WatchBridge installs it, no Xcode and no Bridge needed: ["Free Apple ID with your Mac: WatchBridge"](#free-apple-id-with-your-mac-watchbridge).

**What was checked, and what was not.** `setup-mac.sh` is tested on Linux against fakes of the Mac's tools
(`amika-watch-bridge/tests/test_setup_mac_sh.py`: which setup it picks for each chip and memory size, that a second run
changes nothing, that it refuses `sudo`, that her voice license is only ever typed by you, that nothing lands outside
the folders it lists) and is shellcheck-clean. The Bridge installer it calls also runs for real on GitHub's macOS
machines (CI job `install-macos`). **Not measured: any run of `setup-mac.sh` on a real Mac**, OpenAmika's voice
installer and voice server on a Mac, her brain on a Mac, every download size and time below, and a build and install
on a real iPhone and Watch with a free Apple ID. The first run on your Mac is the first real one: if a step prints
`PROBLEM`, copy that line to the session that helps you.

## 1. Set up the Mac: one command

**Open Terminal:** press Command-Space, type `Terminal`, press Return. A window with a text prompt opens. You paste a
line into it and press Return; that is all Terminal is.

**Get Amika's folder** (once). Paste these two lines, one at a time:

```bash
git clone https://github.com/Nubi305/Amika-Watch.git
cd Amika-Watch
```

The first time, macOS may say that `git` needs the "command line developer tools" and offer to install them: click
Install, wait, then paste the first line again. (Until this work reaches `main`, also run
`git checkout claude/epic-brown-wgr4lg`.) The folder is now `Amika-Watch` in your home folder.

**Run the setup:**

```bash
./setup-mac.sh
```

Never put `sudo` in front of it; it refuses. It is safe to run again at any time: a second run only checks, and
continues whatever was left. What it does, in order:

1. **Looks at your Mac** and says plainly what it can run:

   | Your Mac | What runs | Her voice | Language model |
   |---|---|---|---|
   | Apple Silicon, 32 GB or more, macOS 14+ | B-hybrid, or **Option A, real OpenAmika**, if you ask for it: `./setup-mac.sh --tier a` | her own | `gemma3:12b` (A: `gemma3:27b`) |
   | Apple Silicon, 24 GB, macOS 14+ | **B-hybrid**: this project's brain, her own voice | her own | `gemma3:12b` |
   | Apple Silicon, 16 or 18 GB, macOS 14+ | **B-hybrid** | her own | `qwen3:8b` |
   | Apple Silicon, 8 GB (or macOS 13) | **B-lite**: this project's brain, a stock voice (Kokoro) | not her own | `gemma3:4b` |
   | Intel Mac, any memory | **B-lite** only (OpenAmika's voice engine has no Intel-Mac build) | not her own | `gemma3:4b` |

   On an Intel Mac, Ollama runs the model on the processor alone (no graphics chip), so the script picks the small
   model whatever the memory. How fast she answers there is **not measured**; it will be slower than on Apple
   Silicon. Her brain's ears and stock voice need PyTorch, whose last Intel-Mac build is old (2.2): if those
   packages do not install, the script says so, installs her brain for typed chat, and tries again on every run.
   On an Intel Mac the script also gives her longer to answer: `TALK_TIMEOUT_S=30` in the Bridge's `.env` (once; the
   usual 10 seconds would cut her off, since a reply took about 8 seconds on GitHub's Intel test Mac). To measure
   your own Mac: `cd amika-brain && .venv/bin/python -m amika_brain.measure`, then set the number to suit.

   **Ollama's settings on an Intel Mac** (decisions D-71 and D-72 in `docs/DECISIONS.md`). Her model stays loaded,
   with her context window, in one slot, so the Bridge's own calls never unload it or make her read her persona again
   (about 100 s on GitHub's 4-core Intel test Mac):

   | Setting | Value | Where it is set on macOS |
   |---|---|---|
   | `OLLAMA_KEEP_ALIVE` | `-1` (as long as Ollama runs) | your login session, with `launchctl setenv`; again at each login by the login item `com.amika.ollama-env` |
   | `OLLAMA_CONTEXT_LENGTH` | `4096` (her brain's window on Intel) | the same |
   | `OLLAMA_NUM_PARALLEL` | `1` (one slot; a second cost 737 MB for no measured gain) | the same |
   | `MAC_TIER` | `b-lite` | the Bridge's `amika-watch-bridge/.env` (written when the line is missing or empty; a value you chose stays) |

   The Ollama app is started by macOS (launchd), and launchd hands it the settings of your login session; a Terminal
   setting (`export ...` in `.zshrc`) never reaches the app. Ollama reads them **when it starts**, so if Ollama was
   already running, quit it (the llama in the menu bar > Quit Ollama) and open it again; the `Ollama setup` line
   says when that is needed. If you run `ollama serve` yourself in a Terminal, put the three in front of it:
   `OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1 ollama serve`.

   Check them yourself:

   ```bash
   launchctl getenv OLLAMA_NUM_PARALLEL          # what the login session holds (prints 1)
   grep 'server config' ~/.ollama/logs/server.log | tail -n 1 | grep -oE 'OLLAMA_(KEEP_ALIVE|CONTEXT_LENGTH|NUM_PARALLEL):[^ ]*'
   grep MAC_TIER amika-watch-bridge/.env
   ```

   The second line shows what the running Ollama started with: `OLLAMA_CONTEXT_LENGTH:4096`, `OLLAMA_NUM_PARALLEL:1`,
   and a keep-alive of `-1` printed as `OLLAMA_KEEP_ALIVE:2562047h47m16.854775807s` (Go's longest duration). On the
   Mac app, whether the login item sets them at login before Ollama opens is **not measured**;
   `./setup-mac.sh --check` tells you if Ollama started without them.
   `./setup-mac.sh --uninstall` removes the login item and the values it set.

   B-hybrid keeps her exact voice, her emotion tags and her character in a shorter form, free and fully on your
   Mac. Option A adds OpenAmika's full memory and character, needs a 27B model (tens of GB of memory and disk), and
   its authors call macOS untested; it may answer slowly on a laptop (**not measured**).
2. **Lists every folder it touches** (this folder, `~/Library/LaunchAgents`, `~/Library/Application Support/Amika`
   and `AmikaBrain`, `~/Library/Logs`, uv's Python cache, Ollama's model folder, `~/.cache/huggingface` for her
   brain's speech models); on an Intel Mac also your login session's settings for Ollama (below). Nothing else, no
   system setting, no firewall rule.
3. **Installs the Bridge** (`amika-watch-bridge/install.sh`): it downloads its own Python, makes your secret key,
   and sets the Bridge to start whenever you log in.
4. **Checks for Ollama**, the free program that runs the language model on your Mac. The script never installs an
   app. If Ollama is missing it tells you how: open <https://ollama.com/download/mac>, click Download, open the
   downloaded file, drag **Ollama** into **Applications**, open it once (a small llama appears in the menu bar), then
   run `./setup-mac.sh` again.
   Her brain loads the model and reads her persona by herself as soon as Ollama and the model are there (she looks
   every few seconds), so installing Ollama after her is fine. Only if she still says `waiting` with Ollama and the
   model both there (asked twice, 12 s apart) does the script start her again (`Her brain loads the language model`);
   `--check` never restarts anything.
5. **Downloads the language model** for your Mac with `ollama pull` (it asks first; several GB). Only free models
   that run on your Mac: nothing is sent to a cloud and there is no key to buy.
6. **Installs her voice** (not on B-lite) with OpenAmika's own installer, `scripts/setup_tts.py`, from OpenAmika's
   code at the pinned commit `eaf2a641`. That installer **shows the license of Amika's voice (MekaHime: personal use
   only) and asks you to type `yes`**. That decision is yours: the script never types it for you and never passes
   the flag that skips the question. Type anything else and Amika simply uses the stock voice until you run the
   setup again. After `yes` it downloads her voice, then the voice server (PyTorch and GPT-SoVITS: several GB, a long
   while).
7. **Installs her brain** (`amika-brain`) as a login item, writes its settings once
   (`~/Library/Application Support/AmikaBrain/config.json`: the model; yours to edit afterwards), and switches the
   Bridge from canned replies to her (`OPENAMIKA_MODE=live`, once). Values you changed yourself are never replaced.
8. **Explains sleep** and offers to keep the Mac awake on the charger (next section).
9. **Prints what works**, one line each, then the pairing QR code and **the one next step**:

   ```
   Bridge        ok        answers on this Mac, port 8000
   Ollama model  ok        qwen3:8b
   Her brain     ok        ready (read her persona in N s; model qwen3:8b)
   Her voice     ok        Amika's own voice answers on port 8002
   Pairing QR    ok        below; scan it with the Amika app on the iPhone (Settings > Pair Bridge)
   ```

   `Her brain` is what she says herself (`/api/evo/health` on port 5202): `ok  ready (read her persona in N s)`,
   `warming  reading her persona, N s so far` while she loads the model and reads her character (about two minutes
   on an Intel Mac; a Talk meanwhile is told she is waking up), or `waiting` while Ollama or the model is missing.
   On an Intel Mac an `Ollama setup` line follows the model's: `ok` when Ollama's log says it started with its
   settings, `waiting` when it must be quit and opened again, `set` when it is not running or its log does not say.

   A line that is not `ok` says what is missing, and "Next step" says the one thing to do about it. See this list
   again at any time, changing nothing: `./setup-mac.sh --check`.

   On B-lite (every Intel Mac) the `Her voice` line is a real test: the script asks the stock voice to speak one
   short line and reads `ok  spoke a test line: 1.4 s of sound, made in 2.1 s` only when sound came back (it is not
   played and not kept). `PROBLEM` there means the voice answers but cannot speak; `~/Library/Logs/Amika/brain.log`
   says why. The first line after a start is the slowest.

**Option A (32 GB or more), exactly as the study lists it.** `./setup-mac.sh --tier a` runs OpenAmika's
`scripts/setup_core.py` **without `--cpu`** (on a Mac that flag asks for PyTorch builds the Mac path does not use),
then sets in OpenAmika's `settings.json`: `speech_device` `cpu`, the memory embedder `device` `cpu` and `dtype`
`fp32`, the voice server with `--device cpu`, her eyes off (the Bridge has its own vision route). It writes **no
OpenRouter key** (OpenRouter is a paid cloud service; this project uses free local models only) and tells you if it
finds one. One step is yours, once: on OpenAmika's Setup page choose Brain > Ollama > Detect models > Use this model
(`gemma3:27b`). Go back with `./setup-mac.sh --tier b-hybrid`.

**Firewall.** If the Mac's firewall is on (System Settings > Network > Firewall), macOS asks whether "python" may
accept incoming connections the first time the iPhone calls: click Allow. If you missed it: Firewall > Options > `+`,
add the Python inside `Amika-Watch/amika-watch-bridge/.venv/bin`, set it to "Allow incoming connections". Never forward
a port on your router.

### When the Mac sleeps

A sleeping Mac runs nothing: the Bridge, her brain and her voice all stop. Your **Watch and iPhone then fall back to
Lite Amika**: short answers made on the iPhone itself, and the hourly voice clips that were already downloaded while
the Mac was awake. When the Mac wakes they return to full Amika by themselves. Her first answer after a wake can be
slow, because Ollama may have unloaded the model (**not measured**).

To have full Amika through the day, leave the Mac on its charger with the lid open and turn on keep-awake:

```bash
./setup-mac.sh --keep-awake on      # stay awake while on the charger
./setup-mac.sh --keep-awake off     # undo it: the Mac sleeps as before
```

It is **off unless you turn it on** (the setup asks once; the answer by default is no). It is a login item that runs
macOS's own `caffeinate -s`, which holds the Mac awake **only while it is on the charger**; on battery the Mac sleeps
as usual. It changes nothing in System Settings and needs no password. **Closing the lid still puts the Mac to
sleep.** The display may still turn off; that is fine. The same thing by hand: System Settings > Battery > Options >
"Prevent automatic sleeping on power adapter when the display is off".

### Look

Look is Amika saying what the iPhone's camera sees. This project's brain has no eyes of its own, so the Bridge asks
the language model itself, on your Mac, and only when that model can see images. The `gemma3` models can; the script
then sets `VISION_PROVIDER=ollama` and `VISION_MODEL` to that same model in the Bridge's `.env`, once, and the
`Look` line of the health check says `ok`. `qwen3:8b` (Apple Silicon with 16 or 18 GB) cannot see, and a second
model beside it would not fit in memory: there the script prints `Look stays off` with that reason, and the Bridge
answers Look with a stand-in sentence. To have Look there, choose a model that sees: put
`"model": "gemma3:4b"` in `~/Library/Application Support/AmikaBrain/config.json`, `ollama pull gemma3:4b`, and set
the two `VISION_` lines yourself. How well and how fast a small model describes a photo on your Mac is **not
measured**.

### Her look

The apps are built without Amika's own art (it is private and never in this repository), so until the Mac has it
they show a **drawn stand-in face**. Her real look arrives as one file you were given: `amika-art-pack.zip`.

```bash
./setup-mac.sh --art-pack ~/Downloads/amika-art-pack.zip
```

Or leave the file in **Downloads** under that name and run `./setup-mac.sh`: it finds it and asks. (macOS may ask
whether Terminal may read your Downloads folder: allow it, or pass the path with `--art-pack`. **Not measured** on a
real Mac.) The script:

- treats the zip as untrusted: it refuses it whole if anything inside has an absolute path, a `..`, a symbolic link,
  more than 300 files or more than 50 MB, and takes out only the `.png`, `.json` and `.md` files of her eight sizes
  (iPhone and seven Watch sizes);
- unpacks into `~/Library/Application Support/Amika/art`, readable only by your account, **never into this folder**
  (so it cannot be committed by accident) and never uploaded;
- sets `ART_PACK_DIR` in the Bridge's `.env` to that folder (a folder you set there yourself is not replaced) and
  restarts the Bridge;
- asks the Bridge what it serves and prints `Her look  ok  her own art (8 sizes)`, or
  `Her look  drawn  the drawn face (no art pack found: ...)` with the reason.

The Bridge hands the art only to your paired iPhone and Watch, on your own network or tailnet
([docs/ALIVE.md](ALIVE.md), "Art from your PC"). The script never prints the names of the art files. **Delete All**
in the app does not remove her art (it is her look, not your data); `./setup-mac.sh --uninstall` asks before
removing it. Keep the zip somewhere safe: it is the only way back. A second run with the same file changes nothing.

### Stop, start, remove

| What | Command (in the `Amika-Watch` folder) |
|---|---|
| See what works | `./setup-mac.sh --check` |
| Stop her brain until the next login | `launchctl unload ~/Library/LaunchAgents/com.amika.brain.plist` (also `com.amika.voice`, `com.amika.bridge`) |
| Remove the login items for her brain, her voice and keep-awake (data stays) | `./setup-mac.sh --uninstall` |
| Remove the Bridge's login item | `./amika-watch-bridge/uninstall.sh` |
| Delete her voice and OpenAmika's code | delete the folder `~/Library/Application Support/Amika` |
| Give Amika her own look, or replace it | `./setup-mac.sh --art-pack PATH_TO/amika-art-pack.zip` |
| Delete her art | `./setup-mac.sh --uninstall` and answer yes when it asks, or delete the folder `~/Library/Application Support/Amika/art` |
| Delete her memory (the small brain's) | Amika app > Settings > Delete All, or delete the folder `~/Library/Application Support/AmikaBrain` |
| Delete the language model | `ollama rm qwen3:8b` (the name the setup printed) |

## 2. Put the apps on your iPhone and Watch

The Watch app travels inside the iPhone app: you install one thing, on the iPhone, and the Watch gets its half from
there. A free Apple ID is enough; an app installed that way works for 7 days, so the Mac checks every day and re-installs
it by itself when 48 hours or less are left (below). docs/BUILD_ON_MAC.md has the developer's version of this section, with the tests.

1. **Install Xcode** (free, Apple's tool that builds iPhone apps). Which Xcode depends on your macOS, and
   `./setup-mac.sh --check` tells you: its `Xcode` line says what is installed, what is missing and what to do.
   - **A Mac on macOS Sequoia 15** (every Intel Mac, which cannot run macOS Tahoe): you need **Xcode 26.3**, the
     newest one that runs there, and it needs **macOS 15.6 or newer**. If your macOS is older (15.4, say), update
     first: Apple menu > System Settings > General > Software Update, and install the newest Sequoia it offers.
     Then open <https://developer.apple.com/download/all/?q=Xcode%2026.3> in Safari, sign in with your Apple ID
     (free), download "Xcode 26.3" (a `.xip` file, several GB), double-click it (unpacking takes minutes), and drag
     Xcode into Applications. Do **not** use the App Store here: it offers only the newest Xcode, which needs
     macOS Tahoe 26.2 and will not open on Sequoia.
   - **A Mac on macOS Tahoe 26.2 or newer:** the App Store's Xcode works: search "Xcode", click Get.

   Either way it is a very large download. Open Xcode once, agree to its license, and let it install the **iOS**
   and **watchOS** parts when it offers them. The apps need **iOS 26.0 and watchOS 26.0 or newer** on the iPhone
   and Watch.
2. **Sign in:** Xcode > Settings > Accounts > `+` > Apple Account, with your Apple ID. Note your **Team ID** there
   (10 letters and digits; not your email).
3. **Prepare the iPhone:** connect it to the Mac with its cable, unlock it, tap **Trust**. On the iPhone: Settings >
   Privacy & Security > **Developer Mode** > on, and restart it when asked. The Watch must already be paired with
   this iPhone. Then the Watch, once: "The Watch: Developer Mode and registering it" below.
4. **Install XcodeGen** (it makes the Xcode project from this folder), the pinned release the project's own CI uses.
   In Terminal, in the `Amika-Watch` folder:

   ```bash
   .github/scripts/install_xcodegen.sh
   echo 'export PATH="$HOME/.local/xcodegen/bin:$PATH"' >> ~/.zshrc && source ~/.zshrc
   ```

5. **Build and install.** Pick a prefix that is yours and not your real name, for example `com.amika4821`, and keep
   it forever (a new prefix makes a second app). With your Team ID from step 2:

   ```bash
   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.amika4821 ./resideload.sh
   ```

   It builds the app, installs it on the iPhone and prints the day it expires. To see every command first without
   running any: add `--dry-run`.
6. **Trust yourself on the iPhone** (first time only): Settings > General > VPN & Device Management > your Apple ID >
   Trust. Then open Amika. The Watch app installs by itself; if it does not: the **Watch** app on the iPhone >
   Available Apps > Amika > Install.
7. **Before the 7 days run out, by itself:**

   ```bash
   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.amika4821 ./resideload.sh --install-agent
   ```

   From then on the Mac checks every day at 12:17 and at each login (and once right away), and rebuilds and
   re-installs the app when it has 48 hours or less left. A Mac asleep at 12:17 checks when it wakes. The iPhone must be
   reachable then: same Wi-Fi, unlocked, and "Connect via network" ticked for it in Xcode > Window > Devices and
   Simulators. Your settings and the pairing survive each re-install. Stop it: `./resideload.sh --remove-agent`.
   More in "Re-signing every 7 days" below.

### The Watch: Developer Mode and registering it (once)

A development-signed Watch app runs only on a Watch that your free team has registered and whose signing profile
lists it. Building the iPhone app does not register the Watch, so do this once, after step 3 and before step 5 (Apple's
"Enabling Developer Mode on a device" page; on watchOS 27 with Xcode 26.3: **not measured**):

1. The Watch paired with this iPhone, on your wrist, unlocked; the iPhone connected by cable and unlocked. Open
   Xcode > Window > **Devices and Simulators**. The Watch shows up under the iPhone; wait until it stops "preparing"
   (it can take minutes the first time).
2. **Developer Mode on the Watch:** on the Watch, Settings > Privacy & Security > **Developer Mode** > on. The switch
   appears only after Xcode has seen the Watch (step 1). The Watch restarts; unlock it and tap **Turn On** when it
   asks.
3. **Register the Watch** with your team:

   ```bash
   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.amika4821 ./resideload.sh --register-watch
   ```

   It builds the Watch app with the Watch itself as the destination and `-allowProvisioningDeviceRegistration`,
   which is how Xcode adds a device to a free team. It installs nothing.
4. Then step 5 (or way 1b). Its line `Profile  lists this Watch` confirms it. Every run of `./resideload.sh`, way 1 or
   1b, checks this; when the profile lacks the Watch it still installs the iPhone app, prints `PROBLEM  The signing
   profile does not list this Watch` and ends with exit 1.

| It says | Then |
|---|---|
| `PROBLEM  The Watch is not seen by Xcode` | Step 1 again. Still not: copy the Watch's **Identifier** from Devices and Simulators and run `AMIKA_WATCH_ID=<it> ./resideload.sh --register-watch` (with your team and prefix). |
| `PROBLEM  Xcode did not build for the Watch` | Developer Mode (step 2), the Watch unlocked. If Xcode's lines say the watchOS is not supported, this Xcode cannot serve that watchOS: Xcode may still have registered the Watch, so run `./resideload.sh --way-1b` and read its `Profile` line; not listed: way 3. |

### When Xcode refuses your iPhone or Watch

Your iPhone runs iOS 27 and an Intel Mac's newest Xcode is 26.3 (Xcode 27 needs Apple silicon: Apple's forums,
thread 829619, June 2026). Nothing below has been tried on your devices: **not measured**. What the sources say, read
on 2026-12-03:

- Apple's Xcode support page lists Xcode 26.0 to 26.3 for macOS Sequoia 15.6 to Tahoe, with the iOS 26.2 SDK, and
  gives no newest iOS a device may run (<https://developer.apple.com/support/xcode/>, current page, read 2026-12-03).
- Apple's engineer (DTS) on running apps from Xcode 26 on an OS 27 device: "not supported"; Xcode "is able to install
  the app just fine, but then" hits "more subtle, problems". DTS's own suggestion: build with Xcode 26, export an .ipa
  and install it "using the Finder, Apple Configurator" (<https://developer.apple.com/forums/thread/836048>,
  June-July 2026, iOS 27 betas). That suggestion is way 1b below.
- When Xcode has no developer disk image (DDI) for a device's iOS, Xcode and devicectl say so in these words (Apple
  forums: thread 812754, January 2026, Xcode 26.2; thread 847600, September 2026, Xcode 26.2):
  `The developer disk image could not be mounted on this device.` (CoreDeviceError 12040, "Failed to find a DDI that
  can be used to enable DDI services on the device"), `Unable to find a valid DDI for the iOS platform.`, and from
  `xcrun devicectl list preferredDDI`: `WARNING: No usable DDI found for the iOS platform` or
  `WARNING: No DDI was found for the iOS platform.`

#### The order to try on the day

**0. The cheap checks (seconds, changes nothing).** iPhone connected by cable, unlocked, trusted; the Watch on your
wrist, unlocked:

```bash
./resideload.sh --check
```

It prints the iPhone's iOS and the Watch's watchOS (by model, never by name) and one verdict, read from three
devicectl calls (`list devices`, `list preferredDDI`, `device info ddiServices`). `./setup-mac.sh --check` prints the
same verdict on its `Install way` line.

| It says | Then |
|---|---|
| `Verdict  way 1 should work` | Way 1. |
| `Verdict  this Xcode has no developer services for this iOS` | First `xcrun devicectl manage ddis update` (it fetches the newest developer disk images this Xcode can use; minutes, changes nothing on the iPhone), then `./resideload.sh --check` again. Still this verdict: way 1b. Whether Xcode 26.3 has any disk image that serves iOS 27.2.1: **not measured**. |
| `iPhone   Xcode lists it as "unsupported"` | devicectl's word for an iPhone this Xcode cannot serve. Same as the row above: the ddis update, then way 1b, which installs to it anyway. |
| `Verdict  not read whether ...` | Try way 1; its error decides. |
| `Watch    not seen by Xcode: its watchOS version not read` | Unlock the Watch, keep it near, open Xcode > Window > Devices and Simulators once, run it again. |

**1. Way 1: Xcode builds and installs** (steps 1 to 7 above):

```bash
AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.amika4821 ./resideload.sh
```

| Failure | What it means, next step |
|---|---|
| `PROBLEM  Xcode did not build Amika for this iPhone` and above it a line with "is not supported", "ineligible", "may need to be updated", "device support" or one of the DDI messages above | Xcode 26.3 will not use this iPhone as a run destination. Open Xcode > Window > Devices and Simulators, wait while it prepares the device, run it once more. Same again: way 1b. |
| `PROBLEM  Xcode did not install Amika` with `The developer disk image could not be mounted on this device.` (or 12040) | The build worked; this Xcode has no developer services for this iOS. Way 1b uses the build. |
| `PROBLEM  Xcode did not install Amika` with anything else | Keep the line; "When something fails" below. |
| It installs, then Amika will not open | Settings > General > VPN & Device Management > your Apple ID > Trust (step 6). Still not: way 1b's installer gives a clearer reason. |

**1b. Way 1b: build and sign on the Mac, install without Xcode's installer.**

```bash
AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.amika4821 ./resideload.sh --way-1b
```

It builds for "any iPhone" (`-destination generic/platform=iOS`: no run destination, so Xcode does not need to know
iOS 27), signs with the same free team, packs `build/Amika.ipa` (the Watch app inside), checks that the signing
profile lists your iPhone and your Watch, and installs it with **pymobiledevice3** (`python3 -m pip install --user
pymobiledevice3`; it finds the command on your PATH, in `~/Library/Python/3.x/bin` where `--user` puts it, or else
runs `python3 -m pymobiledevice3`) or **ideviceinstaller** (`brew install ideviceinstaller`); with neither, it tells you to use
**Apple Configurator** (free, Mac App Store: select the iPhone > Add > Apps > Choose from my Mac > `build/Amika.ipa`).
These talk to the iPhone's installer service, not to the developer disk image. What is known and what is not:

- Whether pymobiledevice3's or ideviceinstaller's install needs a developer disk image: not said in their READMEs
  (pymobiledevice3's lists DDI mounting as a separate developer service; ideviceinstaller's, updated 2023-07-20, says
  "Supports latest device firmware releases"). That either works on iOS 27: **not measured**.
- Apple Configurator: Apple's guide shows Add > Apps with an .ipa from the Mac (undated page, seen as a search
  summary only); whether it takes a development-signed .ipa: not found.
- The Watch app. A development-signed Watch app runs only on a Watch the profile lists. Xcode registers a device with
  your free team when it sees it (`-allowProvisioningDeviceRegistration`); whether Xcode 26.3 registers a Watch on
  watchOS 27, or an iPhone it has no disk image for: not found, **not measured**. That is why way 1b checks the
  profile and prints `Profile  lists this iPhone` / `Profile  lists this Watch`. After the iPhone app is in, the
  Watch app installs from the iPhone: the Watch app on the iPhone > Available Apps > Amika > Install (Apple's
  deployment guide: the iPhone app first, then the Watch app, the Watch in range; seen as a search summary only).
  Whether any of the three installers makes that happen by itself: not found.

| Failure | What it means, next step |
|---|---|
| `PROBLEM  The signing profile does not list this Watch` | `./resideload.sh --register-watch` once ("The Watch" above), then again. |
| `PROBLEM  The signing profile does not list this iPhone` | Your free team has not registered that device. Open Xcode > Window > Devices and Simulators with the iPhone connected and unlocked (the Watch unlocked, nearby) until it stops preparing, then `--way-1b` again. Still missing: Xcode 26.3 cannot register it; way 3. |
| `PROBLEM  Way 1b stopped at: the build` | Xcode's lines are above it: usually signing (`No Account for Team`: step 2; `maximum number of apps`: a free team has 3 apps per device and 10 app IDs per 7 days, Apple's membership page). |
| `PROBLEM  Way 1b stopped at: pymobiledevice3 apps install` (or `ideviceinstaller`) with `ApplicationVerificationFailed` | The iPhone refused the signature: the profile does not list it, or Developer Mode is off (Settings > Privacy & Security > Developer Mode). |
| `PROBLEM  Way 1b made Amika.ipa but has no installer to put it on the iPhone` (the daily agent's log) | The agent chose way 1b and found neither pymobiledevice3 nor ideviceinstaller: `python3 -m pip install --user pymobiledevice3` once. Until then, install `build/Amika.ipa` with Apple Configurator by hand. |
| The same, with a pairing or "lockdown" error | Unlock the iPhone, tap Trust again, run again. |
| Installed, the Watch app does not appear in Available Apps | The Watch is not in the profile (see the first row), or watchOS refuses it: **not measured**; way 3. |

The same 7-day limit applies (a free team's profiles "expire 7 days from issuance", Apple's
<https://developer.apple.com/support/compare-memberships>, read 2026-12-03): `./resideload.sh --way-1b` again within 6
days. The daily agent (`--install-agent`) picks the way itself: it runs `./resideload.sh --auto-way`, which
takes way 1b only when the verdict is "no developer services", and its log says which way it used (a line
`Way      1b (chosen: ...)`). Way 1b from the agent needs pymobiledevice3 or ideviceinstaller on the Mac; whether either
reaches the iPhone over Wi-Fi rather than the cable: **not measured**.

**2. Hold back updates** once a way has worked: Settings > General > Software Update > Automatic Updates, turn off
"Automatically Install", on the iPhone and in the Watch app.

**3. Way 3 (an option, the user's decision: it costs $99 a year): TestFlight.** A paid Apple Developer Program
membership lifts the 7-day limit and lets CI build with a newer Xcode than the Mac's: `.github/workflows/testflight.yml`
archives on GitHub's macOS runner, signs in the cloud with an App Store Connect API key and uploads to TestFlight;
the iPhone installs it from the TestFlight app, then the Watch app from the app's page there (Apple's tester page,
seen as a search summary only). It does nothing until four secrets and one variable are set (the file's header lists
them; a test checks it stays inert without them). GitHub's macos-26 image of 2026-11-23 has Xcode 26.0.1 to 26.6 and
no iOS 27 SDK (actions/runner-images, read 2026-12-03); an app built with the iOS 26 SDK installs on iOS 27 from
TestFlight as from the App Store: **not measured** here. Not set up, never uploaded. Without its secrets it runs a
rehearsal instead: the archive with signing off, then every upload rule that can be checked offline
([TESTFLIGHT_RULES.md](TESTFLIGHT_RULES.md)).

Sideloadly strips Watch apps (its log says `Watch apps will be stripped from the IPA`; HermesEnabler's README, read
2026-12-03), and AltStore and SideStore cannot install them (altstoreio/AltStore#229): neither is a way for Amika.

- **`PROBLEM ... the apps need iOS 26.0 or newer`** (or watchOS): update that device. iPhone: Settings > General >
  Software Update. Watch: the Watch app on the iPhone > General > Software Update.
- **`Developer Mode is off`:** Settings > Privacy & Security > Developer Mode on that device, then restart it.

## 3. The Mac app

Amika also gets a native Mac app (D-52): the same face, lip-sync and voice as on the Watch and iPhone, in a floating
window and the menu bar. **It is being built on the branch `claude/v15-desktop` and is not in this folder yet**;
when it lands, this section gets its build and install steps (it will build from the same Xcode project, and it
talks to the same Bridge, so nothing in steps 1, 2 and 5 changes). Until then Amika lives on your Watch and iPhone.

## 4. Her private art on the Mac

Amika's look comes from a private reference picture you chose (D-009). **No image, no reference photo and no
description of a real person is ever committed to this repository or uploaded anywhere**: the art tools in `art/` run
on your Mac, and everything they read and write stays in folders git ignores (`art/private/` for the reference and
your real prompt, `art/out/` for the pictures).

```bash
python3 -m venv art/.venv && art/.venv/bin/pip install -r art/requirements.txt
mkdir -p art/private && cp /path/to/your/reference.jpg art/private/ref.jpg
art/.venv/bin/python art/generate.py --dry-run     # shows the settings, loads nothing
art/.venv/bin/python art/generate.py               # one picture, into art/out/
```

`art/README.md` has every setting and the models' licences (all free and open-weight). On this branch `generate.py`
knows only `cuda` and `cpu`, so on a Mac it runs on the CPU: slow (**not measured**); Apple-GPU support is being
added on the art branch. The apps you build in step 2 contain no private art either: they show Amika's drawn
face until the Mac has her art pack ("Her look" in step 1). `git status` after making art must show nothing new
under `art/`; if it does, do not commit.

## 5. Pairing

1. Mac and iPhone on the **same Wi-Fi**, no VPN on the iPhone.
2. On the Mac: run `./setup-mac.sh` (its last lines print the QR code), or open <http://localhost:8000/pair> in Safari
   on the Mac.
3. On the iPhone: Amika > Settings > **Pair Bridge**, point the camera at the code, check the name, tap **Pair**. The
   key travels once, directly between your two devices; it is not inside the code and never leaves your Wi-Fi.
4. On the Watch: open Amika, tap to talk. She answers on the Watch speaker.

If the iPhone says it cannot reach the Bridge: the firewall step in section 1, the same Wi-Fi, and
`./setup-mac.sh --check` on the Mac (the Mac must be awake). Away from home: "Away from home: Tailscale" below.

**Mail, vision and the rest:** `amika-watch-bridge/README.md` ("Messages", "Vision for Look").

## Upkeep

On a Mac, `./setup-mac.sh` (section 1) is the one command; the table below is the Bridge's own scripts underneath it,
for a Mac and for a Windows PC.

| What | Windows | Mac |
|---|---|---|
| Update the Bridge (backup first, `git pull`, `uv sync --locked`, restart) | `.\install.ps1 -Upgrade` | `./install.sh --upgrade` |
| Check the install (a second run changes nothing) | `.\install.ps1` | `./install.sh` |
| Back up `.env` + `bridge.db` | `backup.bat` | `./backup.sh` |
| Stop until next login | close the minimized "Amika Bridge" window | `launchctl unload ~/Library/LaunchAgents/com.amika.bridge.plist` |
| Remove autostart and firewall rule, keep data | `.\uninstall.ps1` | `./uninstall.sh` |
| Remove that and `.env`, `bridge.db`, `.venv`, `.tools`, `logs` | `.\uninstall.ps1 -Purge` | `./uninstall.sh --purge` |

Backups (`~/AmikaBackups`) are never deleted by the uninstallers. uv's own Python and its download cache stay too
(other uv projects may use them; `uv python dir` and `uv cache dir` show where). With `TAILSCALE_URL` set, the
uninstallers print `tailscale serve --https=443 off` rather than run it: Tailscale keeps forwarding to the old port
until you do. Options: `-Yes` / `--yes` (no questions; on Windows
the firewall is then left alone unless `-Firewall yes`), `-NoAutostart` / `--no-autostart`, `-NoStart` /
`--no-start`, `-SkipChecks` / `--skip-checks`. On Linux, install.sh writes a systemd user unit
(`amika-bridge.service`) instead of the launchd agent.

**Windows service instead of the Startup shortcut** (starts at boot, before login, and restarts by itself):
`.\install.ps1 -Service` in an Administrator PowerShell. It downloads WinSW 2.14.2 (`WinSW.NET462.exe`, MIT, pinned by
its SHA-256) to `.tools\AmikaBridgeService.exe` and installs the service `AmikaBridge` **under your own Windows
account, not LocalSystem**, so it reads the same `.env`, uv's Python and `%APPDATA%` as you. It asks for your Windows
password once (for a Microsoft account: that account's password, not the PIN); Windows keeps it, and it is removed from
`AmikaBridgeService.xml` right after the install. Without a prompt (scripts): `$env:AMIKA_SERVICE_PASSWORD` and
`-ServiceUser PC\name`. An empty password is refused (Windows would otherwise run the service as the system
account), and after the install the installer reads back the account Windows stored and removes the service unless it
is yours. The Startup shortcut is removed and its Bridge stopped, so only one Bridge runs. After a crash or a stall WinSW
restarts it after 10 s, 30 s, then every 60 s (the count resets after an hour); its own log is
`amika-watch-bridge\logs\AmikaBridgeService.*.log`. WinSW restarts on every exit code, also on 2 (a broken `.env`
or a taken port), so such a problem repeats every 60 s until it is fixed: look in `bridge.log` when the iPhone never
reaches the Bridge. `.\uninstall.ps1` (Administrator) removes it, and also an
older NSSM service from before.

**Stall watchdog.** Every supervisor above restarts a Bridge that exits, but not one that hangs. The Bridge watches its
own event loop: when it has not run for `WATCHDOG_STALL_S` seconds (default 60, `0` turns it off) it logs
`watchdog_stall` and exits with code 3, and start-bridge.bat (retries every code but 2, five times), launchd
(`KeepAlive`), systemd (`Restart=on-failure`) or WinSW (`onfailure`) starts a fresh one.

## Away from home: Tailscale (optional)

At home the iPhone talks to the Bridge over your Wi-Fi. To reach it from anywhere else, Amika uses Tailscale (D-34):
a private network between your own devices, never open to the internet. The installer **never installs Tailscale**
and never makes an account for you.

1. Make a free Tailscale account yourself at <https://tailscale.com> (the free Personal plan; sign in with Google,
   Microsoft, Apple or GitHub). Tailscale, not Amika, holds that account.
2. Install Tailscale on the PC (or Mac) that runs the Bridge and on the iPhone, and sign in to the **same** account
   on both. Turn on MagicDNS and HTTPS Certificates once: <https://login.tailscale.com/admin/dns>.
3. Run the installer again with the Tailscale step: `.\install.ps1 -Tailscale` (Windows) or `./install.sh --tailscale`.
   It runs `tailscale serve --bg 8000` (your `BRIDGE_PORT`) and writes `TAILSCALE_URL=https://<pc>.<tailnet>.ts.net`
   into `.env` (an existing value is kept), then restarts the Bridge if it was running.
4. Pair again (step 9): the QR now offers the LAN address first and the tailnet address after it. The iPhone tries
   them in that order.

Why `tailscale serve` and not `tailscale cert`: the iPhone talks plain HTTP only to LAN addresses (spec 16.13), so the
tailnet address must be HTTPS. The Bridge has no TLS of its own (`uvicorn.run` without certificates in main.py).
`tailscale cert` would add a certificate and key for the Bridge to load, which you would renew and restart by hand
(they are Let's Encrypt certificates, which expire after 90 days). `tailscale serve` handles HTTPS inside Tailscale,
renews its certificate itself, and passes requests to `http://127.0.0.1:8000`. It also tells the Bridge who is asking:
it sets `X-Forwarded-For` to the caller's tailnet address (Tailscale's source: `ipn/ipnlocal/serve.go`), which the
Bridge trusts only from 127.0.0.1, so the LAN-only guard still judges the real caller. It allows
`100.64.0.0/10` and `fd7a:115c:a1e0::/48` and refuses a public address, for example one arriving through Tailscale
Funnel. The pairing page (`/pair`) is never served through it. See it: `tailscale serve status`. Turn it off:
`tailscale serve --https=443 off`, and empty `TAILSCALE_URL` in `.env`.

**Not measured** until it runs on your machine and iPhone: the `tailscale serve` run itself, the first-time HTTPS
prompt, and the iPhone reaching the Bridge over cellular. Only the installer's logic is tested here, against a fake
`tailscale`, along with the address checks.

## Re-signing every 7 days

A free Apple ID's install lasts 7 days. **AltStore and SideStore do not work for Amika:** they cannot install an
Apple Watch app (altstoreio/AltStore#229), so the Watch half would be missing. Use one of these:

**Mac: `resideload.sh` checks daily and re-installs by itself.** Once, from the repo folder:

```bash
AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.yourname ./resideload.sh --install-agent
```

It writes `~/Library/LaunchAgents/com.amika.resideload.plist` (only you can read it: your team ID and prefix live
there, never in git) and launchd runs `./resideload.sh --auto-way`:

- **When:** every day at 12:17 (`StartCalendarInterval`), at each login and once when you install it (`RunAtLoad`).
  launchd runs a calendar job that the Mac slept through when it wakes (Apple's `launchd.plist` manual: unlike cron,
  missed runs while asleep are run on wake, several coalesced into one); a Mac that was switched off runs it at login.
  The old agent (every 518400 seconds, `StartInterval`) could miss day 7: its count paused in sleep and restarted at
  each login. Install the agent again (`--install-agent`) to replace it.
- **What:** while the installed app has more than 48 hours left it does nothing and logs one line
  (`Renewal  not needed: the installed app has 95 h left`). At 48 hours or less (or with no install on record) it
  rebuilds and re-installs, way 1 or 1b by the verdict, and records the new expiry in
  `~/Library/Application Support/AmikaResideload/installed-until`. A run that ends with a `PROBLEM` records nothing,
  so the next day's run tries again. A plain `./resideload.sh` always re-installs.
- **Its PATH:** launchd gives jobs a bare PATH, so the plist lists the folders where `--install-agent` found
  `xcodegen` (also `~/.local/xcodegen/bin`), `pymobiledevice3` (also `~/Library/Python/3.x/bin`, where
  `pip install --user` puts it) and `ideviceinstaller`, then Homebrew's and the system's. Without xcodegen a run
  builds the existing Xcode project, which can be older than `project.yml` after a `git pull`: `--install-agent` says
  so (`note     xcodegen is not found`). Install a tool later? Run `--install-agent` again.

The iPhone must be reachable then: same Wi-Fi, "Connect via network" ticked in Xcode > Window > Devices, unlocked.
Its output goes to `~/Library/Logs/AmikaResideload/resideload.log`, with the new expiry date; look there after the
first run (**not measured**: launchd firing on a real Mac, after sleep or not). Stop it: `./resideload.sh --remove-agent`.

**Windows:** WatchBridge, as in "No Mac (Windows)" near the end, every 7 days (a day early is safest): sign the same
`.ipa` again (download a fresh one if the artifact has expired: Run workflow) and install it over the old one; your
settings and the Bridge key stay because the bundle IDs stay the same.

With a Mac, you can also make a signed `.ipa` yourself (not run here: **not measured**):

```bash
xcodegen
xcodebuild archive -project AmikaWatch.xcodeproj -scheme AmikaPhone -archivePath build/Amika.xcarchive \
  -allowProvisioningUpdates DEVELOPMENT_TEAM=$AMIKA_TEAM_ID AMIKA_BUNDLE_PREFIX=$AMIKA_BUNDLE_PREFIX
cat > build/ExportOptions.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>method</key><string>debugging</string></dict></plist>
EOF
xcodebuild -exportArchive -archivePath build/Amika.xcarchive -exportPath build/ipa \
  -exportOptionsPlist build/ExportOptions.plist -allowProvisioningUpdates
```

(`debugging` is Xcode 15.3+'s name for the old `development` method.) A paid Apple Developer account ($99/year)
makes an install last a year instead.

## When something fails

Every message the scripts print starts with `PROBLEM` and says what to do; here they are with more detail.

**setup-mac.sh**

| Message | Fix |
|---|---|
| `Do not run this with sudo or as root` | Run it as yourself: `./setup-mac.sh`, without `sudo`. |
| `This Terminal runs under Rosetta` | Finder > Applications > Utilities > Terminal > File > Get Info, untick "Open using Rosetta", open a new Terminal window, run it again. |
| `The Bridge installer stopped` | Its last lines are printed above the message, and all of it is in `~/Library/Logs/Amika/bridge-install.log`. The table "install.sh / install.ps1" below explains each. |
| `missing  Ollama is not installed` | Not a failure: do the four steps it prints (download from <https://ollama.com/download/mac>, drag to Applications, open once), then run it again. |
| `waiting  Ollama is not running` | Open Ollama from Applications (a llama appears in the menu bar), then run it again. |
| `'ollama pull ...' did not finish` | Network or a full disk. Run it again: Ollama continues the download. |
| `Xcode  PROBLEM  macOS ... is too old for Xcode 26.3` | Update macOS first (Software Update, the newest Sequoia: 15.6 or newer), then run `./setup-mac.sh --check`. Step 2 above. |
| `Xcode  missing` / `Xcode ... is too old` | Do what its `to do` line says: Xcode 26.3 from Apple's developer downloads on Sequoia, the App Store on Tahoe 26.2+. |
| `Xcode  waiting  ... its tools are not the ones in use yet` | Open Xcode once, then `sudo xcode-select -s /Applications/Xcode.app` (the one command here that needs your password). |
| `iPhone  waiting  Xcode sees none` | Not a failure. Cable in, iPhone unlocked, tap Trust; the Watch shows up through its iPhone. |
| `PROBLEM  the art pack was not used: ...` | The file is damaged or is not Amika's art pack; nothing was changed. Get the zip again and run `./setup-mac.sh --art-pack PATH`. "Her look", in step 1. |
| `Her look  drawn  the drawn face (...)` after the pack was installed | Run `./setup-mac.sh` once more (the Bridge restarts). If `.env` names another `ART_PACK_DIR`, the line says so: set it to the folder the script printed. |
| `iPhone` or `Watch` line says `check` or `PROBLEM` | "When Xcode refuses your iPhone or Watch", in step 2. |
| `her brain's ears and stock voice did not install on this Mac` | Their packages have no build for this Mac yet (Intel: PyTorch). She answers typed messages; `~/Library/Logs/Amika/setup.log` has pip's reason; every later run tries again. |
| `git is missing` | `xcode-select --install` (Apple's command-line tools; Xcode from step 2 also brings git), then run it again. |
| `Could not download OpenAmika from github.com` / `uv could not download Python 3.11` | No internet. Run it again when online; `~/Library/Logs/Amika/setup.log` has the detail. |
| `OpenAmika's voice installer reported a failed step` | Its own summary above lists each step with its fix (`!!` lines). Running `./setup-mac.sh` again repairs what is missing. |
| `waiting  her voice was not downloaded` | You did not type `yes` to her license, or the download failed. Amika works with the stock voice; run it again to be asked again. |
| `Her brain  waiting  not in this copy of the folder yet` | The `amika-brain` folder has not reached your copy: `git pull`, then run it again. |
| `Her brain  starting` / `Her voice  starting` for more than a few minutes | `~/Library/Logs/Amika/brain.log` and `voice.log` say why. Restart one: `launchctl kickstart -k gui/$(id -u)/com.amika.brain` (or `com.amika.voice`). |
| `Option A (real OpenAmika) is not installed` | A working smaller brain is not touched and keeps running (or it is installed now), and the 27B model is not downloaded. OpenAmika's installer runs only in a Terminal window (`./setup-mac.sh --tier a`, without `--yes`); if it ran and failed, its own summary above says which step. |
| `her brain does not answer yet, so the Bridge keeps its canned replies` | Her brain is still loading. Run `./setup-mac.sh` again in a minute: it connects the Bridge to her as soon as she answers. `~/Library/Logs/Amika/brain.log` if she never does. |
| `config.json names ...: that is a cloud model` | This project uses free models that run on your Mac. Put a local model name in `~/Library/Application Support/AmikaBrain/config.json` (or delete the `model` line), then run it again. |
| `--check only looks and changes nothing` | Run `--uninstall` or `--keep-awake` without `--check`. |
| `Option A (real OpenAmika) cannot run here` / `B-hybrid cannot run here` | The sentence after it says what this Mac lacks. Run `./setup-mac.sh` without `--tier`. |
| `launchctl could not load ...` | `plutil -lint` on the file it names; `./setup-mac.sh --uninstall`, then `./setup-mac.sh` again. |

**install.sh / install.ps1**

| Message | Fix |
|---|---|
| `Could not download uv from github.com` / `Could not download WinSW from github.com` | No internet, or a proxy blocks github.com. Run the installer again once online. |
| `The downloaded uv does not match its pinned SHA-256` / `The downloaded WinSW does not match its pinned SHA-256` | The file is not the release the installer was written for (a broken download, a proxy rewriting it, or tampering). Nothing was installed or run. Try again later; if it repeats, report it with the hash it printed. |
| `The uv archive had no uv program in it` | Same as a hash mismatch that slipped by: delete `.tools` and run the installer again. |
| `No uv build for this system` | uv publishes builds for Windows (x64, ARM64), macOS (Apple silicon, Intel) and Linux (x64, ARM64). Elsewhere, install uv 0.13.10 yourself and point the installer at it: `AMIKA_UV=/path/to/uv ./install.sh` (Windows: `$env:AMIKA_UV='C:\...\uv.exe'`). |
| `uv sync failed` | Usually no internet (uv downloads Python and the packages the first time). If it says the lockfile needs updating, `pyproject.toml` and `uv.lock` disagree in your clone: `git status`, `git checkout -- pyproject.toml uv.lock`, run again. |
| `uv sync finished but there is no .venv` | Delete the `.venv` folder (an old one made by `python -m venv`) and run the installer again. |
| `Could not write .env` / `No .env.example in ...` | Run the script from inside `amika-watch-bridge` of a full clone; check you can write to that folder. |
| `Port 8000 in use by X, change BRIDGE_PORT in .env` | Stop X, or put another port in `.env` (`BRIDGE_PORT=8010`) and the same port in the iPhone's Settings, then run the installer again. |
| `The Bridge did not answer on /health.` | Its own message says why: Windows, the minimized "Amika Bridge" window (or `%APPDATA%\AmikaBridge\logs\bridge.log`); Mac, `~/Library/Logs/AmikaBridge/launchd.log`; Linux, `journalctl --user -u amika-bridge`. A bad `.env` lists every problem at once. |
| `The backup failed, so nothing was updated.` | `--upgrade` / `-Upgrade` backs up before `git pull`. Fix what backup.sh / backup.bat said (disk full, `BACKUP_DIR` not writable), then upgrade again. |
| `git pull failed` | Local changes in the clone (`git status`; keep `.env`, it is not tracked) or no network. Nothing else was changed. |
| `Tailscale was not set up` | Only with `--tailscale` / `-Tailscale`; the lines above it say why. **not connected (NeedsLogin / Stopped)**: open Tailscale, sign in, turn it on. **no MagicDNS name**: turn on MagicDNS at login.tailscale.com/admin/dns. **tailscale serve failed**: on Linux, `sudo tailscale set --operator=$USER` once; elsewhere follow the link it printed to turn on HTTPS. **BRIDGE_HOST is ...**: set `BRIDGE_HOST=0.0.0.0` (serve connects to 127.0.0.1). The Bridge still works at home meanwhile. |
| `not set  Tailscale is not installed` | Not a problem: Tailscale is optional. "Away from home" above says how to add it. |
| `The folder path contains a pipe or an ampersand character` | Mac/Linux only: move the clone to a folder whose path has neither. |
| `A Windows service needs an Administrator prompt` | Only with `-Service`: open PowerShell with "Run as administrator", or drop `-Service` for the Startup shortcut. |
| `An older AmikaBridge service (NSSM) is installed` | Run `.\uninstall.ps1` in the Administrator prompt (it removes the NSSM service), then `.\install.ps1 -Service`. |
| `The service runs as your Windows account and needs its password` | `-Service -Yes` cannot ask: drop `-Yes`, or set `$env:AMIKA_SERVICE_PASSWORD` for that one run. |
| `No password given, so no service was installed` | You closed the password box. Run again and type your Windows password, or use the Startup shortcut (no `-Service`). |
| `The password was empty` / `No password for the service account` | Windows cannot run a service as an account without a password, and without one the service would run as the system account, which the installer refuses. Give your Windows account a password (Settings > Accounts > Sign-in options), or use the Startup shortcut (no `-Service`). |
| `The AmikaBridge service runs as ..., a Windows system account` / `-ServiceUser ... is a Windows system account` | The service must run as your own account, never LocalSystem, LocalService or NetworkService. Run `.\uninstall.ps1` in the Administrator prompt, then `.\install.ps1 -Service` again. |
| `The AmikaBridge service runs as ..., not ...` | It was installed for another account. Pass that account with `-ServiceUser`, or run `.\uninstall.ps1` and then `.\install.ps1 -Service` as yourself. |
| `The service was installed as '...', not ...` | Windows stored a different account than asked for, so the installer removed the service again. Check the `-ServiceUser` spelling (`PC\name`), then run again. |
| `WinSW could not install the service` | Usually a wrong password (a Microsoft account wants its account password, not the PIN). Nothing else changed; run again. |
| `not set  adding a firewall rule needs an Administrator prompt` | Run the two `New-NetFirewallRule` lines it printed in an Administrator PowerShell. |
| `not set  no systemd user session here` | Linux without systemd: start it yourself (`.venv/bin/python main.py`); the installer started it this time. |
| Windows: "running scripts is disabled on this system" | Use `powershell -ExecutionPolicy Bypass -File .\install.ps1` (applies to that one run only). |
| `missing  OpenAmika ...: nothing answers at http://127.0.0.1:5202` | OpenAmika (or that one service) is not running on this PC. With `OPENAMIKA_MODE=mock` Amika still answers with canned replies; start OpenAmika and set `OPENAMIKA_MODE=live`. If OpenAmika uses other ports, set `OPENAMIKA_BRAIN_URL` etc. in `.env`. |
| `missing  Ollama: Ollama is not installed` / `not answering` / `... is not pulled` | Install Ollama, start it (`ollama serve`), and run the `ollama pull` it printed. Without it the digest still works; every thread stays NEEDS REPLY. |
| `... is an Ollama cloud model; only free local models are allowed` | Set `OLLAMA_MODEL` to a local model (e.g. `qwen2.5:3b`) and pull it. |
| iPhone cannot reach the Bridge although `/health` is fine on the PC | Firewall (step 6), same Wi-Fi, no VPN on the phone: README "Finding the Bridge" has the whole list. |

**resideload.sh**

| Message | Fix |
|---|---|
| `This needs a Mac with Xcode` | Run it on the Mac. The apps cannot be built on Windows or Linux. |
| `Xcode is missing` | `./setup-mac.sh --check` says which Xcode this Mac can run and where to get it (step 2). Open it once (it installs its components), then `sudo xcode-select -s /Applications/Xcode.app`. |
| `PROBLEM  Xcode did not build Amika` / `did not install Amika for this iPhone` | Xcode's own `error:` lines are above it, with the Xcode and iOS versions. A version it calls unsupported: "When Xcode refuses your iPhone or Watch", in step 2. Anything else: the rows below. |
| `xcodegen is missing` | `brew install xcodegen` |
| `No team: set AMIKA_TEAM_ID` / `AMIKA_TEAM_ID must be 10 capital letters or digits` | Xcode > Settings > Accounts > your Apple ID: the Team ID (10 characters, not your email). Put `export AMIKA_TEAM_ID=...` in `~/.zshrc` so you don't retype it; never commit it. |
| `Set AMIKA_BUNDLE_PREFIX to a prefix of your own` / `AMIKA_BUNDLE_PREFIX must look like com.yourname` | A prefix of your own, e.g. `com.yourname123`, the same every week (a new one makes a second app). |
| `No iPhone found.` | Cable in, iPhone unlocked, tap Trust, Developer Mode on (Settings > Privacy & Security > Developer Mode, then restart the iPhone). |
| `More than one iPhone is connected.` | `AMIKA_DEVICE_ID=<udid> ./resideload.sh` with the udid it listed. |
| xcodebuild: "No Account for Team" / "No profiles for ..." | Sign in to your Apple ID in Xcode > Settings > Accounts, then run again (`-allowProvisioningUpdates` makes the profile). |
| xcodebuild: "maximum App ID limit" or "3 apps" | A free Apple ID may register 10 App IDs per 7 days and have 3 sideloaded apps at once. Keep the same prefix; remove other sideloaded apps; or wait. |
| devicectl install fails, or the app will not open: "Untrusted Developer" | iPhone: Settings > General > VPN & Device Management > your Apple ID > Trust. |
| `launchctl could not load` | `--install-agent` only: `launchctl list | grep amika` and `plutil -lint ~/Library/LaunchAgents/com.amika.resideload.plist`; remove it with `--remove-agent` and install again. |
| `iPhone app expiry: could not read the profile` | The app is installed; only the date could not be read. Xcode > Window > Devices and Simulators shows it. |

### When Amika crashes or freezes on the iPhone or Watch: her logs on the Mac

No crash service is in the apps (no Sentry, Crashlytics or similar: nothing is sent anywhere by itself). Two ways to
see what happened, both staying on your own devices:

**On the iPhone (a TestFlight or sideloaded build): Settings > About > Developer (Developer tools on) > Debug Info > Crashes and Hangs.** Apple's MetricKit hands the iPhone app its crash, freeze
(hang), slow-start, CPU and disk-write reports, usually within a day. They are listed there in plain words. **Share
Diagnostics** hands them (the words and Apple's raw reports) to the share sheet, to AirDrop to your Mac for example;
**Delete Diagnostics** removes them, and Delete All My Data does too. MetricKit has no watchOS version, so the Watch
shows none: its crash reports come to the Mac through the iPhone, below.

**On the Mac: `tools/device_logs.py`**, with the iPhone plugged in (or paired over Wi-Fi), unlocked and trusting the
Mac. It uses pymobiledevice3, the installer resideload.sh uses (`python3 -m pip install --user pymobiledevice3`), and
only reads from the iPhone.

```sh
cd ~/Amika-Watch
AMIKA_BUNDLE_PREFIX=com.yourname tools/device_logs.py crashes   # her crash reports, iPhone and Watch
AMIKA_BUNDLE_PREFIX=com.yourname tools/device_logs.py follow    # her live log lines from the iPhone; Ctrl+C stops
```

- `crashes` saves Amika's crash reports to `~/AmikaLogs/crashes/<date>/iphone-...ips` and `watch-...ips`. Only hers
  (her apps' names and bundle ids). The Watch's reach the iPhone when the two sync, so a Watch crash can take a while
  to show. A report already saved is skipped; `--erase` also removes the pulled reports from the iPhone.
- `follow` keeps only her lines and appends them to `~/AmikaLogs/logs/amika-<date>.log` (a new file each day).
  The Watch's live log does not come through the iPhone this way: open Console.app on the Mac and pick the Watch.
- `--out` picks another folder, `--udid` another iPhone; `--prefix` replaces `AMIKA_BUNDLE_PREFIX`.
- Open a `.ips` file in Console.app or Xcode to read it. Send one to whoever helps you only if you choose to.

Checked here only with a stand-in for pymobiledevice3 (its 11.69.1 command line accepted every call the tool makes);
not yet run against a real iPhone or Watch.

## Free Apple ID with your Mac: WatchBridge

**The quick way: [QUICKSTART.md](QUICKSTART.md).** One line pasted into Terminal (`install-amika.sh`) does steps 2
and 5 below and opens WatchBridge with the app ready to choose; what is left is what Apple and WatchBridge require
(sign in, Developer Mode, Trust). The steps below are the same path by hand, with the reasons.

The path for the setup Amika is built for now (D-402: a free Apple ID first, a paid Apple Developer account later):
an Intel Mac (2019 MacBook Pro, macOS Sequoia 15.4, Xcode 26.3 at most: F-mac-01), an iPhone 17 Pro Max on iOS 27.2.1
and an Apple Watch. Xcode 27 runs only on Apple silicon, and whether Xcode 26.3 can install onto iOS 27.2.1 is
**not measured**, so this path does not build on the Mac at all: CI builds the app, and WatchBridge signs it with
your free Apple ID and installs the iPhone app and the Watch app. **The Mac Bridge stays optional:** Amika runs on
the iPhone and Watch alone (her mind, voice and crisis screen are on the iPhone); pair a Mac later if you want her
bigger brain.

**Every step below is "not measured on iOS 27":** nobody has run it on iOS 27.2.1 yet. What was read, not measured:
WatchBridge 0.1.8's README and releases, and its signing code (`vendor/isideload` at tag v0.1.8: it signs each part
with what your free team's profile allows, not with the app's own list; see "What a free Apple ID leaves out" below).

1. **A spare Apple ID, once.** Make a new Apple ID used only for this (not your main one): WatchBridge asks for its
   password and is a third-party tool. Sign in with it once at <https://developer.apple.com/account> and accept the
   Apple Developer Agreement: without that, signing fails with error **-22411**. It costs nothing; it never becomes a
   paid account by itself.
2. **WatchBridge on the Mac.** From <https://github.com/AdminZachary/WatchBridge/releases> (MIT, v0.1.8), download
   **WatchBridge-0.1.8-x86_64.dmg** (Intel; macOS 11 or newer; no Xcode needed). It is signed ad hoc, not notarized,
   so macOS refuses it the first time: System Settings > Privacy & Security > **Open Anyway**, once. Use only the
   release you checked on that page.
3. **Developer Mode on the iPhone.** Connect the iPhone to the Mac with a USB cable, unlock it, tap **Trust**. Then
   Settings > Privacy & Security > **Developer Mode** > on; the iPhone restarts and asks once more. (The switch only
   appears after a developer tool has seen the iPhone: if it is missing, let WatchBridge see the iPhone first.)
4. **Developer Mode on the Watch.** WatchBridge's Watch preparation needs the USB cable to the iPhone and exactly one
   paired Watch. On the Watch: Settings > Privacy & Security > **Developer Mode** > on (it restarts). After this
   first USB setup WatchBridge works over Wi-Fi.
5. **Get the app.** On GitHub: the repo > Actions > **IPA** > the newest green run (or **Run workflow**; the
   repository's prefix `com.amika26698` is random and holds nothing of yours, and it stays the same every week so
   your settings survive a re-sign). Under Artifacts, download **Amika-unsigned-ipa** (sign in to GitHub) and unzip
   it: `Amika-unsigned.ipa`. It holds the iPhone app with the Watch app, widgets and complication inside, her voice,
   and the crisis screen; the run checked every model file's SHA-256 and its size (the run's summary lists each
   part). It never holds her private art (D-009).
6. **Sign and install.** In WatchBridge: sign in with the spare Apple ID, choose `Amika-unsigned.ipa`. It checks
   that the file holds the iPhone app and `Watch/*.app`, re-signs it, installs the iPhone app, then the Watch app.
   If the Watch app does not appear: the Watch app on the iPhone > Available Apps > Amika > Install.
7. **Trust it.** On the iPhone: Settings > General > **VPN & Device Management** > your spare Apple ID > **Trust**.
   (The Watch app follows the iPhone's trust.)
8. **First launch, no Mac Bridge.** Open Amika: she answers "lite" until her mind is on the iPhone. Settings > Her
   Mind > **Her mind on this iPhone** shows its size (about 2.5 GB) and licence before anything downloads; it
   downloads over Wi-Fi only unless you switch on cellular, once, and stays on the iPhone. Pairing a Mac Bridge is
   not needed.
9. **Every 7 days.** A free Apple ID's install lasts 7 days and 3 apps at once. Re-sign with WatchBridge a day
   early: it renews before the 7 days when it runs (its "start at login" is Windows-only, so open it on the Mac at
   least once a week). Use the same `.ipa` prefix every time: your settings and her memory stay.

### What a free Apple ID leaves out

WatchBridge signs every part with the entitlements your free team's profile grants and drops the rest (read in its
code, not measured on a device). Apple's capability table (developer.apple.com/help/account/reference/
supported-capabilities-ios, read 2026-12-05) lists App Groups and HealthKit for the free "Apple Developer"
membership; it has no row for the increased memory limit, and "Increased Debugging Memory Limit" is paid only. So:

- **The increased memory limit is probably missing.** The app does not depend on it (its pocket policy reads what
  was signed; nothing it decides uses that one), but iOS then gives the app its default memory ceiling: whether her
  2.5 GB mind fits under it on the iPhone 17 Pro Max is **not measured**. If she is closed by iOS while thinking, say
  so: the fallback is her lite replies.
- **If her mind can't load, she answers with Lite, and the Lab says why.** Nothing is lost; her memory and voice stay
  on the phone either way.
- **The App Group is renamed.** WatchBridge registers one group, `group.<the app's bundle ID>.<your team ID>`, not
  the `group.com.amika26698.amikawatch` the app is built with. The app, the widgets, the Watch app and the
  complication each read the granted name from their own signed profile (AmikaCore AppGroupResolver, through
  PetStore.groupID), so they share the renamed group (tested on made-up profiles; **not measured** on your devices).
  If a part's profile has no group, it keeps working with its own storage and the complication shows Amika with
  "no digest yet".
- **HealthKit** is in the free table; the apps do not read health data yet.

### The one-hour checklist (Mac + WatchBridge)

Until every box is ticked on your own iPhone and Watch, this path is "candidate":

- [ ] The spare Apple ID accepted the agreement (no -22411).
- [ ] WatchBridge opens after "Open Anyway"; note the macOS version.
- [ ] Developer Mode is on, on the iPhone and on the Watch.
- [ ] The `.ipa` came from a green IPA run (note its run id); never re-publish a signed `.ipa`.
- [ ] WatchBridge installs the iPhone app, then the Watch app; the Watch app launches.
- [ ] Trust in VPN & Device Management; the iPhone app opens with no Mac Bridge and answers "lite".
- [ ] Her voice speaks with no Bridge (Settings > Her Mind > Lite Amika: "In the app").
- [ ] Her mind's screen shows about 2.5 GB, its licence and Wi-Fi only; the download finishes (note how long) and
      she answers with her mind; note whether iOS closes the app while she thinks.
- [ ] The complication shows up on a watch face; note whether it shows counts or "no digest yet".
- [ ] The expiry is 7 days (VPN & Device Management); a re-sign a day early keeps your settings and her mind.

Tell the session that helps you which boxes passed; a failed box is the next thing to fix.

## Alternatives: without a Mac, or with a Windows PC

Everything above is for a Mac. The two sections below are the earlier paths, kept for a Windows PC that runs
OpenAmika (spec 17.4 as first written) and for installing the apps without a Mac. In them, "the PC" is that Windows
PC.

What was checked: the scripts' logic is tested on Linux (`tests/test_install_*.py`: install.sh and uninstall.sh run
for real in a temp folder, resideload.sh against fake Xcode tools), and the CI jobs `install-windows` and
`install-macos` run install.ps1 / install.sh for real on GitHub's clean Windows and macOS machines (start the Bridge,
`/health` 200, 401 without the key, second run changes nothing, uninstall removes the autostart). Not measured: a
run on your own PC or Mac, a real build and install on a real iPhone with a free Apple ID, the CI-built `.ipa`
signed with WatchBridge, the WinSW service under a
real Windows account with a Microsoft-account password, the daily resideload agent firing (after sleep, too), and WatchBridge.

### No Mac (Windows): the app built by CI

This is the main path when you have no Mac (D-019: CI is the Mac). It is **a candidate, not tested with Amika**:
nobody has installed the CI-built app with WatchBridge on a real iPhone and Watch yet (**not measured**). Until the
checklist below passes on your devices, treat it as an experiment.

1. **Get the app.** On GitHub: the repo > Actions > **IPA** > the newest green run (it builds on every push to `main`;
   none recent, or older than 7 days: **Run workflow**, optionally with your own bundle prefix, e.g. `com.amika4821`,
   or set it once as the repository variable `AMIKA_BUNDLE_PREFIX` under Settings > Secrets and variables > Actions >
   Variables). The artifact is public and shows the prefix in its bundle IDs: pick one that is **not your real name**.
   Under Artifacts, download **Amika-unsigned-ipa** (GitHub asks you to be signed in) and unzip it:
   `Amika-unsigned.ipa`. It is unsigned: it holds the iPhone app with the Watch app, the widgets and the complication
   inside, and the run's log lists every file in it and checks them (`.github/scripts/check_ipa.py`).
   **It is public:** on a public repo anyone can download that artifact. It holds only this open-source app as built
   from the repo: no API key, no Apple team ID, no signing identity, no private art (D-009).
2. **Amika's own art:** CI-built apps never contain it (it is private, D-009). Put the art tools' output in the
   Bridge's `ART_PACK_DIR` (default `art/out/alive`): the iPhone downloads it from the Bridge and passes the Watch its
   part; see docs/ALIVE.md, ["Art from your PC"](ALIVE.md#art-from-your-pc) (that work is on its way from the alive
   session; **not measured** on a device). Without it, or until it lands, **the CI-built app shows the drawn face**.
3. **Sign and install with WatchBridge** (<https://github.com/AdminZachary/WatchBridge>, MIT, v0.1.8): it signs an
   iPhone app *with* its Watch app from Windows with a free Apple ID and installs it over USB. Its README has the steps.
   **Use a separate Apple ID made only for sideloading, not your main one.** WatchBridge asks for that Apple ID's
   password, and it is a third-party tool, not signed (Windows SmartScreen warns about it): whatever you type there,
   assume the tool could keep. A spare Apple ID costs nothing and holds nothing of yours. Its free signing lasts 7 days
   and allows 3 sideloaded apps at once.
4. **Re-sign every 7 days** from Windows the same way (a day early is safest): "Re-signing every 7 days" below.
5. Then the Bridge and pairing: steps 1-6 and 9-10 of "Windows PC: the path, in steps" below.

The one-hour test, on your own iPhone and Watch; until every box is ticked, WatchBridge stays "candidate":

- [ ] Use an `.ipa` built with **your own** `AMIKA_BUNDLE_PREFIX` (step 1). Never re-publish a signed `.ipa` or
      upload it anywhere.
- [ ] Windows SmartScreen warns about WatchBridge (it is not signed): note it; continue only with the release you
      checked on GitHub.
- [ ] It signs with the separate free Apple ID (note whether it wants the password or an app-specific password).
- [ ] The nested Watch app and widget extension are signed too: the Watch app appears in the iPhone's Watch app >
      Available Apps > Amika, installs, and launches on the Watch.
- [ ] The complication shows up on a watch face.
- [ ] The App Group is shared: Amika's pet/mood on the complication matches the iPhone app after a sync.
- [ ] The expiry is 7 days (Settings > General > VPN & Device Management), and a re-sign a day later keeps your
      settings and the Bridge key (same bundle IDs).
- [ ] One Watch only: it is tested with one paired Watch.

If every box is ticked, the Windows path works; tell us so it can move out of "candidate". If one fails, the Mac
path ("Re-signing every 7 days") is the fallback, with a borrowed or rented Mac.

### Windows PC: the path, in steps

1. **OpenAmika** on the PC, installed and running as its own instructions say. Amika works without it too (canned
   replies, `OPENAMIKA_MODE=mock`), so you can do the rest first.
2. **Ollama** (free, optional, <https://ollama.com>) for sorting your mail. The installer only checks it and prints
   the `ollama pull` command; it never downloads a model by itself. Only free local models (no cloud models).
   One optional model can be fetched on request, on a Mac or Linux: `cd amika-watch-bridge && ./install.sh --guard`
   downloads the crisis guard model (5.1 GB, SHA-256 checked) into Ollama. The crisis card works without it, from a
   list of explicit phrases; the model also catches indirect lines, and can be too slow to help on a laptop without
   a graphics chip or much memory (docs/CRISIS.md, "Will it fit on a Mac laptop?").
3. **Nothing to install for Python.** The installer downloads uv (<https://github.com/astral-sh/uv>, one pinned
   release, its SHA-256 checked, into `amika-watch-bridge/.tools/`), and uv installs its own Python (the version in
   `.python-version`, 3.12 or newer) without touching any Python you already have. You need `git` and an internet
   connection for the first run.
4. **Get the code:** `git clone https://github.com/Nubi305/Amika-Watch.git`, then open the `amika-watch-bridge` folder.
5. **Install the Bridge:**
   - Windows (PowerShell in that folder): `powershell -ExecutionPolicy Bypass -File .\install.ps1`
   - Mac: `./install.sh`

   It gets uv, lets uv build `.venv` exactly as `uv.lock` says (every package checked against its hash), writes
   `.env` with a fresh random key (only you
   can read it), checks the port, sets the Bridge to start when you log in, starts it, and reports what it found:
   each of OpenAmika's services (brain :5202, speech :53000, voice :8002, vision :8014) and Ollama as
   `ok`, `missing` or `not checked`.
6. **Firewall.** Windows: the installer asks before it adds a rule, and the rule is for **Private** networks only
   (never Public). Say yes in an Administrator PowerShell, or run the command it prints there later. Your home Wi-Fi
   must be a Private network in Windows. Mac: the installer prints the one manual step (System Settings > Network >
   Firewall > Options > add the Python it names > Allow incoming connections). Never forward the port on your router.
   Away from home: Tailscale (optional, next to "Upkeep" below), never a router port.
7. **No Mac:** skip steps 7 and 8; "No Mac (Windows)" above puts the apps on the iPhone and Watch. **With a Mac:**
   build the apps once: `docs/BUILD_ON_MAC.md` (Xcode, `xcodegen`), or straight to step 8.
8. **With a Mac: put the apps on the iPhone and Watch** (free Apple ID, lasts 7 days): from the repo folder, with the
   iPhone connected and unlocked:

   ```bash
   AMIKA_TEAM_ID=ABCDE12345 AMIKA_BUNDLE_PREFIX=com.yourname ./resideload.sh
   ```

   Team ID: Xcode > Settings > Accounts > your Apple ID. Pick any prefix that is yours and keep it every week. It
   prints when the app expires. The first time, the iPhone asks you to trust the developer: Settings > General >
   VPN & Device Management > your Apple ID > Trust. The Watch app installs from the iPhone (if not: Watch app on the
   iPhone > Available Apps > Amika > Install).
9. **Pair the iPhone with the Bridge.** At its end the installer prints a QR code (or, on a Bridge without QR pairing,
   the address and key). On the iPhone: Amika > Settings > Pair Bridge, scan it. A new code any time:
   <http://localhost:8000/pair> in a browser on the PC, or `.venv/bin/python main.py --pair`.
10. **Amika for real:** in `.env`, `OPENAMIKA_MODE=live` once OpenAmika runs; mail: README "Messages"; vision:
    README "Vision for Look". The Bridge re-reads keys by itself; for other settings restart it (step "Stop").

**Every 7 days:** sign and install again (Windows: WatchBridge; Mac: `./resideload.sh`), a day early is safest.
Settings and the Bridge key stay.

