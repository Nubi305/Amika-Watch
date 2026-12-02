# Review: mac-setup r2 (claude/v15-mac-setup @ 370310e), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: merge.**

- B1 (Option A removed the working brain before knowing OpenAmika installed): fixed; the author's four tests pass
  and the reviewer's probes (working B-hybrid then `--tier a --yes`: agents, tier and .env unchanged; working A re-run
  twice: no file changes) agree.
- `--check` with `--uninstall` / `--keep-awake` refused; lowercase cloud models refused; the Bridge goes live only
  after the brain answers; the key scrubbed from the install log and never printed by install_helper; untagged models
  not pulled every run; the Intel job in its own workflow file (setup-mac-intel.yml, by hand and nightly).
- The Intel runner run 46954990780 is at 643eb91 (before these fixes): its setup-mac-intel job passed (Intel x86_64,
  macOS 15.7.9; B-lite, gemma3:4b; Bridge installed with launchd; /health 200; re-run and --check changed nothing);
  amika-brain was not in that tree; Xcode on that runner was 16.4 ("too old" path only). The fixes since then have no
  macOS run yet.

## Non-blocking (for the author's next batch)

N1 install_project_brain removes com.amika.openamika before checking amika-brain/ exists (mirror of B1; Option A is
refused on Intel, so not reachable on the user's Mac); N2 the cloud-model check is case-sensitive; N3 gemma3:1b and
gemma3:270m are treated as able to see; N4 odd devicectl JSON prints a Python traceback (the run continues; device
names never printed); N5 Xcode advice for Tahoe 26.2-26.5 points at an Xcode they can't run (not the user's Mac);
N6 `--tier a --yes` pulls gemma3:27b although A can't install without a Terminal; N7 a missing flag value exits with
no message; N8 a quoted key in .env escapes the log scrub (moot now); N9-N11 no sudo, downloads pinned except
`uv pip install` without hashes, re-runs reinstall without a lock file.

## Tests

370310e: Bridge 1324 passed, 7 skipped (setup tests 59 passed, shellcheck ran); .github/scripts 32 passed; shellcheck
clean on setup-mac.sh, resideload.sh, install.sh, uninstall.sh. Trial merge: notes conflicts only.
