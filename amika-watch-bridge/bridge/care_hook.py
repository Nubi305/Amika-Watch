"""What the streamed paths (bridge/streaming.py, bridge/live_dialog.py) need from crisis care (bridge/crisis.py), in a
form that also works on a Bridge without that module: `ctx.state["crisis_screen"]` is then absent and nothing is
screened. The contract, as on /talk: `screening = screen.start(user_text, medical=...)` when a turn starts (None: nothing
to screen), `care = await screening.finish()` when her reply is complete or failed, `screening.cancel()` when the turn
is dropped. The `care` object rides on the turn's last event."""

from __future__ import annotations

from typing import Any, Callable, Optional


def care_json(care: Any) -> Optional[dict]:
    """bridge/crisis.py's Care (a pydantic model) as the JSON the apps read; None stays None."""
    if care is None:
        return None
    return care.model_dump() if hasattr(care, "model_dump") else dict(care)


def medical_rule() -> Optional[Callable[[str], bool]]:
    """bridge/medical.py's is_medical when that module exists (it arrives with crisis care), else None."""
    try:
        from . import medical  # type: ignore[attr-defined]
    except ImportError:
        return None
    return medical.is_medical
