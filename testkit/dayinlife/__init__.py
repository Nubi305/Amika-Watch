"""A day with Amika (docs/DAY_IN_LIFE.md): one simulated day of the user's life with her, end to end, on Linux.

Real pieces: the Bridge's app under uvicorn in live mode, on a virtual clock; OpenAmika's stand-in from the talk loop
(testkit/openamika_standin; free local models, or stub models for the fast run); AmikaCore's logic in a Swift driver
that plays the Watch and the iPhone (testkit/DayInLifeSwift). Fake world: the mail (tests/mail_fakes.py), the user
"Sam", the photo, the heart rate.

Runs in the Bridge's own venv (standard library, httpx, numpy, pillow, aiohttp, python-socketio).
"""
from __future__ import annotations

import sys
from pathlib import Path

TESTKIT = Path(__file__).resolve().parent.parent
BRIDGE_DIR = TESTKIT.parent / "amika-watch-bridge"
for folder in (TESTKIT, BRIDGE_DIR, BRIDGE_DIR / "tests"):  # talkloop + openamika_standin; bridge; mail_fakes + fakes
    if str(folder) not in sys.path:
        sys.path.insert(0, str(folder))
