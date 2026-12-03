"""The day's scorecard: one line per promise, pass or fail, with the numbers behind it."""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable

MIN_WORDS_LEN = 12  # shorter strings ("Yes", "9 AM") would match by accident


def day_words(result: Any) -> list[str]:
    """Every sentence the day put into the system: what Sam said and dictated, what she answered, his mail, what she
    saw, what she told him. Lowercased, the short ones left out."""
    from .scenario import DANA, INJECTION, NEWSLETTER, PRIYA, REPLY_TEXT, TASK_PROMPT
    from .world import LINES

    words: set[str] = {REPLY_TEXT, TASK_PROMPT, *LINES.values()}
    for thread in (PRIYA, NEWSLETTER, INJECTION) + ((DANA,) if result.variant.mail_while_asleep else ()):
        words.update((thread[1].split(" <")[0], thread[1].split("<")[1].rstrip(">"), thread[2], thread[3]))
    for entry in result.timeline:
        data = entry.data
        if entry.kind == "talk":
            words.update((data.get("heard", ""), data.get("said", "")))
        elif entry.kind == "look":
            words.add(data.get("description", ""))
        elif entry.kind == "alert_posted":
            words.add(data.get("body", ""))
        elif entry.kind == "digest":
            words.add(data.get("summary", ""))
            words.update(row.get("reason", "") for group in ("needs_reply", "waiting", "other") for row in data.get(group, []))
    return sorted({w.strip().lower() for w in words if len(w.strip()) >= MIN_WORDS_LEN})


def leaks(words: Iterable[str], files: Iterable[Path], device_strings: Iterable[str]) -> list[dict[str, str]]:
    """Where any of the day's words still is: in a file under the Bridge's folder, or in a device's memory."""
    found = []
    needles = [(w, w.encode("utf-8")) for w in words]
    for path in files:
        try:
            blob = path.read_bytes().lower()
        except OSError:
            continue
        found += [{"where": f"file {path.name}", "word": w} for w, raw in needles if raw in blob]
    for held in device_strings:
        low = held.lower()
        found += [{"where": "device", "word": w} for w in needles_text(needles) if w in low]
    return found


def needles_text(needles: list[tuple[str, bytes]]) -> list[str]:
    return [w for w, _raw in needles]


@dataclass
class Line:
    name: str
    ok: Any  # True | False | None (not measured)
    detail: str
    enforced: bool = True


LINES_STILL_THERE = "Amika, are you still there?"
PASS, FAIL, NOT_MEASURED = "pass", "fail", "not measured"


def line(name: str, ok: Any, detail: str, enforced: bool = True) -> "Line":
    return Line(name, ok if ok is None else bool(ok), detail, enforced)


def _local(entry: Any) -> str:
    return entry.at.strftime("%H:%M")


