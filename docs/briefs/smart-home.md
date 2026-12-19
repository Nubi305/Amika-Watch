# Brief: smart-home (lights, scenes, thermostat and locks through Apple Home, safe by default)

Branch `claude/v15-smart-home`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

"Turn off the lights", "set it to 70", "goodnight scene", "is the front door locked?". This is the last item from
the research (`docs/research/REPO_SWEEP_2026-12.md` idea #11: HomeClaw, MIT, ideas only).

## Signing first: never break TestFlight

HomeKit needs the `com.apple.developer.homekit` entitlement, and the app identifier needs the HomeKit capability in
the developer portal. That capability is not known to be on.
- Put the entitlement behind a TestFlight workflow input `homekit` (on or off, default off), the way
  `extension_app_group` works. With it off, the entitlement is stripped on the runner and the feature says it isn't
  set up yet.
- Simulator builds (Compile) don't sign for it, so tests use a fake home.
- Report in plain steps what the person must tick in the portal to turn it on.

## Rules

- **AGENT.md:** new tools `home.read` (default ask first) and `home.control` (default OFF). Off asks iOS for nothing:
  no HomeKit permission prompt until the person turns it on.
- **Read-only by default.** Control is hidden until the person opts in. The device allowlist is chosen by the person
  in Settings.
- **Every write is dry-run first** (what would change), then made. It is reported as verified, write_failed or
  write_unconfirmed, and unconfirmed counts as a failure. She never says a light is off unless iOS read it back off.
- **Locks, doors, garage doors and security systems:**
  - always need an explicit yes in that turn;
  - are never done from the Watch, Siri or a reminder without the iPhone unlocked;
  - unlocking is never done by her on her own, and never during a care episode.
- The crisis screen runs first on every turn. D-009: made-up homes and devices in tests. R-024 and R-97200 apply.

## What to build

1. **Reading the home:** HMHomeManager behind a protocol, with a fake for tests. "Is the front door locked?", "what's
   the temperature inside?", "which lights are on?". Parse the asks in both ports, and add made-up rows to the
   real-task bench (propose them to the real-tasks worker).
2. **Control:** lights on, off and brightness; scenes; thermostat target; plugs. All through the dry-run, write and
   read-back path, with the honest wording above.
3. **Locks and doors:** the confirmation rule above, with tests for every refusal path.
4. **Settings:** "Her home" shows the home, the allowlist, and the read and control switches. Delete All forgets
   every cached name.

## Not measured

A real Home, latency and HomeKit's behaviour on a device. Say so.

## Report

Your final message gives the shas, the Compile run ids and the portal steps for the person. The commit subject is
the step plus the gate exit (R-28900).
