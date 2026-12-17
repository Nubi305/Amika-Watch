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

## Tests

- `tests/test_hands_iphone.py` (44) and `tools/device/test_device_check.py` (27); the latter is added to check_all's
  tools pytest.
- Two route tests in `test_hands_routes.py`: the describer wiring, and a flagged call through the route.
- Defaults updated in `test_agent_gate.py`, `test_hands_tools.py` (listing) and `amika-brain/tests/test_soul.py`.

## Not measured (R-002)

- Everything on a real phone: no iph was run, and none of the steps or ids were tried against the app on iOS 27.
- Which accessibility role iOS 27 gives tab-bar items. The walk tries `role=tab`, then `role=button`.
- Whether v0.1.17 builds with `--locked` on the person's Mac.
- The `idevice` crate's code (the TSS request): not vendored, not read.
- The app has no dedicated lite-mode smoke test. The device check's `lite` step reads Lite Amika's availability line,
  and `typed_turn` checks that she answers with no Mac. Whether that answer came from Lite or from the phone brain is
  not told apart.

## Waiting on the person

Whether to install iphone-cli, and how (the recommendation is in docs/reports/iphone-cli.md).
