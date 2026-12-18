# iphone-cli (`iph`): vetting report and recommendation

For the lead, from phone-eyes (docs/briefs/phone-eyes.md step 1). **Nothing was installed, built or run.** I read the
source of HyunSeob/iphone-cli at tag **v0.1.17** (commit `a614a2c7d4a56486157457bfe466f3c6a76b7a64`, 2026-12-14),
cloned shallowly into a scratch folder outside the repository. Each claim below cites the file and line I read. A
claim I could not check says so. Paths are relative to that repository.

## What it can do on iOS 27

It reaches the phone through CoreDevice services over a RemoteXPC (RSD) tunnel, using the `idevice` crate. It does not
use AFC, house_arrest or installation_proxy: a search of `src/` for `afc`, `house_arrest`, `installation_proxy` and
`uninstall` found nothing.

| Need | How iph does it | Reads or acts |
|---|---|---|
| Screenshot | `iph screenshot -o file.png`, ScreenCaptureService `take_screenshot` (`src/device/session.rs:1091-1097`). Writes to any path given and creates folders (`src/actions.rs:1460-1469`) | reads |
| Which app is in front | No call of its own. The first entry of `apps` in an accessibility read (`iph read`, `src/ax/tree.rs:379-393`, `src/actions.rs:665`), from `com.apple.accessibility.axAuditDaemon.remoteAXService` (`src/device/ax.rs:37`). **The same read returns all text on the screen.** A locked phone shows as `phone_locked: true` on a failed read (`src/device/session.rs:676`) | reads |
| List apps | `iph apps`, CoreDevice appservice (`session.rs:1100-1114`) | reads |
| Launch an app | `iph launch <name or bundle id> [--restart] [--env] [-- args]` (`src/actions.rs:1403-1415`) | acts |
| Tap, swipe, pinch, scroll, type, keys, Home/Lock/volume buttons | HID services (`src/device/input.rs:21-29`). `type` pastes through the phone's clipboard and then tries to put it back (`src/actions.rs:1521-1564`) | acts: full control of an unlocked phone |
| Logs | `iph syslog start/read/stop`, `os_trace_relay` (`src/syslog.rs:23-27`). Kept in memory unless `-o` is given | reads (system-wide log) |
| Screen recording | `iph record`, `startmediastream` (`src/device/media.rs:28`). Shows the phone's screen-sharing indicator | reads |
| Files | none: no AFC or house_arrest in the source | — |
| Do Not Disturb | drives Control Center by taps (`src/dnd.rs:9-12`) | acts |
| Scripts and batches | QuickJS with no file system, network or modules (`src/script.rs:256-258`). It can call any iph command (`script.rs:266-280`) | acts |
| MCP server | stdio only (`src/mcp.rs:418-440`). `iph mcp --tools read,screenshot` limits the tools offered and refuses the rest (`src/main.rs:199-203`, `src/mcp.rs:324-395`) | either |

**Side effects nobody asked for:**
- When accessibility reads keep coming back empty, the daemon sends SIGABRT and then SIGKILL to the phone's `axauditd`
  (`session.rs:505-527`). The phone keeps a crash report each time. This is on by default:
  `[daemon] restart_accessibility = true` (`src/config.rs:72`). It can be turned off in `~/.config/iph/config.toml`.
- `iph doctor` opens and scrolls Settings unless given `--no-touch-test`. With `--fix-wifi` it sets the lockdown keys
  `EnableWifiConnections` and `EnableWifiDebugging` (`src/device/wifi.rs:131`).

## What it needs

- **Pairing:** a normal USB "Trust This Computer". It reads Apple's pairing record through usbmuxd
  (`src/device/conn.rs:381`) and never writes `/var/db/lockdown`. `iph connect`, used for Wi-Fi through a VPN, adds a
  RemotePairing host labelled "iphone-cli". It stores that pairing in `~/Library/Application Support/iph/<UDID>.rppair`
  with mode 0600 (`conn.rs:31`, `src/device/remote.rs:64-90`, `src/paths.rs:115-140`).
- **Developer Mode:** required (`src/doctor.rs:428-455`). `iph doctor` can make the switch appear (`doctor.rs:434`).
  The person turns it on.
