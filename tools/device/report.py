"""The device check's report for the lead: plain Markdown, numbers and verdicts only (docs/PHONE_EYES.md).

It names screenshots by file name (they stay in the run's folder on the Mac) and holds no phone identifier, no phone
name, no screen text beyond the app's own fixed lines it checked, and nothing the person said or she answered.
"""
from __future__ import annotations

from .checks import FAIL, NOT_MEASURED, PASS
from .walk import MANUAL, Run

MARK = {PASS: "pass", FAIL: "FAIL", NOT_MEASURED: "not measured"}


def render(run: Run) -> str:
    out = [f"# Device check: {MARK[run.verdict]}", "",
           f"Run {run.started.strftime('%Y-%m-%d %H:%M UTC')}. Screenshots are on the Mac in `{run.folder.name}`, "
           "not in git; the store keeps the last few runs only.", "",
           "| Step | Verdict | What the tool saw |", "|---|---|---|"]
    for step in run.steps:
        said = [c.line for c in step.checks if c.verdict != PASS] + step.lines
        if not said:
            said = [c.line for c in step.checks]
        cell = " ".join(said).replace("|", "/")
        shot = f" ({step.shot})" if step.shot else ""
        out.append(f"| {step.name}{shot} | {MARK[step.verdict]} | {cell} |")
    out += ["", "## Still by hand", ""] + [f"- {line}" for line in MANUAL]
    if run.device_day_report:
        out += ["", "## Device day report (numbers only)", "", "```", run.device_day_report.strip(), "```"]
    return "\n".join(out) + "\n"
