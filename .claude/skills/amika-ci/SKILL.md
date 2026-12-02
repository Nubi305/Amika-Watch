---
name: amika-ci
description: Read this project's GitHub Actions CI in seconds. Use after every push, when CI fails, or when asked what CI says: prints failed jobs and steps, failed and passed UI tests, every accessibility AUDIT line, Swift compile errors, pytest failures and "not measured" notes for one run.
---

# Amika CI in one command

Don't hand-parse job logs. Run:

```bash
python3 .github/scripts/ci_summary.py --branch "$(git branch --show-current)"   # newest run on your branch
python3 .github/scripts/ci_summary.py --run <run id>                          # a specific run
python3 .github/scripts/ci_summary.py --log saved_job.log                     # a log you already saved
```

It needs `gh` (authenticated, as in these sessions). Job logs exist only after a job finishes; while it runs, the tool says so.
Artifacts can't be downloaded here (blob host blocked), so screenshots are printed into the log as base64 between
`SCREENSHOT-BEGIN`/`SCREENSHOT-END`: decode them with `.github/scripts/screens_from_log.py`.

How to read the output:
- `failed test` lines name the XCTest; `audit` lines say which screen and element failed which check. `AUDIT-IGNORED` lines
  are the documented exceptions (D-25), never failures.
- `wc-pair` is an experiment that prints `not measured: <reason>` and does not fail the run (docs/LAB.md).
- The lead fast-forwards `main` only to a fully green run (D-019); report the run id with every claim about CI.
