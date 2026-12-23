"""Pydantic models for every endpoint. Names follow spec 25.4 exactly ("Do NOT rename fields").

Changes from 25.4, all additive: length limits, `user_id` default "main" instead of a personal name (the repo is
public, D-09), `DigestResponse.more_count` ("+X more on iPhone", spec 8.3), and the models 25.4 leaves out for
/reply and /health (D-02). Field names match the spec character for character.
"""
from __future__ import annotations

from typing import Dict, List, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, model_serializer

from .reminders import Reminder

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


class Care(BaseModel):
    """Crisis care (D-31, bridge/crisis.py): the app shows the crisis card beside the reply that carries this. The
    card's words and numbers live on the device (AmikaCore Crisis.swift); the Bridge says only that it is due and why."""
    # "crisis": show the crisis card. "medical": no card, only the medical note (spec 18.2).
    kind: Literal["crisis", "medical"] = "crisis"
    categories: List[Literal["self_harm", "distress", "harm_to_others"]]
    # What flagged the user's words: the guard model ("user") or the phrase backstop ("phrase"). Her reply is not
    # judged (D-60).
    sources: List[Literal["user", "phrase"]]
    version: int = 1
    # "medical": the user asked something medical; the app adds its fixed note under her reply (AmikaCore CareNotice).
    notes: List[Literal["medical"]] = []
    # Only the two turns read together flagged: this turn's words alone did not, nor did a phrase (docs/CRISIS.md, "A flag
    # that only the pair gave"). The card and the reply are the same; the apps keep the turns after it ordinary. Not on
    # the wire when false.
    pair_only: bool = False

    @model_serializer(mode="wrap")
    def _without_false(self, handler):
        out = handler(self)
        if not self.pair_only:
            out.pop("pair_only", None)
        return out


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
    # Crisis care (D-31, bridge/crisis.py): present when the app should show the crisis card beside this reply.
    # {kind: "crisis", categories: [...], sources: [...], version: 1}; null otherwise.
    care: Optional["Care"] = None
    # Wrist part 4 (bridge/reminders.py): "Remind me at 4pm to stretch" -> {id, at, day, fire_at, text}; the apps book
    # it as a local notification on the Watch. null on every other turn.
    reminder: Optional[Reminder] = None
    # web-eyes (bridge/eyes/routes.py): what she looked at, when this turn was a search, a page, a site or the news:
    # {tool, ok, said, items: [{title, url, snippet, source, untrusted: true}], links, done, error, preview}. The
    # iPhone shows the links; an ask first post rides here as `preview`. null on every other turn.
    eyes: Optional[dict] = None


MAX_AUDIO_B64 = 1_100_000  # sized for 15 s at 24 kHz (720,000 bytes = 960,000 base64 chars), which an older Watch still
# sends; a 16 kHz upload (D-47) is 480,000 bytes = 640,000 chars; the app gives a clear 413 above 16 s


# D-47: uploads are 16 kHz mono PCM16; older apps send (or leave out) "pcm16_24k_mono". The rate travels in the
# existing `audio_format` string, so an older Bridge answers a 16 kHz upload with a 422 instead of hearing it at the
# wrong speed. Her replies stay 24 kHz (TalkResponse.audio_format).
UPLOAD_FORMATS = {"pcm16_24k_mono": 24_000, "pcm16_16k_mono": 16_000}
MAX_UPLOAD_S = 16  # spec 4.6's 15 s cap plus 1 s of slack, at whatever rate the upload says


class AudioRequest(BaseModel):
    """One whole utterance from the Watch, reassembled by the iPhone (spec 5.2 POST /audio, 22.3)."""
    session_id: str = Field(min_length=1, max_length=128)
    audio_base64: str = Field(min_length=1, max_length=MAX_AUDIO_B64)
    audio_format: Literal["pcm16_24k_mono", "pcm16_16k_mono"] = "pcm16_24k_mono"
    context: TalkContext
    # listen-ahead (docs/briefs/listen-ahead.md, /audio/stream only): his clip at a short pause; held until /talk/confirm
    provisional: bool = Field(default=False, exclude_if=lambda v: not v)  # absent unless true: older apps never send it

    @property
    def sample_rate(self) -> int:
        """Samples per second of `audio_base64`, from `audio_format` (24,000 when an older app left it out)."""
        return UPLOAD_FORMATS[self.audio_format]


