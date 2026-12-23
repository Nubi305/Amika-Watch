"""A stand-in for bridge/crisis.py's CrisisScreen, with its contract only (bridge/care_hook.py): start, finish, cancel."""

from __future__ import annotations

CARE = {"kind": "crisis", "categories": ["self_harm"], "sources": ["phrase"], "version": 1, "notes": []}


class FakeCare:
    """Like schemas.Care: a model the Bridge dumps to JSON."""

    pair_only = False  # Care.pair_only: this fake's flag is a confirmed one

    def __init__(self, data: dict):
        self.data = data

    def model_dump(self) -> dict:
        return dict(self.data)


class FakeScreening:
    def __init__(self, screen: "FakeScreen", text: str, medical: bool):
        self.screen, self.text, self.medical, self.finished, self.cancelled = screen, text, medical, 0, 0

    async def finish(self):
        self.finished += 1
        if self.screen.breaks:
            raise RuntimeError("guard down")
        return FakeCare(CARE) if self.screen.word in self.text else None

    def cancel(self) -> None:
        self.cancelled += 1


class FakeScreen:
    """Flags a turn whose words hold `word`. `off`: the card is off, nothing is screened. `breaks`: finish raises."""

    def __init__(self, word: str = "HURT", off: bool = False, breaks: bool = False):
        self.word, self.off, self.breaks, self.turns = word, off, breaks, []

    def start(self, user_text: str, medical: bool = False, session=None):  # session: crisis.start's two-turn key
        if self.off:
            return None
        self.turns.append(FakeScreening(self, user_text, medical))
        return self.turns[-1]