- **Developer disk image (DDI):** required for the accessibility, display and input services.
  - It uses Xcode's copy when there is one (`src/ddi.rs:35-42`).
  - It also fetches five files from `raw.githubusercontent.com/doronz88/DeveloperDiskImage` at pinned commit
    `a1020f81…` and checks each against a pinned SHA-256 (`ddi.rs:22-32`, `68-84`).
  - It fetches them even when Xcode's copy exists (`ddi.rs:99-105`).
  - Only `iph doctor` / `iph setup` installs the DDI (`doctor.rs:578`). The README says automatic mounting is untested
    (`README.md:429`).
- **Wi-Fi:** optional. It browses mDNS `_remotepairing._tcp.local.` and advertises nothing
  (`src/device/remote_endpoint.rs:52`).
- **Privileges:** none. The tunnel is a userspace TCP stack (vendored jktcp, `src/tcp/`), with no root, utun or sudo
  (`conn.rs:1-6`).
- **Resident process:**
  - The first call starts `iph daemon`, detached (`src/client.rs:64-82`). It exits after 30 idle minutes
    (`src/config.rs:68-74`).
  - It listens on a Unix socket, `~/Library/Application Support/iph/<UDID>.sock`, mode 0600 (`src/ipc.rs:31-36`).
    There is no TCP listener outside tests.
  - **There is no authentication beyond the file mode:** any process running as the same macOS user can send it any
    command.
- **Files it writes:**
  - `~/Library/Application Support/iph/`: the socket, pid, a log of command names and outcome codes
    (`daemon.rs:199`), `events/*.jsonl`, the DDI cache and recordings.
  - `~/.config/iph/config.toml` and `scripts/` (`paths.rs:14-88`).
  - The phone's UDID is in those file names and in the events log (`src/events.rs:28-37`).

## Every network call it makes

- **No telemetry, no update check, no crash reporting.**
  - The only URL in `src/` is the DDI fetch above.
  - `Cargo.lock` has no HTTP client crate (no reqwest, ureq, hyper or curl crate) and nothing like sentry or analytics.
  - I grepped `src/` for http, update, github, telemetry and analytics.
  - `idevice 0.1.68` brings rustls and webpki-roots for its own TLS.
- **DDI download.**
  - Fires only during `iph doctor` / `iph setup`, when the phone lacks the DDI and the cache is not valid. It is a
    plain GET.
  - There is no switch to turn it off. To avoid it: don't run `doctor`/`setup`, or mount the DDI with Xcode first.
- **Apple's signing server (TSS).** Mounting a personalised DDI asks Apple to sign it for this phone. That request
  carries the phone's ECID and board data. Xcode does the same, and there is no way around it if the DDI is needed.
  The request is inside the `idevice` crate, which is not vendored, so I could not read its exact URL: **not checked**.
- **`iph diagnose`** sends nothing. It writes a local file the person may attach to a bug report. That file holds the
  UDID, network interfaces, VPN names, routes and macOS log excerpts (`src/diagnose.rs:250-283`): never attach it here.
- **`install.sh`.**
  - It downloads `iph-macos-universal.tar.gz` and its `.sha256` from GitHub releases, `latest` unless `IPH_VERSION` is
    set (`install.sh:20-31`).
  - The checksum comes from the same release as the binary, so it catches corruption, not tampering.
  - It removes macOS's quarantine flag (`install.sh:43`).

## Licence and how it is built

- **Licences:**
  - The crate is MIT, © HyunSeob (`LICENSE`, `Cargo.toml`).
  - `src/device/input.rs` is adapted from idevice's example: MIT, © Jackson Coxson (`LICENSE.idevice`).
  - `src/tcp/` is vendored jktcp 0.1.8: MIT (`LICENSE.jktcp`, `src/tcp/mod.rs:3-7`).
  - MIT is compatible with this project. If we ever ship it, THIRD_PARTY_NOTICES.md lists it. We don't plan to: it is
    a Mac-side dev tool.