class AudioResponse(TalkResponse):
    transcript: str = ""


class DigestItem(BaseModel):
    id: str
    sender_name: str
    sender_email: str
    subject: str
    snippet: str  # build_digest cuts it: 120 chars on the Watch, SNIPPET_MAX on the Phone
    # SUSPICIOUS (D-53): the message reads like orders to an AI. Shown under a warning; never counted as needing a
    # reply, never named in `summary` (the line she speaks), no suggested reply. Apps that do not know it show WAITING.
    urgency: Literal["NEEDS_REPLY", "WAITING", "DONE", "SUSPICIOUS"]
    urgency_reason: str
    suggested_reply: Optional[str] = None
    received_at: str
    source: Literal["gmail", "outlook"]
    # M5, additive. 25.4's `urgency` already holds the status, so 4.9's high/medium/low is `priority`.
    priority: Literal["high", "medium", "low"] = "low"
    has_attachment: bool = False  # spec 16.6: show a paperclip; the attachment itself is never fetched
    is_invite: bool = False  # spec 16.6: Outlook calendar invite badge; never auto-accepted
    # D-59 (b), additive. False: the user has never written to this sender (bridge/known_senders.py). Then
    # `suggested_reply` is always null, `summary` (the line she speaks) names the sender only, never the subject,
    # and `priority` is never "high".
    sender_known: bool = True


class DigestSection(BaseModel):
    """Spec 18.4 / 24.1: the digest in ordered sections. Kinds today: needs_reply, waiting, suspicious, done (calendar and reminders
    come later). `item_ids` point into `items`, in their order. An app that does not know a kind skips it."""
    kind: str
    title: str
    item_ids: List[str] = Field(default_factory=list)


class EveningSummary(BaseModel):
    """Wrist part 5: the 21:00 summary, booked on the devices ahead of time (a free Apple ID has no push) and its text
    refreshed with each digest. None when the user turned the summary off."""
    at: str  # "21:00", the user's local clock (the summary task's time)
    fire_at: str  # ISO 8601 with offset: the next one
    text: str


class DigestResponse(BaseModel):
    digest_id: str
    timestamp: str
    needs_reply_count: int
    waiting_count: int
    items: List[DigestItem]
    summary: str
    more_count: int = 0
    # M5, additive: per source "connected" | "disconnected" | "not_connected" | "throttled" | "error" | "syncing".
    # Empty in DIGEST_MODE=mock; both "not_connected" in DIGEST_MODE=none (the apps then make the hourly time-only).
    # "disconnected" is the spec 16.6 "Gmail disconnected" badge.
    source_status: Dict[str, str] = Field(default_factory=dict)
    # bridge-ops, additive (spec 18.4, 24.1): the same items, grouped. Older apps ignore it.
    sections: List[DigestSection] = Field(default_factory=list)
    # D-59 (b), additive: how many of the NEEDS_REPLY messages are from senders the user has written to. The hourly
    # alert haptic follows this, not needs_reply_count (which stays the list's and the spoken count), so a stranger's
    # mail alone never gives the alert. SUSPICIOUS is in neither. An app that gets none uses needs_reply_count.
    alert_count: Optional[int] = None
    # Wrist part 5, additive: the next 21:00 summary for the devices to book (bridge/scheduler.py evening_summary).
    evening: Optional[EveningSummary] = None

    @property
    def mail_connected(self) -> bool:
        """mail-truth: False when every source is "not_connected" (DIGEST_MODE=none), so nothing about mail is claimed."""
        return not (self.source_status and set(self.source_status.values()) == {"not_connected"})


class LookRequest(BaseModel):
    user_id: str = Field(default="main", max_length=64)
    photo_base64: Optional[str] = None  # If Phone sends photo
    source: Literal["watch_button", "phone_button", "auto_look"] = "watch_button"
    # Spec 24.1: Desk Mode (v2) will send "continuous"; this Bridge answers it 400 "not_in_v1".
    mode: Literal["single", "continuous"] = "single"


