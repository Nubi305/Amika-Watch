"""The day as a diary: what happened, in order, in sentences a person can read (markdown)."""
from __future__ import annotations

from typing import Any, Optional


def _sentence(entry: Any) -> Optional[str]:
    d, kind, device = entry.data, entry.kind, entry.device
    who = "The Watch" if device == "watch" else "The iPhone"
    if kind in ("pc_on", "heart_high", "sam_deletes"):
        return d["text"]
    if kind == "wrist_raise":
        return "Sam raises his wrist."
    if kind == "mail_arrived":
        return f"Mail arrives from {d['sender'].split(' <')[0]}: \"{d['subject']}\"."
    if kind == "sam_says":
        return f"Sam holds the Talk button: \"{d['text']}\""
    if kind == "talk":
        if d.get("error"):
            return f"Talk fails: {d['error']}."
        how = {"lite": "The small Amika on the iPhone answers", "full": "Amika answers"}.get(d["mode"], "Amika answers")
        voice = {"amika": "in her own voice", "system_voice": "in the system voice", "text_only": "as text only"}.get(d.get("voice", ""), "")
        return f"{how} {voice}: \"{d['said']}\"".replace("  ", " ")
    if kind == "task_scheduled":
        return f"On the iPhone Sam sets a task for 16:00 every day: \"{d['prompt']}\""
    if kind == "look":
        return f"Sam taps Look. The iPhone takes a photo, Amika says: \"{d['description']}\" The photo is " \
               f"{'deleted' if d['photo_deleted'] else 'NOT deleted'}."
    if kind == "digest":
        needs = ", ".join(f"{row['sender']} (\"{row['subject'][:50]}\")" for row in d["needs_reply"]) or "nobody"
        tap = " The Watch taps his wrist." if d.get("haptic") else ""
        return f"The digest changes. NEEDS REPLY: {needs}; waiting: {len(d['waiting'])}; done or FYI: {len(d['other'])}.{tap}"
    if kind == "sam_dictates":
        return f"Sam dictates a reply to Priya: \"{d['text']}\" The Watch asks \"Send?\" and he says {d['answer'].capitalize()}."
    if kind == "reply_not_sent":
        return "Nothing is sent."
    if kind == "reply":
        return "The reply is sent." if d["success"] else f"The reply fails: {d['error']}."
    if kind == "unconfirmed_reply":
        return f"(A request to send without the confirmation is refused by the Bridge: {d['status']} {d['error']}.)"
    if kind == "night_claim":
        return f"(A check-in asked of the Bridge in the night, past the Watch, is {'let through' if d['allowed'] else 'refused'}: {d['reason'].replace('_', ' ') or d['status']}.)"
    if kind == "moment":
        if d["shown"]:
            alone = ""
            if d["via"] == "watch_only":
                alone = " (the Watch alone; the PC could not be asked)" if d.get("asked_bridge") else " (the Watch alone; nothing goes to the PC)"
            return f"Amika{alone}: \"{d['text']}\""
        return f"No {d['moment']} moment: {d['reason'].replace('_', ' ')}."
    if kind == "heart":
        return None
    if kind == "hourly_spoken":
        voice = {"amika_clip": "in her own voice", "stock_clip": "in the stock voice (Kokoro)"}.get(
            d["voice"], "in the system voice, after his tap")
        return f"A tap and a chime on the wrist. \"{d['text']}\" ({voice})"
    if kind == "hourly_notification" and device == "phone":
        return f"The Watch is off his wrist, so the iPhone says it: \"{d['body']}\""
    if kind == "alert_posted":
        return f"A notification on the iPhone, \"{d['title']}\": \"{d['body']}\""
    if kind == "pc_asleep":
        return "The PC goes to sleep."
    if kind == "pc_awake":
        return "The PC wakes."
    if kind == "state":
        return "Sam puts the Watch on its charger." if d["charging"] else "Sam puts the Watch back on."
    if kind == "lite_history_uploaded":
        return f"The iPhone hands the {d['stored']} lines of the Lite talk to the Bridge, so she knows what was said."
    if kind == "delete_all":
        return f"The iPhone: \"{d['line']}\". Her memory on the PC: {d.get('openamika_memory') or 'not reached'}."
    return None


def diary(result: Any) -> str:
    out = [f"### {result.variant.title}", ""]
    day, quiet = None, 0
    for entry in result.timeline:
        if entry.kind == "hourly_silent":
            quiet += 1
            continue
        text = _sentence(entry)
        if text is None:
            continue
        if quiet and entry.kind != "moment":
            out.append(f"- *{quiet} quiet {'hour passes' if quiet == 1 else 'hours pass'}: no tap, no sound.*")
            quiet = 0
        if entry.at.date() != day:
            day = entry.at.date()
            out += ["", f"**{entry.at.strftime('%A %-d %B %Y')}**", ""]
        out.append(f"- **{entry.at.strftime('%H:%M')}** {text}")
    return "\n".join(out) + "\n"
