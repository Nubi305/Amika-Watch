"""The device walk's report for the lead: plain Markdown (docs/PHONE_EYES.md).

It holds each step's verdict and what the tool saw, the build number, her replies to the three fixed typed lines with
their times, whether the reminder was booked, which permission prompts were answered and how, and screenshot file
names (they stay in the run's folder on the Mac). It never holds a phone identifier or name, nor anything of
`iph doctor` but its check names.
"""
from __future__ import annotations

from pathlib import Path

from .checks import ABSENT, FAIL, NOT_MEASURED, PASS
from .walk import MANUAL, Run

MARK = {PASS: "pass", FAIL: "FAIL", NOT_MEASURED: "not measured", ABSENT: "not in this build"}
REPLY_CHARS = 400


def _secs(s) -> str:
    return "-" if s is None else f"{s:.1f} s"


def _cell(text: str) -> str:
    return " ".join(text.split()).replace("|", "/")


def tilde(path: Path) -> str:
    """The folder as ~/…: the Mac's home folder can carry the person's name."""
    home = Path.home()
    try:
        return "~/" + str(Path(path).relative_to(home))
    except ValueError:
        return str(path)


def render(run: Run) -> str:
    out = [f"# Amika device walk: {MARK[run.verdict]}", "",
           f"- Run: {run.started.astimezone().strftime('%Y-%m-%d %H:%M %Z')}",
           f"- Build: {run.build or 'not read'}",
           f"- Screenshots: on the Mac in `{tilde(run.folder)}`, never uploaded; the folder keeps the last few runs only."]
    if run.stopped:
        out += ["", f"**Stopped:** {run.stopped}"]
    out += ["", "| Step | Verdict | What the tool saw | Screenshots |", "|---|---|---|---|"]
    for step in run.steps:
        said = [c.line for c in step.checks if c.verdict != PASS] + step.lines
        if not said:
            said = [c.line for c in step.checks]
        shots = ", ".join(step.shots) or "-"
        out.append(f"| {step.name} | {MARK.get(step.verdict, step.verdict)} | {_cell(' '.join(said))} | {shots} |")
    if run.turns:
        out += ["", "## Typed turns (Chat)", "", "| They typed | First words | Whole reply | Her reply |",
                "|---|---|---|---|"]
        for t in run.turns:
            reply = t.reply if t.reply is not None else "(no reply)"
            if len(reply) > REPLY_CHARS:
                reply = reply[:REPLY_CHARS].rstrip() + "..."
            out.append(f"| {_cell(t.said)} | {_secs(t.first_s)} | {_secs(t.whole_s)} | {_cell(reply)} |")
        booked = [t for t in run.turns if t.name == "reminder"]
        if booked:
            b = booked[0].booked
            out += ["", "Reminder booked: " + ("yes (she said \"I'll remind you\", which she says only once iOS has "
                                               "it pending; it rings on the phone in 10 minutes)" if b
                                               else "no" if b is False else "not measured")]
        out += ["", "Times run from the tap on Send to her words on screen, read about every half second (each read "
                    "of the screen takes a moment too), so they are approximate."]
    if run.prompts:
        out += ["", "## Permission prompts", ""] + [f"- {kind}: {how}" for kind, how in run.prompts]
    if run.notes:
        out += ["", "## Notes", ""] + [f"- {n}" for n in run.notes]
    out += ["", "## Still by hand", ""] + [f"- {line}" for line in MANUAL]
    if run.device_day_report:
        out += ["", "## Device day report (numbers only)", "", "```", run.device_day_report.strip(), "```"]
    return "\n".join(out) + "\n"