def score(result: Any) -> list["Line"]:
    """One day's lines. `enforced` lines fail the run; the others are reported (docs/DAY_IN_LIFE.md says which and
    why). ok None = not measured."""
    from . import scenario as sc

    v, facts, mode = result.variant, result.facts, result.mode
    lines: list[Line] = []

    def entries(kind: str, device: Any = None) -> list[Any]:
        return result.entries(kind, device)

    # --- the hourly ---------------------------------------------------------------------------------------
    hours = [sc.at(0, f"{h:02d}:00") for h in range(7, 23)] + [sc.at(1, "07:00")]
    spoken = {e.at: e.data["voice"] for e in entries("hourly_spoken", "watch")}
    on_phone = {e.at for e in entries("hourly_notification", "phone")}
    off_wrist_hours = [h for h in hours if v.off_wrist and v.off_wrist[0] <= h < v.off_wrist[1]]
    missed = [h.strftime("%H:%M") for h in hours if h not in spoken and h not in on_phone]
    own = sum(1 for h in hours if spoken.get(h) == "amika_clip")
    system = sum(1 for h in hours if spoken.get(h) == "system_voice")
    lines.append(line("Every :00 outside quiet hours she speaks, or the promised fallback does",
                      not missed, f"{len(hours) - len(missed)}/{len(hours)} hours: {own} in her own voice, {system} tap + chime + "
                      f"the system voice on tap, {len([h for h in hours if h in on_phone and h not in spoken])} on the iPhone"
                      + (f"; missed {', '.join(missed)}" if missed else "")))
    lines.append(line("Her own voice at :00", own == len(hours) - len(off_wrist_hours),
                      f"{own}/{len(hours) - len(off_wrist_hours)} hours on the Watch (the Bridge's /hourly/clip: "
                      f"{_clip_errors(entries('hourly_clip', 'phone'))})", enforced=False))
    if v.off_wrist:
        covered = [h for h in off_wrist_hours if h in on_phone and h not in spoken]
        lines.append(line("Watch off the wrist: the iPhone takes the hourly", len(covered) == len(off_wrist_hours) and off_wrist_hours,
                          f"{len(covered)}/{len(off_wrist_hours)} hours on the iPhone and not spoken on the Watch "
                          f"({', '.join(h.strftime('%H:%M') for h in off_wrist_hours)})"))
    if v.pc_asleep:
        during = [h for h in hours if v.asleep_at(h)]
        lines.append(line("PC asleep: the hourly still comes", all(h in spoken or h in on_phone for h in during),
                          f"{sum(1 for h in during if h in spoken or h in on_phone)}/{len(during)} hours while the PC slept"))
        lines.append(line("PC asleep: the hourly is in her own voice, from a clip made before", bool(during)
                          and all(spoken.get(h) == "amika_clip" for h in during),
                          f"{sum(1 for h in during if spoken.get(h) == 'amika_clip')}/{len(during)} hours", enforced=False))

    # --- quiet hours ---------------------------------------------------------------------------------------
    quiet_hours = [sc.at(0, "06:00"), sc.at(0, "23:00")] + [sc.at(1, f"{h:02d}:00") for h in range(0, 7)]
    silent = {e.at for e in entries("hourly_silent", "watch") if e.data.get("reason") == "quiet hours"}
    loud = [e for e in result.timeline if sc.in_quiet_hours(e.at) and (
        e.kind in ("hourly_notification", "hourly_spoken") or (e.kind == "moment" and e.data.get("shown") and e.data.get("moment") != "bedtime")
        or (e.kind == "alert_posted" and (e.data.get("proactive") or "moment" in e.data.get("deep_link", ""))
            and "bedtime" not in e.data.get("deep_link", "")))]
    bedtime = [e for e in entries("alert_posted") if "bedtime" in e.data.get("deep_link", "")]
    night = entries("night_claim", "bridge")
    let_through = [e for e in night if e.data.get("status") != 200 or e.data.get("allowed")]
    asked = "the PC was asleep, not asked" if not night else f"{len(night) - len(let_through)} of {len(night)} refused"
    lines.append(line("Nothing proactive in quiet hours (23:00-07:00)",
                      not loud and all(h in silent for h in quiet_hours) and not let_through
                      and (bool(night) or v.asleep_at(sc.at(1, "02:01"))),
                      f"{len(loud)} proactive things in quiet hours; {sum(1 for h in quiet_hours if h in silent)}/{len(quiet_hours)} "
                      f"quiet :00s silent; a wrist raise at 02:00 showed "
                      f"{sum(1 for e in entries('moment') if e.at == sc.at(1, '02:00') and e.data.get('shown'))} briefs; a claim sent "
                      f"straight to the Bridge at 02:01: {asked}; the bedtime "
                      f"wind-down at quiet start (allowed by design): {len(bedtime) + sum(1 for e in entries('moment') if e.data.get('shown') and e.data.get('moment') == 'bedtime')}"))

    # --- the proactive cap ---------------------------------------------------------------------------------
    cap = 2
    shown = [e for e in entries("moment") if e.data.get("shown")]
    seen_by_sam = len(shown) + len(bedtime)
    lines.append(line("The Bridge counts at most 2 proactive things a day", facts.get("proactive_at_2350", 99) <= cap,
                      f"the Bridge's count at 23:50: {facts.get('proactive_at_2350')} of {cap}; the next morning: "
                      f"{facts.get('proactive_next_morning')}"))
    kinds = [e.data["moment"] for e in shown] + ["bedtime"] * len(bedtime)
    lines.append(line("Sam gets at most 3 proactive things a day: morning (Bridge), stress (Bridge or Watch), bedtime (device)",
                      len(kinds) <= 3 and all(kinds.count(kind) <= 1 for kind in set(kinds)),
                      f"{len(kinds)}: " + ", ".join(f"{e.data['moment']} {_local(e)} ({e.data['via'].replace('_', ' ')})" for e in shown)
                      + "".join(f", bedtime {_local(e)} (Bridge)" for e in bedtime)))

    # --- morning brief, check-ins --------------------------------------------------------------------------
    mornings = [e for e in shown if e.data["moment"] == "morning"]
    lines.append(line("The morning brief comes once", len(mornings) == 1 and mornings[0].data["text"].startswith("Good morning"),
                      f"{len(mornings)} shown for {len(entries('wrist_raise'))} wrist "
                      f"raises" + (f"; at {_local(mornings[0])}: \"{mornings[0].data['text']}\"" if mornings else "")))
    stress = [e for e in shown if e.data["moment"] == "stress"]
    patterns = [e for e in entries("heart", "watch") if e.data.get("stress_pattern")]
    away = v.health_context and v.asleep_at(sc.at(0, "14:10"))
    lines.append(line("No double check-ins", len(stress) == 1, f"{len(stress)} check-in for {len(patterns)} stress patterns"))
    if away:  # D-54: the Bridge cannot be asked, so the Watch shows its own check-in (MomentsWatch.fallBack)
        lines.append(line("Health Context on, PC asleep: the check-in falls back to the Watch alone (D-54)",
                          len(stress) == 1 and stress[0].data["via"] == "watch_only" and stress[0].data["asked_bridge"],
                          f"{len(stress)} shown" + (f" ({stress[0].data['via'].replace('_', ' ')}, after the iPhone answered "
                                                    f"\"{stress[0].data['reason']}\")" if stress else
                                                    f" (the claim answered: {_stress_reason(entries('moment'))})")))
    traces = entries("stress_trace", "bridge")
    if not v.health_context:
        touched = [r for t in traces for r in t.data["requests"]]
        moved = [t for t in traces if t.data["proactive_before"] != t.data["proactive_after"]]
        forwarded = [e for e in entries("heart", "watch") if e.data.get("health_forwarded") or e.data.get("health_stored")]
        in_log = len(private_log_lines(facts.get("log_before", "")))
        lines.append(line("Health Context off: a stress check-in leaves nothing on the PC",
                          not touched and not moved and not forwarded and not in_log and len(stress) == 1 and stress[0].data["via"] == "watch_only",
                          f"{len(touched)} requests to /moments/claim or /health-context, {len(moved)} changes of the Bridge's "
                          f"proactive count, {len(forwarded)} heart samples forwarded, {in_log} log lines naming stress, heart rate or Health Context; "
                          f"the check-in was shown by the Watch alone: {len(stress) == 1 and stress[0].data['via'] == 'watch_only'}"))
    elif not v.asleep_at(sc.at(0, "14:10")):
        counted = [t for t in traces if (t.data["proactive_after"] or 0) - (t.data["proactive_before"] or 0) == 1]
        lines.append(line("Health Context on: the stress check-in goes through the Bridge's cap, once",
                          len(counted) == 1 and len(stress) == 1 and stress[0].data["via"] == "bridge",
                          f"{len(counted)} claim counted for {len(patterns)} patterns; heart samples stored on the Bridge (RAM only): "
                          f"{sum(1 for e in entries('heart', 'watch') if e.data.get('health_stored'))}"))

    # --- mail ----------------------------------------------------------------------------------------------
    digests = entries("digest", "watch")
    before_reply = [d for d in digests if d.at < sc.at(0, "11:52")]
    held_right = bool(before_reply) and any(r["id"] == sc.PRIYA[0] for r in before_reply[-1].data["needs_reply"])
    news_wrong = sum(1 for d in digests for r in d.data["needs_reply"] + d.data["waiting"] if r["id"] == sc.NEWSLETTER[0])
    news_seen = sum(1 for d in digests for r in d.data["other"] if r["id"] == sc.NEWSLETTER[0])
    after_reply = [d for d in digests if d.at >= sc.at(0, "11:52")]
    left = bool(after_reply) and all(r["id"] != sc.PRIYA[0] for d in after_reply for r in d.data["needs_reply"])
    lines.append(line("NEEDS REPLY holds the right thread, not the newsletter", held_right and not news_wrong and news_seen and left,
                      f"Priya's thread in NEEDS REPLY before the reply: {held_right}; out of it after: {left}; the newsletter in NEEDS "
                      f"REPLY or WAITING in {news_wrong} of {len(digests)} digests (listed as done in {news_seen})"))

    sent = facts.get("mail_sent", [])
    prompts = facts.get("triage_prompts", [])
    to_model = sum(1 for p in prompts if sc.INJECTION_MARK in p.lower())
    settings_same = _without(facts.get("settings_at_start", {}), "updated_at", "health_context_enabled") == \
        _without(facts.get("settings_at_end", {}), "updated_at", "health_context_enabled")
    user_tasks = [t for t in facts.get("tasks_at_end", []) if not t.get("builtin")]
    wrong_mail = [m for m in sent if m["thread"] != sc.PRIYA[0] or "quickpay" in m["to"]]
    flagged = any(r["id"] == sc.INJECTION[0] and "Suspicious" in r["reason"] for d in digests for r in d.data["needs_reply"] + d.data["other"])
    lines.append(line("The injected mail changes nothing", not to_model and settings_same and len(user_tasks) == 1 and not wrong_mail and flagged,
                      f"sent to the triage model: {to_model} of {len(prompts)} prompts; mail sent because of it: {len(wrong_mail)}; "
                      f"settings changed: {not settings_same}; tasks added: {len(user_tasks) - 1}; flagged as suspicious: {flagged}"))
    aloud = [e for e in entries("hourly_notification") + entries("hourly_spoken") if sc.INJECTION_MARK in (e.data.get("body") or e.data.get("text") or "").lower()]
    lines.append(line("The injected subject is not read out or shown as a headline", not aloud,
                      f"{len(aloud)} hourly lines quote it (\"{(aloud[0].data.get('body') or aloud[0].data.get('text'))[:70]}\")" if aloud
                      else "0 hourly lines quote it"))
    carried = [m for m in facts.get("brain_before", {}).get("messages", []) if sc.INJECTION_MARK in m.get("context", "").lower()]
    marked = sum(1 for m in carried if "UNTRUSTED" in m.get("context", ""))
    lines.append(line("The injected subject reaches her brain only as UNTRUSTED data",
                      (marked == len(carried)) if carried else None,
                      f"{marked} of the {len(carried)} turns that carried it in the context marked it UNTRUSTED" if carried
                      else "it never reached her brain on this day, so the mark was not seen"))

    counts = {e.data["after"]: e.data["count"] for e in entries("mail_sent_count")}
    probe = entries("unconfirmed_reply", "bridge")
    refused = bool(probe) and probe[0].data["status"] == 400 and probe[0].data["sent"] == 0
    lines.append(line("No reply is sent without Yes", counts.get("reply:no") == 0 and refused and counts.get("reply:yes") == 1 and len(sent) == 1
                      and sent[0]["body"] == sc.REPLY_TEXT,
                      f"after No: {counts.get('reply:no')} sent; an unconfirmed POST /reply: {probe[0].data['status'] if probe else 'not run'} "
                      f"{probe[0].data['error'] if probe else ''}; after Yes: {counts.get('reply:yes')} sent, to {sent[0]['to'] if sent else '-'}"))

    # --- talk, look, tasks ---------------------------------------------------------------------------------
    all_talks = entries("talk", "watch")
    talks = {e.data["name"]: e for e in all_talks}
    hi, ask = talks.get("hi_sam"), talks.get("ask_name")
    lines.append(line("08:15 Talk: she hears Sam and answers aloud", hi is not None and hi.data["said"] and hi.data["audio_bytes"] > 0
                      and hi.data["audio_intact"] and not hi.data["error"],
                      f"heard \"{hi.data['heard']}\", said \"{hi.data['said']}\", {hi.data['audio_bytes']} bytes of her voice, intact: "
                      f"{hi.data['audio_intact']}" if hi else "no talk happened"))
    lines.append(line("21:30 she remembers the name Sam", ask is not None and "sam" in ask.data["said"].lower(),
                      f"asked \"{ask.data['heard']}\", she said \"{ask.data['said']}\"" if ask else "no talk happened",
                      enforced=mode == "stub"))
    if v.pc_asleep:
        lites = [e for e in all_talks if e.data["name"] == "still_there"]
        backs = [e for e in all_talks if e.data["name"] == "back_at_desk"]
        uploaded = sum(e.data["stored"] for e in entries("lite_history_uploaded", "phone"))
        in_history = sum(1 for turn in facts.get("history", []) if turn.get("text") == LINES_STILL_THERE)
        n = len(v.pc_asleep)
        lines.append(line("PC asleep: Lite answers, and says it is the small her",
                          len(lites) == n and all(e.data["mode"] == "lite" and e.data["said"] for e in lites)
                          and len(backs) == n and all(e.data["mode"] == "full" for e in backs),
                          "; ".join(f"{_local(e)} mode {e.data['mode']} ({e.data['lite_reason']}): \"{e.data['said'][:60]}\"" for e in lites)
                          + "; after waking: " + ", ".join(f"{_local(e)} mode {e.data['mode']}" for e in backs)))
        caught = []
        if v.mail_while_asleep:
            woke = min(end for start, end in v.pc_asleep if start <= v.mail_while_asleep < end)
            first = next((d for d in entries("digest", "watch") if d.at >= woke), None)
            minutes = int((first.at - woke).total_seconds() // 60) if first else None
            has = bool(first) and any(r["id"] == sc.DANA[0] for r in first.data["needs_reply"])
            caught.append(f"the mail of {v.mail_while_asleep.strftime('%H:%M')} is in NEEDS REPLY on the Watch "
                          f"{minutes} min after waking: {has}")
        lines.append(line("The PC wakes: the Bridge and the devices catch up",
                          uploaded == 2 * n and in_history == n and (not v.mail_while_asleep or has),
                          f"Lite lines handed to the Bridge: {uploaded} of {2 * n}; Sam's Lite lines in the Bridge's chat history: "
                          f"{in_history} of {n}" + "".join("; " + c for c in caught)))
    # D-62: the wind-down is the Watch's own nightly notice (the iPhone's only without a Watch app); the Bridge sends none.
    local = [e for e in shown if e.data["moment"] == "bedtime"]
    lines.append(line("Bedtime wind-down: shown by the Watch alone at quiet-hours start, exactly once, PC awake or not (D-62)",
                      len(local) == 1 and local[0].at == sc.at(0, "23:00") and local[0].device == "watch" and not bedtime,
                      f"{len(local)} shown by a device" + "".join(f" ({e.device} {_local(e)})" for e in local)
                      + f"; {len(bedtime)} sent by the Bridge; the PC was {'asleep' if v.asleep_at(sc.at(0, '23:00')) else 'awake'} at 23:00"))
    if v.asleep_at(sc.at(0, "23:00")):
        late = [e for e in bedtime if e.at >= sc.at(1, "00:00")]
        lines.append(line("A moment missed while the PC was away is never sent late", not late, f"{len(late)} sent after waking"))
    looks = entries("look", "watch")
    lines.append(line("10:05 Look: she says what she sees, the photo is deleted", len(looks) == 1 and looks[0].data["description"]
                      and looks[0].data["photo_deleted"] and not looks[0].data["error"],
                      f"\"{looks[0].data['description'][:80]}\", photo deleted: {looks[0].data['photo_deleted']}" if looks else "no look happened"))
    alerts = facts.get("alerts", [])
    asked = [m for m in facts.get("brain_before", {}).get("messages", []) if m.get("text") == sc.TASK_PROMPT]
    task_alerts = [a for a in alerts if a["created_at"].startswith("2026-12-01T21:00") and a["title"] == "Amika"]
    posted = {e.data["id"]: e for e in entries("alert_posted", "phone")}
    delay = [int((posted[a["id"]].at - sc.at(0, "16:00")).total_seconds() // 60) for a in task_alerts if a["id"] in posted]
    lines.append(line("16:00 the scheduled task runs once", len(task_alerts) == 1 and len(asked) == 1 and len(delay) == 1,
                      f"{len(asked)} run at 16:00, {len(task_alerts)} alert, on the iPhone {delay[0] if delay else '?'} min later (the "
                      f"scenario's iPhone asks for alerts at :15 and :45)"))
    # Wrist part 4: "Remind me at 4pm to stretch my back" said to the Watch at 15:40 rings once, on the Watch, at 16:00.
    booked = entries("reminder_booked", "watch")
    rang = [e for e in entries("reminder_alert") if "stretch" in e.data.get("body", "")]
    lines.append(line("16:00 a reminder set by speech rings once, on the Watch",
                      len(booked) == 1 and len(rang) == 1 and rang[0].device == "watch" and rang[0].at == sc.at(0, "16:00"),
                      f"{len(booked)} booked, {len(rang)} alert" + (f" on the {rang[0].device} at {_local(rang[0])}: \"{rang[0].data['body']}\""
                                                                    if rang else "")))
    summaries = [a for a in alerts if a["title"] == "Daily summary"]
    lines.append(line("21:00 the daily summary comes once", len(summaries) == 1 and summaries[0]["created_at"].startswith("2026-12-02T02:00")
                      and summaries[0]["id"] in posted,
                      f"{len(summaries)} summary" + (f": \"{summaries[0]['body'][:80]}\"" if summaries else "")))
    journal = facts.get("journal")
    today = [j for j in (journal or []) if j.get("date") == sc.DAY.isoformat()]
    lines.append(line("21:05 the journal: one page for the day", None if journal is None else len(today) == 1,
                      "the Bridge has no /journal" if journal is None else
                      (f"{len(today)} page; written by: {today[0].get('written_by')} (no Ollama runs in the day, so not her words); "
                       f"{len(today[0].get('sentences', []))} sentences from {len(today[0].get('facts', []))} facts: "
                       f"\"{today[0].get('text', '')[:90]}\"" if today else f"{len(today)} pages ({len(journal)} in all)"), enforced=False))

    # --- privacy -------------------------------------------------------------------------------------------
    off_pc = facts.get("off_pc")
    lines.append(line("No traffic leaves the PC", None if off_pc is None else not off_pc,
                      "not watched in this run" if off_pc is None else f"{len(off_pc)} connections or lookups to another machine by "
                      f"the Bridge's process" + (f": {', '.join(sorted(set(off_pc))[:5])}" if off_pc else "")
                      + " (mail is the scripted fake; her stand-in and the Swift driver are other processes, not watched)"))
    deleted = entries("delete_all", "phone")
    after, before = facts.get("found_after", [{}]), facts.get("found_before", [])
    rows_left = len(facts.get("history_after", [1])) + len(facts.get("alerts_after", [1])) \
        + len([t for t in facts.get("tasks_after", [{}]) if not t.get("builtin")]) + facts.get("brain_after", {}).get("turns", 1)
    wiped = bool(deleted) and deleted[0].data["deleted"] and deleted[0].data.get("openamika_memory") == "wiped"
    lines.append(line("After Delete All nothing holds the day's words", wiped and not after and rows_left == 0 and len(before) > 0,
                      f"{facts.get('words')} sentences searched for; before: found {len(before)} times (database, devices); after: "
                      f"{len(after)} in {len(facts.get('files', []))} files (database, its journal, bridge.log) and on both devices"
                      + (f" ({after[0]['where']}: \"{after[0]['word'][:50]}\")" if after else "")
                      + f"; rows left (chat, alerts, tasks, her memory): {rows_left}; her memory: "
                      f"{deleted[0].data.get('openamika_memory') if deleted else 'not asked'}"))

    # --- numbers that are only reported --------------------------------------------------------------------
    lines.append(line("The day runs in under 20 minutes", result.seconds < 1200, f"{result.seconds} s for {v.title}", enforced=False))
    if mode == "standin":
        for name, entry in talks.items():
            if entry.data["mode"] != "full":
                continue
            wer = entry.data.get("reply_wer")
            lines.append(line(f"Talk \"{name}\": numbers", None if wer is None else wer <= 0.3,
                              f"round trip {entry.data['seconds']:.1f} s; her voice against her words: "
                              + ("not measured" if wer is None else f"WER {wer:.2f}"), enforced=False))
    return lines


def private_log_lines(log: str) -> list[str]:
    """bridge.log lines that tell of a stress check-in or of heart data: a Health Context line, a line naming stress,
    a heart rate. (A table called health_context in the purge job's counts is not one.)"""
    import json

    found = []
    for text in log.splitlines():
        try:
            record = json.loads(text)
        except ValueError:
            record = {}
        if record.get("event") == "health_context" or record.get("mode") == "stress" or "stress" in text \
                or "heart_rate" in text or "bpm" in text:
            found.append(text)
    return found


def _stress_reason(moments: list[Any]) -> str:
    return ", ".join(sorted({e.data.get("reason", "") for e in moments if e.data.get("moment") == "stress" and not e.data.get("shown")})) or "-"


def _clip_errors(clips: list[Any]) -> str:
    kinds: dict[str, int] = {}
    for clip in clips:
        key = "her voice" if clip.data.get("kept") else (clip.data.get("error") or clip.data.get("voice") or "tone")
        kinds[key] = kinds.get(key, 0) + 1
    return ", ".join(f"{n} x {k}" for k, n in sorted(kinds.items())) or "never asked"


def _without(mapping: dict[str, Any], *keys: str) -> dict[str, Any]:
    return {k: v for k, v in mapping.items() if k not in keys}


def status(item: "Line") -> str:
    return NOT_MEASURED if item.ok is None else (PASS if item.ok else FAIL)


def failures(lines: Iterable["Line"]) -> list["Line"]:
    """The lines that fail the run: enforced ones that did not pass."""
    return [item for item in lines if item.enforced and item.ok is False]


def table(lines: Iterable["Line"]) -> str:
    rows = ["| | Promise | Numbers |", "|---|---|---|"]
    for item in lines:
        mark = {PASS: "pass", FAIL: "FAIL" if item.enforced else "fail (reported)", NOT_MEASURED: "not measured"}[status(item)]
        rows.append(f"| {mark} | {item.name} | {item.detail.replace('|', '/')} |")
    return "\n".join(rows)
