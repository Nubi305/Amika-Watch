"""Photo -> description (spec 4.7, 16.5, 20.2). The photo lives only in RAM and is wiped right after vision.

M1 uses a mock describer. Which real one (OpenAmika's camera stream, or an Ollama vision model) waits for the
user's approval (docs/DECISIONS.md D-06).
"""
from __future__ import annotations

import base64
import binascii
from contextlib import contextmanager
from typing import Iterator, Protocol

COULD_NOT_SEE = "I tried to look but couldn't see clearly"  # spec 8.3


class PhotoError(Exception):
    def __init__(self, status: int, error: str):
        self.status, self.error = status, error
        super().__init__(error)


class Describer(Protocol):
    async def describe(self, photo: bytearray) -> str: ...


@contextmanager
def photo_in_memory(photo_base64: str, max_bytes: int) -> Iterator[bytearray]:
    """Decodes into a bytearray that is zeroed when the block ends, however it ends. Never touches disk."""
    if len(photo_base64) > (max_bytes * 4) // 3 + 8:
        raise PhotoError(413, "photo_too_large")
    try:
        photo = bytearray(base64.b64decode(photo_base64, validate=True))
    except (binascii.Error, ValueError):
        raise PhotoError(400, "photo_not_base64") from None
    if not photo:
        raise PhotoError(400, "photo_empty")
    try:
        yield photo
    finally:
        photo[:] = bytes(len(photo))
        photo.clear()


class MockDescriber:
    async def describe(self, photo: bytearray) -> str:
        if photo[:3] != b"\xff\xd8\xff":
            raise ValueError("not a JPEG")
        return f"Mock vision: a photo of {len(photo)} bytes. Real vision arrives once its route is approved."
