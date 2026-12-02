"""Pydantic models for every endpoint. Names follow spec 25.4 exactly ("Do NOT rename fields").

Changes from 25.4, all additive: length limits, `user_id` default "main" instead of a personal name (the repo is
public, D-09), `DigestResponse.more_count` ("+X more on iPhone", spec 8.3), and the models 25.4 leaves out for
/reply and /health (D-02). Field names match the spec character for character.
"""
from __future__ import annotations

from typing import List, Literal, Optional

from pydantic import BaseModel, Field

MAX_TEXT = 2000
SNIPPET_MAX = 200  # spec 25.4: "Only snippet (max 200 chars)"


class TalkContext(BaseModel):
    time: str = Field(max_length=64)
    timezone: str = Field(default="America/New_York", max_length=64)
    device: str = Field(default="watch", max_length=16)  # watch | phone
    heart_rate: Optional[int] = Field(default=None, ge=20, le=250)
    workout_active: bool = False
    workout_type: Optional[str] = Field(default=None, max_length=64)
    steps_today: Optional[int] = Field(default=None, ge=0, le=200_000)
    location_city: Optional[str] = Field(default=None, max_length=80)
    last_look_description: Optional[str] = Field(default=None, max_length=500)
    digest_summary: Optional[str] = Field(default=None, max_length=500)
    quiet_hours: bool = False


class TalkRequest(BaseModel):
    user_id: str = Field(default="main", max_length=64)
    session_id: str = Field(min_length=1, max_length=128)
    text: str = Field(min_length=1, max_length=MAX_TEXT)
    context: TalkContext


class TalkResponse(BaseModel):
    text: str
    audio_base64: Optional[str] = None  # 24kHz mono PCM, base64, chunked by Phone, not Bridge
    audio_format: str = "pcm16_24k_mono"
    avatar_state: str = "talking"
    fallback: bool = False
    error: str = ""


MAX_AUDIO_B64 = 1_100_000  # 15 s = 720,000 bytes = 960,000 base64 chars; the app gives a clear 413 above 16 s


class AudioRequest(BaseModel):
    """One whole utterance from the Watch, reassembled by the iPhone (spec 5.2 POST /audio, 22.3)."""
    session_id: str = Field(min_length=1, max_length=128)
    audio_base64: str = Field(min_length=1, max_length=MAX_AUDIO_B64)
    audio_format: Literal["pcm16_24k_mono"] = "pcm16_24k_mono"
    context: TalkContext


class AudioResponse(TalkResponse):
    transcript: str = ""


class DigestItem(BaseModel):
    id: str
    sender_name: str
    sender_email: str
    subject: str
    snippet: str  # build_digest cuts it: 120 chars on the Watch, SNIPPET_MAX on the Phone
    urgency: Literal["NEEDS_REPLY", "WAITING", "DONE"]
    urgency_reason: str
    suggested_reply: Optional[str] = None
    received_at: str
    source: Literal["gmail", "outlook"]


class DigestResponse(BaseModel):
    digest_id: str
    timestamp: str
    needs_reply_count: int
    waiting_count: int
    items: List[DigestItem]
    summary: str
    more_count: int = 0


class LookRequest(BaseModel):
    user_id: str = Field(default="main", max_length=64)
    photo_base64: Optional[str] = None  # If Phone sends photo
    source: Literal["watch_button", "phone_button", "auto_look"] = "watch_button"


class LookResponse(BaseModel):
    description: str
    timestamp: str
    photo_taken: bool = True
    photo_deleted: bool = True
    error: str = ""


class ReplyRequest(BaseModel):
    thread_id: str = Field(min_length=1, max_length=256)
    source: Literal["gmail", "outlook"]
    text: str = Field(min_length=1, max_length=MAX_TEXT)
    # Spec 18.3 / 20.1: a write action needs the user's Yes on the Watch. The Bridge refuses one without it.
    confirmed: bool = False


class ReplyResponse(BaseModel):
    success: bool
    error: str = ""


class HealthResponse(BaseModel):
    status: str
    openamika: str
    gmail: str
    outlook: str
    server_time: str
    version: str


# --- v1.5 approvals and helper jobs (docs/V15_DESIGN.md sections 2 and 3) ---

class Approval(BaseModel):
    id: str
    source: Literal["bridge", "openamika_call", "openamika_job"]
    title: str
    detail: str
    server: Optional[str] = None
    job: Optional[str] = None
    risk: Literal["low", "high"] = "high"
    created_at: str
    expires_at: Optional[str] = None


class ApprovalsResponse(BaseModel):
    approvals: List[Approval]
    openamika: str = "up"  # "up" | "down" | "mock": with the brain down, Bridge approvals are still listed


class ApprovalDecision(BaseModel):
    decision: Literal["approve", "deny"]
    text: Optional[str] = Field(default=None, max_length=MAX_TEXT)


class ActionResult(BaseModel):
    ok: bool
    result: str = ""
    error: str = ""


class Job(BaseModel):
    id: str
    server: str
    task: str
    state: Literal["running", "waiting", "done", "failed"]
    step: str = ""
    started: Optional[str] = None
    updated: Optional[str] = None
    result: Optional[str] = None
    error: Optional[str] = None
    needs_you: bool = False
    question: Optional[str] = None  # the helper's question when it waits for an answer (not an approval)


class Helper(BaseModel):
    name: str
    enabled: bool
    connected: bool
    kind: Literal["agent", "mcp"] = "mcp"


class JobsResponse(BaseModel):
    jobs: List[Job]
    helpers: List[Helper] = []
    openamika: str = "up"


class JobAnswer(BaseModel):
    text: str = Field(min_length=1, max_length=MAX_TEXT)
