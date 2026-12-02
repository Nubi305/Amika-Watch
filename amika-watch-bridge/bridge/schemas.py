"""Pydantic models for every endpoint. Names follow spec 25.4 exactly ("Do NOT rename fields").

Changes from 25.4, all additive: length limits, `user_id` default "main" instead of a personal name (the repo is
public, D-09), `DigestResponse.more_count` ("+X more on iPhone", spec 8.3), and the models 25.4 leaves out for
/reply and /health (D-02). Field names match the spec character for character.
"""
from __future__ import annotations

from typing import Dict, List, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field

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


# --- M6/M7: settings, health context, avatar, feedback, Delete All, debug (spec 25.3, 5.2, 20.2, 16.12) ---------------

CLOCK_HHMM = r"^([01][0-9]|2[0-3]):[0-5][0-9]$"


class BridgeSettings(BaseModel):
    """The Bridge's copy of the user's settings (spec 4.1 screen 5, 16.8). Keys are spec 22.2's Settings Sync keys
    (AmikaCore `AmikaSettings.wcDictionary()`), so the iPhone sends the same dictionary it gives the Watch.
    Defaults are spec 4.1 / 16.2 step 5; Health Context is off until the user turns it on (D-12)."""
    quiet_hours_enabled: bool = True
    quiet_start: str = Field(default="23:00", pattern=CLOCK_HHMM)
    quiet_end: str = Field(default="07:00", pattern=CLOCK_HHMM)
    hourly_enabled: bool = True
    hourly_digest_enabled: bool = True
    auto_look_enabled: bool = False
    manual_look_enabled: bool = True
    voice_enabled: bool = True
    haptics_enabled: bool = True
    haptics_only: bool = False
    health_context_enabled: bool = False
    voice_speed: Literal["slow", "normal", "fast"] = "normal"
    gmail_enabled: bool = True
    outlook_enabled: bool = True
    imessage_enabled: bool = False
    voice_with_voiceover: bool = False
    voice_during_workout: bool = False


class SettingsRequest(BaseModel):
    """POST /settings. The keys sent replace the stored ones; keys left out keep their value. Values are checked
    against BridgeSettings strictly ("yes" is not a bool). Unknown keys are ignored and listed back in `ignored`, so a
    newer iPhone does not break an older Bridge (spec 22.2 versioning)."""
    model_config = ConfigDict(extra="allow")


class SettingsResponse(BridgeSettings):
    updated_at: Optional[str] = None  # None: never set, these are the defaults
    ignored: List[str] = []


class HealthContextRequest(BaseModel):
    """POST /health-context (spec 4.8, 5.2 in 25.4's snake_case, D-02). Same limits as TalkContext."""
    heart_rate: Optional[int] = Field(default=None, ge=20, le=250)
    steps_today: Optional[int] = Field(default=None, ge=0, le=200_000)
    workout_active: bool = False
    workout_type: Optional[str] = Field(default=None, max_length=64)


class HealthContextResponse(BaseModel):
    ok: bool
    stored: bool
    error: str = ""


class AvatarStateResponse(BaseModel):
    """GET /avatar-state (spec 5.2 `{ state }`): her latest state, back to "idle" once a reply is old."""
    state: str
    updated_at: Optional[str] = None


class FeedbackRequest(BaseModel):
    """POST /feedback (spec 21.5): "Amika said X, should have said Y"."""
    said: str = Field(min_length=1, max_length=MAX_TEXT)
    should_say: str = Field(default="", max_length=MAX_TEXT)
    session_id: Optional[str] = Field(default=None, max_length=128)


class FeedbackResponse(BaseModel):
    received: bool


class DeleteRequest(BaseModel):
    """DELETE /data (spec 20.2 Delete All). `confirm` must be exactly "DELETE". `force`: if OpenAmika is busy
    (speaking, listening), stop her and wipe anyway, as OpenAmika's own page offers. Strict: only JSON true/false
    (a "yes" is refused with 422, not read as true)."""
    confirm: str = Field(default="", max_length=16)
    force: bool = Field(default=False, strict=True)


class DeleteResponse(BaseModel):
    deleted: bool  # True only when the Bridge's data AND (in live mode) OpenAmika's memory are gone
    counts: Dict[str, int] = {}  # rows removed per store; never content
    openamika_memory: str = "skipped_mock"  # wiped | skipped_mock | busy | refused | unreachable | unconfirmed | failed
    openamika_backup_id: Optional[str] = None  # OpenAmika keeps a backup of the wiped memory under memory_f/backups/<id>
    error: str = ""


class DebugResponse(BaseModel):
    """GET /debug (spec 16.12, 17.13, 21.1): what the iPhone's Debug screen and bug report show. Times, counts,
    statuses and kinds only: no message text, no photo, no audio, no health value, no key, no IP."""
    version: str
    started_at: str
    uptime_s: int
    server_time: str
    timezone: str
    openamika_mode: str
    openamika: str
    last_talk_at: Optional[str] = None
    last_digest_at: Optional[str] = None
    last_look_at: Optional[str] = None
    last_error_kind: Optional[str] = None
    last_error_at: Optional[str] = None
    errors_24h: int = 0
    auth_failures_24h: int = 0
    blocked_ips: int = 0
    last_purge_at: Optional[str] = None
    last_purge_rows: Optional[int] = None
    backup_age_days: Optional[float] = None  # None: no backup found in BACKUP_DIR
    bonjour: str = "off"  # advertising | starting | off | local_only | failed | stopped
    lan_only: bool = True
    api_key_rotation: str = "none"  # none | next_key_set | next_key_in_use
    health_context_enabled: bool = False
    health_context_age_s: Optional[int] = None
    store_counts: Dict[str, Optional[int]] = {}
