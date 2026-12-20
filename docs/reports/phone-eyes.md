# phone-eyes: results for the lead

Branch `claude/v15-phone-eyes`. The brief is docs/briefs/phone-eyes.md.

## Done

1. **Vetting (step 1):** docs/reports/iphone-cli.md, ending in a recommendation. Read only: nothing was installed,
   built or run.
   - No telemetry and no update check. Its only network fetch is the developer disk image, pinned by commit and
     SHA-256.
   - Risks:
     - full control of an unlocked phone;
     - an unauthenticated 0600 socket;
     - binaries that are not notarised, from releases cut on every merge;
     - by default it SIGKILLs the phone's accessibility daemon when reads stall.
   - Recommendation: build the pinned tag v0.1.17 from source, set `restart_accessibility = false` and
     `idle_exit_secs = 300`, and use USB.
   - **The person decides before anything is installed.**
2. **Device check (`tools/device/`):**
   - The pieces: a driver interface, an iph driver limited to read/launch/tap/type/screenshot/scroll, a made-up phone
     for tests, three screen checks (face drawn, no error banner, text fits), and the walk: launch, Home, Settings,
     Watch line, typed turn, Lite line, and optionally Device day's 10 scripted turns.
   - Screenshots go to a private store on the Mac, never in the repository, keeping 5 runs and 7 days.
   - The Markdown report holds verdicts and file names only.
   - The Watch stays manual: every step of WATCH_CHECK_16, and Device day steps 3-6.
   - How to run it: docs/PHONE_EYES.md part 1.
