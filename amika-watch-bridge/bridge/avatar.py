"""GET /avatar-state (spec 5.2, 4.5): her latest avatar state, for the iPhone's Live2D pose and the Watch's PNG.

/talk records the state of each reply in `ctx.state["avatar"]` as (state, time). A reply's state holds for HOLD;
after that she is back to "idle", so a "talking" pose does not stay up after her voice has ended.
"""
from __future__ import annotations

from datetime import timedelta

from fastapi import FastAPI

from .features import AppContext
from .schemas import AvatarStateResponse
from .storage import StoreSpec

HOLD = timedelta(seconds=30)  # how long a reply's state holds; how long her spoken replies last is not measured


def register(app: FastAPI, ctx: AppContext) -> None:
    def forget(_conn) -> int:
        return int(ctx.state.pop("avatar", None) is not None)

    # RAM only; registered so Delete All resets her to idle too.
    ctx.storage.register(StoreSpec("avatar_state", "", purge=lambda conn, now: 0, wipe=forget,
                                   count=lambda conn: int(bool(ctx.state.get("avatar")))))

    @app.get("/avatar-state", response_model=AvatarStateResponse, dependencies=ctx.authed)
    async def avatar_state() -> AvatarStateResponse:
        latest = ctx.state.get("avatar")
        if not latest:
            return AvatarStateResponse(state="idle")
        state, at = latest
        current = state if ctx.now() - at <= HOLD else "idle"
        return AvatarStateResponse(state=current, updated_at=at.isoformat(timespec="seconds"))