- **Releases** (`.github/workflows/release.yml`):
  - Every merge to main that touches `src/` bumps the patch version and publishes a release (`release.yml:1-7`,
    `96-177`).
  - Release binaries are a macOS universal build and Windows x86_64.
  - Signing is **ad-hoc codesign only**: no Developer ID, no notarisation (`release.yml:210`), and no build
    attestation.
- **Building from source:**
  - The release itself builds with `cargo build --locked` (`release.yml:199-201`). A pinned tag with its committed
    `Cargo.lock` should build the same way.
  - Edition 2024 with let-chains means Rust 1.88 or newer. That is my reading: there is no `rust-version` field.
  - `idevice` is pinned exactly (`=0.1.68`).

## Risks

- **To the phone, from iph as it is:**
  - While the phone is unlocked, iph has full control of it: taps, typing, Home and Lock. The README says it "does not
    judge what it presses" (`README.md:249`).
  - It can read all text on screen and the system log, overwrite the clipboard, launch apps with any arguments, kill
    `axauditd`, mount the DDI, flip the Wi-Fi debugging keys and add a pairing.
  - It cannot install or remove apps, and it has no file access.
- **To the phone, from a bug or a malicious update:** the same as above, plus anything else the pairing allows through
  `idevice`, file access (AFC) included. Two things make a bad update more likely to reach the Mac:
  - releases are cut automatically on every merge;
  - `install.sh` takes `latest` by default.
- **To the Mac:**
  - It runs as the person, with no network listener.
  - The 0600 socket takes unauthenticated commands from any process running as the same user. Anything already
    running as them could drive the phone while the daemon is up (30 minutes after the last call).
  - `screenshot` and `record` write wherever they are told.
- **Supply chain:** one maintainer for iph, and one for `idevice` and jktcp. The binaries are not notarised.

## Recommendation (the person decides; nothing is installed until they say yes)

1. **Yes for the device check, with limits.** It is the only way found to check the real phone (Foundation Models)
   without a person tapping through. The source shows no telemetry and no network use but the pinned, hashed DDI.
2. **Build it from the pinned tag; don't use `install.sh`.**
   - Use `git clone --branch v0.1.17` of the repository, check that `HEAD` is `a614a2c7…`, then
     `cargo build --release --locked`.
   - If a release binary is used instead, set `IPH_VERSION=v0.1.17` and check the SHA-256 against one taken from a
     build of that tag.
   - Don't update without reading the diff.
   - `tools/device/install_iphone_cli.sh` does this and step 3, under `~/Amika-Private/iphone-cli`. It writes the
     config there and points iph at it with `IPH_CONFIG_DIR` / `IPH_STATE_DIR`. The steps are in docs/PHONE_EYES.md,
     "Tomorrow, with the phone plugged in".
3. **Configure before first use** (`~/.config/iph/config.toml`):
   - `[daemon] restart_accessibility = false`, so it never kills the phone's accessibility daemon;
   - `idle_exit_secs = 300`, so the unauthenticated socket lives 5 minutes, not 30.
4. **Mount the DDI with Xcode once, if the Mac has it.** Then `iph doctor` has nothing to fetch. Run `iph doctor
   --no-touch-test` and never `--fix-wifi` unless the person wants Wi-Fi.
5. **Use USB.** Wi-Fi is optional and adds a pairing labelled "iphone-cli".
6. **Her tools get two commands only.** `bridge/hands/iphone.py` runs `iph read --app` and
   `iph screenshot -o <private temp file>` and has no way to run anything else (a test holds it). Never register `iph
   mcp` with her brain or any agent without `--tools read,screenshot`.
7. **Don't attach `iph diagnose` output anywhere.** It holds identifiers and network details.
8. **Watch-outs to tell the person:**
   - `iphone.now` works by reading the whole screen through accessibility and keeping only the app's name. That is why
     it is off until they turn it on, and why it runs only when called, never on a timer.
   - The phone may show the screen-sharing indicator during `iph record`, which neither tool uses.

## Not checked

- The `idevice` crate's own code (TSS URL, what else its services can reach): not vendored, not read.
- Whether v0.1.17 builds with `--locked` on the person's Mac: not built.
- Anything on a real phone. Every line above is from reading source.
