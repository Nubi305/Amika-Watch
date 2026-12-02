"""Pydantic models for every endpoint. Names follow spec 25.4 exactly ("Do NOT rename fields").

Changes from 25.4, all additive: length limits, `user_id` default "main" instead of a personal name (the repo is
public, D-09), `DigestResponse.more_count` ("+X more on iPhone", spec 8.3), and the models 25.4 leaves out for
/reply and /health (D-02). Field names match the spec character for character.
"""
from __future__ import annotations

from typing import Dict, List, Literal, Optional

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
    # Spec 4.6 lists `emotion` in the reply: one of OpenAmika's 69 keys (e.g. "casual_happy"), "" when unknown.
    # avatar_state is derived from it for the Watch; the iPhone's Live2D can use the key itself.
    emotion: str = ""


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
    # M5, additive. 25.4's `urgency` already holds the status, so 4.9's high/medium/low is `priority`.
    priority: Literal["high", "medium", "low"] = "low"
    has_attachment: bool = False  # spec 16.6: show a paperclip; the attachment itself is never fetched
    is_invite: bool = False  # spec 16.6: Outlook calendar invite badge; never auto-accepted


class DigestResponse(BaseModel):
    digest_id: str
    timestamp: str
    needs_reply_count: int
    waiting_count: int
    items: List[DigestItem]
    summary: str
    more_count: int = 0
    # M5, additive: per source "connected" | "disconnected" | "not_connected" | "throttled" | "error" | "syncing".
    # Empty in DIGEST_MODE=mock. "disconnected" is the spec 16.6 "Gmail disconnected" badge.
    source_status: Dict[str, str] = Field(default_factory=dict)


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


# ---- M5 message triage actions (spec 16.6, 16.8). All local to the Bridge: nothing is changed in Gmail/Outlook. ----

MailSource = Literal["gmail", "outlook"]


class MuteRequest(BaseModel):
    sender_email: str = Field(min_length=3, max_length=320)
    muted: bool = True  # false = unmute
    # When the user acted (ISO 8601 with offset). Last write wins (spec 16.8); missing = the Bridge's clock.
    updated_at: Optional[str] = Field(default=None, max_length=40)


class SnoozeRequest(BaseModel):
    thread_id: str = Field(min_length=1, max_length=256)
    source: MailSource
    minutes: int = Field(default=60, ge=0, le=1440)  # spec 16.6 "Snooze 1h"; 0 = unsnooze
    updated_at: Optional[str] = Field(default=None, max_length=40)


class DoneRequest(BaseModel):
    thread_id: str = Field(min_length=1, max_length=256)
    source: MailSource
    done: bool = True  # false = undo. Local only: Gmail/Outlook are not marked read (spec 16.6)
    updated_at: Optional[str] = Field(default=None, max_length=40)


class DigestActionResponse(BaseModel):
    success: bool
    applied: bool = True  # false: a newer change from another device already won (last write wins)
    updated_at: str = ""  # time of the change that is now in force
    until: Optional[str] = None  # snooze: when the thread comes back
    error: str = ""


class MailSourceStatus(BaseModel):
    source: MailSource
    status: str  # as DigestResponse.source_status, or "mock"
    account_email: Optional[str] = None  # spec 16.6: "Show account email in Settings"
    last_sync: Optional[str] = None
    error: str = ""


class MailSourcesResponse(BaseModel):
    mode: Literal["mock", "live"]
    sources: List[MailSourceStatus]
    muted_senders: List[str] = Field(default_factory=list)


class DisconnectRequest(BaseModel):
    source: MailSource


class ChatTurn(BaseModel):
    """One line of the Phone's Chat view (spec 18.2, 25.3). `role`: "user" (what he said or typed) or "amika"."""
    id: int
    session_id: str
    role: Literal["user", "amika"]
    text: str
    at: str


class ChatHistoryResponse(BaseModel):
    turns: List[ChatTurn]  # oldest first, the newest `limit` lines