3. **Her eyes (step 3):** `bridge/hands/iphone.py` on the mac-hands tool host. I merged origin/claude/v15-mac-hands
   (95a05016 and its notes) into this branch to build on its interface.
   - `iphone_now` (AGENT.md `iphone.now`, **off** by default): the front app's name and bundle id, or locked, kept in
     RAM for 2 minutes. When on, it feeds presence.
   - `iphone_look` (`iphone.look`, ask first and always confirmed): one screenshot, described by the Bridge's own
     Describer, deleted before it is described, its bytes wiped after.
   - Both read only: the driver can run `iph read` and `iph screenshot` and nothing else. Both are untrusted, take no
     arguments, are refused for untrusted origins (only reads that AGENT.md has on run for those), and pass no
     identifiers.
   - **Care episode:** the host notes every flagged turn, in `call` and in `answer`, before anything else. Both tools
     refuse, silently, until 2 hours after the newest flag, or while `care_checkin_open` is set, whichever is later.
   - The ids are in all four AGENT.md tables, and soul fixtures were regenerated: the brain's agent_policy.py, the
     Bridge's agent_gate.py, AmikaCore's AgentPolicy.swift and Fixtures/soul/agent_cases.json.
   - The mac-hands review's fixes, as they bind these tools:
     - holds tied to their action: both tools take no arguments, so a held look can only run as itself (the id and
       digest are the host's, coming from mac-hands);
     - origin: untrusted origins cannot start or confirm a look;
     - care: as above.
     Where my change touches the mac-hands host (`bridge/hands/__init__.py`), it is small:
     - a `CareHeld` exception, answered "refused" with no line;
     - `care_flagged_at`, noted on every flagged turn.

4. **Ready for tomorrow (the lead's 2026-12-18 request).** Nothing was installed or run.
   - **The install script.** `tools/device/install_iphone_cli.sh` builds tag v0.1.17 from source and checks it is
     commit `a614a2c7…`, using `cargo build --release --locked`. It goes under `~/Amika-Private/iphone-cli`, owner
     only.
     - It writes `config/config.toml` with `restart_accessibility = false`, `idle_exit_secs = 300` and
       `screen_video = false`.
     - It writes `bin/iph`, a wrapper that sets `IPH_CONFIG_DIR` / `IPH_STATE_DIR` and refuses `connect`,
       `--fix-wifi` and `--ip` (USB only).
     - It prints each step before doing it. `--dry-run` only prints.
     - No sudo, no PATH change, and it never runs iph. A real run off macOS stops (exit 3) before changing anything.
   - **Finding the installed iph.** `iphone.py` and `python -m tools.device` now look for
     `~/Amika-Private/iphone-cli/bin/iph` first (after `AMIKA_IPH`).
   - **The steps.** docs/PHONE_EYES.md, "Tomorrow, with the phone plugged in", in order:
     1. the dry run, then the install;
     2. plug in, then Trust This Computer and the passcode;
     3. `iph doctor --no-touch-test`, with the Developer Mode switch, restart and "Turn On" alert;
     4. the device check walk;
     5. the Watch by hand.
     It also says how to undo each step.

5. **The device walk, one command (the lead's request after the real phone's doctor passed).**
   - **Lead merged first:** origin/claude/epic-brown-wgr4lg at 4c259e679. Her eyes now sit on the lead's host:
     answers carry the hold's id and digest, a turn that read untrusted data can't act after it, and the host's own
     60-minute care episode refuses every acting tool. Only the person's own flagged turn starts care. The iPhone's
     2-hour hold is noted by an `on_flag` hook (`iphone.note_flag`); `CareHeld` now answers "care".
   - **`tools/device/walk.sh`:** a self-contained folder the lead copies to `~/Amika-Private/device-walk` with one
     `gh api …/tarball` line, no checkout. Plain `python3` 3.9+, nothing installed.
   - **The bundle id** comes from `AMIKA_BUNDLE_PREFIX` (environment, else the repository variable through gh) +
     `.amikawatch`; it is never hard-coded and never printed.
   - **The steps:** preflight (`iph doctor --no-touch-test`, check names only; the call screen; the Auto-Lock note);
     launch; setup if it shows; the build number from Debug Info; Home, Chat, Settings, Appearance; "Is she
     working?"; Lite; three typed turns in Chat with her replies, first-words and whole-reply times and whether the
     reminder was booked. Only notifications, microphone and speech prompts are allowed.
   - **Lessons from the real phone, built in:** selectors in the forms iph took there: `id=` for Amika's own
     elements, `label~=` for words, `role=button label="…"` for alerts and tabs (`index=` not needed); a call in progress or a locked phone stops the walk with a plain line; `iph screenshot -o PATH`; apps
     launched by bundle id through iph (not devicectl).
   - **Screenshots and the report** go to `~/Amika-Private/device-walk/<date>/` (0700, report 0600; 5 runs, 7 days).
     The report has no phone identifier, no bundle id and no doctor output.
   - **No "Is she working?" page exists in the app.** The walk looks for it by its words and reports "not in this
     build", neither pass nor fail.

## Tests

- `tests/test_hands_iphone.py` (48), `tools/device/test_device_check.py` (52, the walk against the fake phone,
  and walk.sh run from a copied folder) and
  `tools/device/test_install_script.py` (27). The device tests are in check_all's tools pytest. The install script's
  tests check its dry run:
  - the steps, in order;
  - the pinned tag and commit, `--locked`, the config values and the prefix;
  - no sudo, no PATH change, and nothing created;
  - the stop off macOS, and bad options;
  - the wrapper, taken from the dry run and tried against a fake iph: Wi-Fi refused, and everything else passed with
    Amika's config dirs.
- Two route tests in `test_hands_routes.py`: the describer wiring, and a flagged call through the route.
- Defaults updated in `test_agent_gate.py`, `test_hands_tools.py` (listing) and `amika-brain/tests/test_soul.py`.

## Not measured (R-002)

- The walk on the real phone: no iph was run here. The walk ran only against `tools/device/fake.py`; the copy line
  was run against GitHub from Linux, not on the Mac.
- Whether `iph read` sees iOS's permission alerts (SpringBoard) and their button words on iOS 27; how the call screen
  shows in `read` (the walk also stops on the phone's own "call is currently in progress" refusal).
- Reply times on the phone, and whether a scroll with `--until` acts when its element is already on screen.
- Which accessibility role iOS 27 gives tab-bar items. The walk tries `role=tab`, then `role=button`.
- Whether v0.1.17 builds with `--locked` on the person's Mac. The install script's real run was never done, only
  its dry run and its stop off macOS.
- The phone's prompts on iOS 27 (Trust, Developer Mode, macOS's accessory prompt): described from earlier iOS
  versions, not seen.
- The `idevice` crate's code (the TSS request): not vendored, not read.
- The app has no dedicated lite-mode smoke test. The walk's `lite` step reads Lite Amika's availability line,
  and its typed turns check that she answers with no Mac. Whether that answer came from Lite or from the phone brain is
  not told apart.

## Waiting on the person

Whether to install iphone-cli, and how (the recommendation is in docs/reports/iphone-cli.md).
