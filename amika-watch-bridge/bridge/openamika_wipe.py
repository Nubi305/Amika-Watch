"""Wipes OpenAmika's memory for Delete All (spec 16.8, 17.4, 20.2), in OPENAMIKA_MODE=live.

The request is the one OpenAmika's own launcher sends (`launch.py --wipe-memory`, wipe_memory(); read from the
pinned source, docs/OPENAMIKA_API.md):

    POST {OPENAMIKA_BASE_URL}/api/build_f/wipe            (the speech gateway; it also ends open chat sessions)
    Origin: {the gateway's own origin}    X-Build-F-Action: wipe-memory    Content-Type: application/json
    {"confirmation": "WIPE", "wait_s": 12}    or, forced:    {"confirmation": "WIPE", "force": true}

    200 {ok: true, backup_id, memory, usage} -> wiped      409 -> busy (she is speaking or listening)
    400/403/415 -> refused                                  503 -> the gateway could not confirm the result

If nothing answers on the gateway, the launcher's fallback is used: the brain's own route
(`POST {OPENAMIKA_BRAIN_URL}/api/build_f/wipe`, same body and action header, and NO Origin header, which the brain
refuses). OpenAmika takes a backup of the memory before it wipes (memory_f/backups/<backup_id>); the id is passed
back so the user can delete that folder too.

Nothing here ran against a real OpenAmika: the tests fake both routes (not measured).
"""
from __future__ import annotations

from dataclasses import dataclass
from urllib.parse import urlsplit

import httpx

WAIT_S = 12  # launch.py's WIPE_WAIT_S: wait up to that long for her to finish speaking (the gateway allows 0-20)
TIMEOUT_S = 120.0  # launch.py's timeout: the brain backs the memory up before it wipes
ACTION_HEADER = "X-Build-F-Action"


@dataclass(frozen=True)
class WipeResult:
    status: str  # wiped | busy | refused | unreachable | unconfirmed | failed
    backup_id: str | None = None


def origin_of(url: str) -> str:
    parts = urlsplit(url)
    return f"{parts.scheme}://{parts.netloc}"


class OpenAmikaWiper:
    def __init__(self, gateway_url: str, brain_url: str, transport: httpx.AsyncBaseTransport | None = None,
                 timeout_s: float = TIMEOUT_S):
        self.gateway_url = gateway_url.rstrip("/")
        self.brain_url = brain_url.rstrip("/")
        self.transport = transport
        self.timeout_s = timeout_s

    async def wipe(self, force: bool = False) -> WipeResult:
        body = {"confirmation": "WIPE", **({"force": True} if force else {"wait_s": WAIT_S})}
        async with httpx.AsyncClient(transport=self.transport, timeout=self.timeout_s, follow_redirects=False) as client:
            try:
                response = await client.post(self.gateway_url + "/api/build_f/wipe", json=body,
                                             headers={"Origin": origin_of(self.gateway_url), ACTION_HEADER: "wipe-memory"})
            except httpx.ConnectError:
                # Nothing listens on the gateway: nothing was sent, so asking the brain directly is safe.
                try:
                    response = await client.post(self.brain_url + "/api/build_f/wipe", json=body,
                                                 headers={ACTION_HEADER: "wipe-memory"})
                except httpx.ConnectError:
                    return WipeResult("unreachable")
                except httpx.HTTPError:
                    return WipeResult("unconfirmed")
            except httpx.HTTPError:
                # Sent, but no answer: the wipe may or may not have happened.
                return WipeResult("unconfirmed")
        return self._read(response)

    @staticmethod
    def _read(response: httpx.Response) -> WipeResult:
        if response.status_code == 200:
            try:
                data = response.json()
            except ValueError:
                return WipeResult("unconfirmed")
            backup_id = data.get("backup_id") if isinstance(data, dict) else None
            if isinstance(data, dict) and data.get("ok") is True and isinstance(backup_id, str) and backup_id:
                return WipeResult("wiped", backup_id[:128])
            return WipeResult("unconfirmed")
        if response.status_code == 409:
            return WipeResult("busy")
        if response.status_code in (400, 403, 415):
            return WipeResult("refused")
        if response.status_code == 503:
            return WipeResult("unconfirmed")
        return WipeResult("failed")