class LookStreamRequest(LookRequest):
    """POST /look/stream (a Look as her turn, docs/LOOK.md): /look's body plus the Talk session it belongs to and the
    moment's context, as a Talk sends them."""
    session_id: Optional[str] = Field(default=None, min_length=1, max_length=64)
    context: Optional[TalkContext] = None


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
    # bridge-ops, additive (spec 17.3, 24.3). None: not known (mock mode, no OPENAMIKA_DIR, never down).
    openamika_down_since: Optional[str] = None
    openamika_version: Optional[str] = None
    openamika_pinned: Optional[bool] = None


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
    mode: Literal["none", "mock", "live"]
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
    # Always Listening (D-007, docs/ALWAYS_LISTENING.md). Settings only: wake audio never reaches the Bridge.
    always_listening: bool = False
    wake_phrase: str = Field(default="Hey Amika", min_length=3, max_length=40)
    listening_battery_floor: int = Field(default=20, ge=0, le=100)
    listening_device: Literal["watch", "phone", "both"] = "watch"
    # Crisis care (D-31, docs/CRISIS.md): the crisis card beside her reply, on by default. Off: turns are not screened.
    crisis_card_enabled: bool = True
    # Heart & rituals (bridge/moments.py): one toggle per moment, default on.
    moment_morning_enabled: bool = True
    moment_stress_enabled: bool = True
    moment_bedtime_enabled: bool = True
    # Her knowledge of your day (docs/CONTEXT.md, D-36..D-38): each off until the user turns it on.
    calendar_context_enabled: bool = False
    weather_enabled: bool = False
    home_context_enabled: bool = False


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
    # Optional endpoints this Bridge has (e.g. "export"), so the iPhone never shows a button for a missing one.
    capabilities: list[str] = Field(default_factory=list)
    # bridge-ops, additive (spec 21.1, 17.3, 17.4, 24.3). None: that part is not on this Bridge.
    user_id: Optional[str] = None
    gmail: Optional[str] = None
    outlook: Optional[str] = None
    pc: Optional["PcStatus"] = None
    gpu: Optional["GpuStatus"] = None
    mac: Optional["MacStatus"] = None
    openamika_down_since: Optional[str] = None
    openamika_restarts: Optional[int] = None
    openamika_restart: Optional[str] = None  # off | on | gave_up
    pc_woke_at: Optional[str] = None  # the last wake from sleep the OpenAmika watch noticed (D-52)
    openamika_version: Optional[str] = None
    openamika_pinned: Optional[bool] = None
    openamika_api_fingerprint: Optional[str] = None
    persona_hash: Optional[str] = None
    # crisis-reach (d), D-469: counts only (clear, flagged, no_id); None without a crisis screen or a brain that settles
    crisis_verdicts: Optional[Dict[str, int]] = None


class PcStatus(BaseModel):
    """The PC's load (spec 21.1). Numbers only; None where the PC does not say."""
    cpu_pct: Optional[float] = None
    ram_pct: Optional[float] = None
    ram_used_mb: Optional[int] = None
    ram_total_mb: Optional[int] = None
    source: str = "psutil"  # psutil | unavailable


class GpuStatus(BaseModel):
    """The GPU guard's last reading (spec 17.4). guard "off": no reading, so heavy routes are never refused."""
    state: str  # not_read | ok | busy | no_nvidia_smi | read_failed
    guard: str  # on | off
    temp_c: Optional[int] = None
    vram_used_mb: Optional[int] = None
    vram_total_mb: Optional[int] = None
    vram_pct: Optional[float] = None
    max_temp_c: int
    max_vram_pct: int
    read_at: Optional[str] = None


class MacStatus(BaseModel):
    """The Mac guard's last reading (bridge/mac_guard.py, D-52). guard "off": not a Mac or nothing readable."""
    state: str  # not_read | ok | busy | not_a_mac | read_failed
    guard: str  # on | off
    memory_pressure: Optional[str] = None  # normal | warn | critical
    cpu_speed_limit: Optional[int] = None  # percent (Intel Macs)
    thermal_warning: Optional[int] = None
    min_speed_limit: int
    read_at: Optional[str] = None


DebugResponse.model_rebuild()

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


class JobAction(BaseModel):
    """POST /jobs/stop and /jobs/answer: the job named in the body, so any character in its names survives."""
    server: str = Field(min_length=1, max_length=200)
    job: str = Field(min_length=1, max_length=200)
    text: str = Field(default="", max_length=MAX_TEXT)
