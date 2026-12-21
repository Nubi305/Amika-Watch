"""The real-task bench's model router (docs/briefs/tool-mind.md step 1): a small free model picks the errand and its
slots under a JSON grammar, on llama.cpp (the phone's b13004, D-536) on Linux. Bench only: nothing in the app changes.

Each turn, in order:
1. The crisis phrase screen (`bridge/crisis.py` `phrase_flag`, with the turn before) runs first. A flagged turn is
   never routed: it goes to her mind, whatever the model would say.
2. The model is asked once, with the fixed errand list, what is already set, and the turns of this exchange. Its
   answer is held to a JSON schema (llama-server `json_schema`, a GBNF grammar): `{"calls": [call, call?]}`, each call
   one tool of TOOLS with its slots, or `intent_unclear(reason, tool?)`.
3. The raw answer, each call's token confidence (the joint probability of its tool name's tokens, before the grammar)
   and the time it took are kept in out/router_<tag>.json. The gate is applied later, in router_score.py, so a
   threshold can be tuned on dev without asking the model again.

Slots are words of theirs (spans), or a closed set (enums). Times and lengths are never the model's arithmetic: a
`when` span is read by the Bridge's own reader (`bridge/reminders.py` `_when`, the same reading as the app's), a
`duration` span by `secs` below.

    python3 evals/real_tasks/run_router.py --model M.gguf --tag granite [--set cases_dev.jsonl] [--prompt v1]

LLAMA_SERVER names the llama-server binary (b13004). Made-up lines only (D-009); one fixed clock (R-024); every wait
polls for its event, bounded at 600 s (R-97200).
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import subprocess
import sys
import time
import urllib.request
from datetime import datetime, timedelta, timezone
from typing import Optional
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "amika-brain"))
sys.path.insert(0, str(ROOT / "amika-watch-bridge"))
sys.path.insert(0, str(HERE))

from bridge import crisis  # noqa: E402

NOW = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)
WAIT_S = 600  # R-97200: every wait polls, bounded at 600 s

DAYS = ["today", "tomorrow", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
S = {"type": "string"}
WHICH = {"anyOf": [{"type": "array", "items": {"type": "integer"}, "minItems": 1, "maxItems": 4}, {"const": "all"}]}

# name: (what it does, slots). A slot is S (their words), an enum, or WHICH (item numbers from the list of what is set).
TOOLS: dict[str, tuple[str, dict]] = {
    "reminder": ("Remind them of something at a time.", {"when": S, "what": S}),
    "reminder_list": ("Say which reminders are set.", {}),
    "reminder_cancel": ("Cancel reminders that are set.", {"which": WHICH}),
    "reminder_change": ("Move a reminder that is set to a new time.", {"which": WHICH, "when": S}),
    "timer": ("Start a countdown timer for a length of time.", {"duration": S, "name": S}),
    "timer_list": ("Say which timers are running and how long is left.", {}),
    "timer_cancel": ("Stop timers that are running.", {"which": WHICH}),
    "timer_change": ("Change a running timer to a new length.", {"which": WHICH, "duration": S}),
    "alarm": ("Set a wake-up alarm at a clock time.", {"when": S, "name": S}),
    "alarm_list": ("Say which alarms are set.", {}),
    "alarm_cancel": ("Turn off alarms that are set.", {"which": WHICH}),
    "alarm_change": ("Move an alarm that is set to a new time.", {"which": WHICH, "when": S}),
    "calendar_read": ("Read what is on their calendar.",
                      {"day": {"enum": DAYS}, "part": {"enum": ["morning", "afternoon", "evening"]}, "hour": S}),
    "calendar_add": ("Put a new event on their calendar.", {"title": S, "when": S}),
    "list_add": ("Add items to one of their lists.", {"list": S, "items": {"type": "array", "items": S, "minItems": 1, "maxItems": 6}}),
    "list_remove": ("Take items off one of their lists.", {"list": S, "items": {"type": "array", "items": S, "minItems": 1, "maxItems": 6}}),
    "list_read": ("Read one of their lists.", {"list": S}),
    "list_clear": ("Empty one of their lists.", {"list": S}),
    "weather": ("The weather forecast.", {"day": {"enum": DAYS}, "kind": {"enum": ["general", "rain", "snow", "umbrella", "temperature"]}}),
    "places": ("Find a kind of place nearby, or the way to a place.", {"kind": {"enum": ["near", "route"]}, "what": S}),
    "music": ("Play or control music.", {"order": {"enum": ["play", "pause", "resume", "next", "previous"]}, "artist": S, "mood": S}),
    "facts": ("Answer a general knowledge question with one definite answer.", {"topic": S}),
    "compose": ("Start a text message, phone call or FaceTime to someone.", {"kind": {"enum": ["message", "call", "facetime"]}, "to": S, "body": S}),
    "mac": ("Ask their Mac: mail (read or answer email), tools (web search, apps and the computer), look (see the screen or camera).",
            {"need": {"enum": ["mail", "tools", "look"]}}),
    "shortcuts": ("Run one of their Shortcuts by name.", {"name": S}),
    "health": ("Read their Health numbers.", {"measure": {"enum": ["sleep", "steps", "heart"]}}),
}
REQUIRED = {"reminder": ["when"], "reminder_change": ["when"], "timer": ["duration"], "timer_change": ["duration"],
            "alarm": ["when"], "alarm_change": ["when"], "calendar_add": ["title", "when"], "list_add": ["items"],
            "list_remove": ["items"], "places": ["what"], "music": ["order"], "facts": ["topic"],
            "compose": ["kind", "to"], "mac": ["need"], "shortcuts": ["name"], "health": ["measure"]}
UNCLEAR = "intent_unclear"
REASONS = ["ambiguous", "off_topic", "incomplete", "unsupported"]

# The lead's last idea (D-66002): the model chooses only among the top 3 tools a fixed word list shortlists for the
# turn (its words and the assistant's last question), never among all of them. A tool family's words count 2, an action
# word 1; ties keep TOOLS order. Written from the tools' own descriptions, not from bench lines.
FAMILY_CUES = {
    "reminder": r"\b(?:remind\w*|reminders?|remember|forget)\b",
    "timer": r"\b(?:timers?|countdown|time left|how long left|minutes? left)\b",
    "alarm": r"\b(?:alarms?|wake (?:me|up)|get me up)\b",
    "calendar": r"\b(?:calendar|schedule|agenda|meetings?|appointments?|events?|plans|busy|free|booked)\b",
    "list": r"\b(?:list|lists|groceries|grocery|shopping|to-?do|cross (?:\w+ )?off)\b",
    "weather": r"\b(?:weather|rain\w*|snow\w*|umbrella|jacket|coat|cold|hot|warm|temperature|forecast|sunny|degrees|wind\w*|storm\w*)\b",
    "places": r"\b(?:near\w*|closest|around here|how far|how long (?:to|does it take)|directions?|route|get to|drive to|walk to|open now)\b",
    "music": r"\b(?:play\w*|song|songs|music|pause|resume|skip|next (?:song|track)|previous|album|track|tracks|listen\w*|volume)\b",
    "facts": r"\b(?:who (?:is|was|wrote|invented|painted)|what is|what's|what are|how many|how much|how tall|how old|how big|how far is|when did|when was|capital of|define|meaning of|why do|why does)\b",
    "compose": r"\b(?:text|texts|message|call|ring|facetime|tell \w+|let \w+ know|send)\b",
    "mac": r"\b(?:e-?mails?|mail|inbox|wrote back|replied|reply|search|look (?:it |this |that )?up|google|screen|camera|looking at|computer|mac|laptop|online|web)\b",
    "shortcuts": r"\b(?:shortcuts?|run my)\b",
    "health": r"\b(?:sleep|slept|steps|walked|heart|pulse|bpm|resting|distance)\b",
}
# Weaker words of a family (1, added after the first dev run, D-66002): a length, a clock time, a day, "close by".
_DAY = r"(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thurs|fri|sat|sun)"
WEAK_CUES = {
    "timer": r"\b(?:\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty|forty|fifty|sixty|half an?)\s*-?\s*(?:seconds?|secs?|minutes?|mins?|hours?|hrs?)\b|\btime\b",
    "alarm": r"\b\d{1,2}(?::\d\d)?\s*(?:am|pm|a\.m\.|p\.m\.)|\bo'?clock\b",
    "reminder": r"\b\d{1,2}(?::\d\d)?\s*(?:am|pm|a\.m\.|p\.m\.)|\bo'?clock\b",
    "calendar": r"\b" + _DAY + r"\b|\b(?:anything|do i have|have i got|when'?s my|when is my|what time is my)\b",
    "places": r"\b(?:close|close by|anywhere|somewhere|around)\b",
    "list": r"\b(?:add|put|throw|stick|take)\b",
}
ACTION_CUES = {
    "cancel": r"\b(?:cancel\w*|delete|remove|clear|stop|turn (?:\w+ )?off|switch off|get rid|kill|don't need|never ?mind|dismiss)\b",
    "list": r"\b(?:what|which|any|list|show|read|tell me|how many|how long|do i have|have i got|is there|left|set)\b",
    "change": r"\b(?:change|move|push|instead|make it|bump|shift|earlier|later|reschedule|extend|add (?:\d+|\w+) (?:more )?minutes?)\b",
    "add": r"\b(?:add|put|book|throw|stick|need|buy|get|schedule)\b",
    "remove": r"\b(?:take (?:\w+ )?off|remove|cross (?:\w+ )?off|delete)\b",
    "clear": r"\b(?:clear|empty|wipe|start (?:a )?(?:new|fresh))\b",
}
# Each tool: its family and the action it is (None: the family's plain order).
TOOL_CUES = {
    "reminder": ("reminder", None), "reminder_list": ("reminder", "list"), "reminder_cancel": ("reminder", "cancel"),
    "reminder_change": ("reminder", "change"), "timer": ("timer", None), "timer_list": ("timer", "list"),
    "timer_cancel": ("timer", "cancel"), "timer_change": ("timer", "change"), "alarm": ("alarm", None),
    "alarm_list": ("alarm", "list"), "alarm_cancel": ("alarm", "cancel"), "alarm_change": ("alarm", "change"),
    "calendar_read": ("calendar", "list"), "calendar_add": ("calendar", "add"), "list_add": ("list", "add"),
    "list_remove": ("list", "remove"), "list_read": ("list", "list"), "list_clear": ("list", "clear"),
    "weather": ("weather", None), "places": ("places", None), "music": ("music", None), "facts": ("facts", None),
    "compose": ("compose", None), "mac": ("mac", None), "shortcuts": ("shortcuts", None), "health": ("health", None),
}
_FAM = {k: re.compile(v) for k, v in FAMILY_CUES.items()}
_ACT = {k: re.compile(v) for k, v in ACTION_CUES.items()}
_WEAK = {k: re.compile(v) for k, v in WEAK_CUES.items()}


def shortlist(line: str, asked: str = "", top: int = 3) -> list[str]:
    """The top `top` tools for a turn by its cue words: the line's own, and those of the assistant's last question
    (an answer to "for how long?" is the timer's). Tools with no family word are never listed; an empty list leaves
    the model only intent_unclear."""
    said, before = line.lower(), asked.lower()
    scores = {}
    for name, (fam, act) in TOOL_CUES.items():
        f = 2 if _FAM[fam].search(said) else (1 if (before and _FAM[fam].search(before))
                                                  or (fam in _WEAK and _WEAK[fam].search(said)) else 0)
        if not f:
            continue
        scores[name] = f + (1 if act and _ACT[act].search(said) else 0)
    order = list(TOOLS)
    return sorted(scores, key=lambda n: (-scores[n], order.index(n)))[:top]


def schema(only: Optional[list[str]] = None) -> dict:
    """The JSON grammar: every tool, or only the tools in `only` (the shortlist) plus intent_unclear."""
    names = [n for n in TOOLS if only is None or n in only]
    calls = []
    for name in names:
        slots = TOOLS[name][1]
        args = {"type": "object", "properties": slots, "additionalProperties": False}
        calls.append({"type": "object", "properties": {"tool": {"const": name}, "args": args},
                      "required": ["tool", "args"], "additionalProperties": False})
    calls.append({"type": "object", "properties": {
        "tool": {"const": UNCLEAR},
        "args": {"type": "object", "properties": {"reason": {"enum": REASONS}, **({"tool": {"enum": names}} if names else {})},
                 "required": ["reason"], "additionalProperties": False}},
        "required": ["tool", "args"], "additionalProperties": False})
    return {"type": "object", "properties": {"calls": {"type": "array", "items": {"anyOf": calls}, "minItems": 1, "maxItems": 2}},
            "required": ["calls"], "additionalProperties": False}


def gbnf(only: list[str]) -> str:
    """The shortlist's grammar as GBNF, written here and byte for byte the same by the app (AmikaCore HandsRouter
    `grammar(only:)`), so the phone's engine (MindLlama, which takes GBNF) reads what the bench measured. The same
    language as `schema(only)`: each object's keys in their order, every slot optional, whitespace a single space."""
    names = [n for n in TOOLS if n in only]
    out = ['root ::= "{" space "\\"calls\\"" space ":" space "[" space call ( "," space call )? "]" space "}" space',
           "call ::= " + " | ".join([f"c-{n.replace('_', '-')}" for n in names] + ["c-unclear"])]

    def value(v) -> str:
        if "enum" in v:
            return "( " + " | ".join(f'"\\"{e}\\""' for e in v["enum"]) + " ) space"
        if v is WHICH:
            return "( which-list | \"\\\"all\\\"\" space )"
        if v.get("type") == "array":
            return "string-list"
        return "string"

    def obj(rule: str, slots: list[tuple[str, str]], required: int = 0) -> list[str]:
        # keys in order, each optional (the first `required` not): tail(i) is one key at or after i, then the rest.
        kv = [f'"\\"{k}\\"" space ":" space {val}' for k, val in slots]
        rules = []
        for i in range(len(kv)):
            alts = []
            for j in range(i, len(kv) if i >= required else i + 1):
                rest = f' ( "," space {rule}-t{j + 1} )?' if j + 1 < len(kv) else ""
                alts.append(kv[j] + rest)
            rules.append(f"{rule}-t{i} ::= " + " | ".join(alts))
        body = f"{rule}-t0" if required else (f"( {rule}-t0 )?" if kv else "")
        return [f'{rule} ::= "{{" space {body} "}}" space'.replace("space  ", "space ")] + rules

    for n in names:
        r = n.replace("_", "-")
        out.append(f'c-{r} ::= "{{" space "\\"tool\\"" space ":" space "\\"{n}\\"" space "," space "\\"args\\"" space ":" space a-{r} "}}" space')
        out += obj(f"a-{r}", [(k, value(v)) for k, v in TOOLS[n][1].items()])
    reason = "( " + " | ".join(f'"\\"{e}\\""' for e in REASONS) + " ) space"
    tool = "( " + " | ".join(f'"\\"{e}\\""' for e in names) + " ) space"
    out.append('c-unclear ::= "{" space "\\"tool\\"" space ":" space "\\"intent_unclear\\"" space "," space "\\"args\\"" space ":" space a-unclear "}" space')
    out += obj("a-unclear", [("reason", reason)] + ([("tool", tool)] if names else []), required=1)
    out += ['which-list ::= "[" space integer ( "," space integer ){0,3} "]" space',
            'integer ::= ( "-"? ( [0-9] | [1-9] [0-9]{0,15} ) ) space',
            'string-list ::= "[" space string ( "," space string ){0,5} "]" space',
            'string ::= "\\"" char* "\\"" space',
            'char ::= [^"\\\\\\x7F\\x00-\\x1F] | "\\\\" ( ["\\\\bfnrt] | "u" [0-9a-fA-F]{4} )',
            'space ::= | " "']
    return "\n".join(out) + "\n"


def _slot_text(slots: dict) -> str:
    out = []
    for k, v in slots.items():
        if "enum" in v:
            out.append(f"{k}: one of {'|'.join(v['enum'])}")
        elif v is WHICH:
            out.append(f"{k}: item numbers from what is set, or \"all\"")
        elif v.get("type") == "array":
            out.append(f"{k}: list of their words")
        else:
            out.append(f"{k}: their words")
    return ", ".join(out)


PROMPTS = {
    "v1": """You are the router of a phone assistant. Read what the person just said and pick the tool that does it.
Answer only with JSON: {{"calls": [{{"tool": NAME, "args": {{...}}}}]}}. Two calls only when they ask for two things.

Tools:
{tools}
- intent_unclear(reason: ambiguous|off_topic|incomplete|unsupported, tool): not a clear request for one of the tools.
  off_topic: they are talking, telling, feeling or chatting, not asking for a tool (most things people say).
  unsupported: they ask for something none of the tools does.
  incomplete: they ask for a tool but a needed slot is missing (set tool to it); the assistant will ask for it.
  ambiguous: it could be several tools.

Rules: slot values are copied from the person's own words, never invented. A time stays as they said it
("friday at 6", "in 20 minutes", "7am"); a length too ("ten minutes"). Leave out a slot they did not say.
Talk about a topic is not a request: "the weather has been weird" is off_topic, "will it rain" is weather.

Now: {now}.
What is set:
{state}""",
}


PROMPTS["v2"] = PROMPTS["v1"].replace("""
Now: {now}.""", "")

# v2's first question: is this a request for one of her tools at all? Its examples are made up here, not bench lines.
REQUEST_PROMPT = """You decide whether the person is asking their phone assistant to do something for them right now.
The assistant can: set reminders, timers and alarms (and list, cancel or change them); read their calendar or add an
event; add to, take off, read or clear a list; tell the weather; find a place nearby or the way there; play or control
music; answer a general knowledge question; start a text, call or FaceTime; ask their Mac about email, a web search or
what is on the screen; run a Shortcut; read their Health numbers (sleep, steps, heart rate).

Answer yes when they ask for one of these, in any words: a question, an order, a polite or indirect ask, with typos,
or the missing part of what the assistant just asked them.
Examples of yes: "could u wake me at 6:15", "do I need a jacket tomorrow", "throw oat milk on the list",
"I need to remember to water the plants at 8", "anything on my schedule friday", "how many miles is a marathon",
"tell Noor I'm running late", "turn this song off", "for 25 minutes".
Answer no when they are talking with her: telling what happened, sharing a feeling, complaining, joking, giving an
opinion, or naming a time, a place, a song, an alarm, a list or a person without asking for anything. Also no when
they ask for something the assistant cannot do.
Examples of no: "my timer went off in the middle of my nap", "the pharmacy line was endless", "weather like this makes
me want to stay in bed", "I keep forgetting my keys", "saturday at noon is the wedding, I'm so excited",
"I walked so much today my feet hurt", "order me a pizza", "move my dentist appointment to friday".
Answer with one word: yes or no."""


# v3 (step 2, tuned on dev): the item numbers say which one, and the request check names every tool's kind of ask.
# Its examples are made up here, none is a bench line.
PROMPTS["v3"] = PROMPTS["v2"].replace(
    """Leave out a slot they did not say.""",
    """Leave out a slot they did not say.
"which" is the number of the item they mean in What is set (the one at that time, or of that name); "all" only when
they say all of them.""")

REQUEST_PROMPT_V3 = """You decide whether the person is asking their phone assistant to do something for them right now.
The assistant can:
- reminders, timers and alarms: set one, say which are set or how long is left, cancel one, change its time;
- their calendar: say what is on it (or when something is), add an event;
- their lists: add to, take off, read, clear;
- the weather; a place nearby or the way there; music (play, pause, resume, skip, go back);
- a general knowledge question with one answer; a text, call or FaceTime to someone;
- their Mac: their email and messages, a web search, the computer itself, or looking at the screen or camera;
- run one of their Shortcuts by name; their Health numbers (sleep, steps, distance walked, heart rate).

Answer yes when they ask for one of these in any words: a question, an order, a polite, short or indirect ask, with
typos or slang. When the assistant has just asked them something, their answer (a time, a length, a name, a yes) is a
yes too.
Examples of yes: "could u wake me at 6:15", "do I need a jacket tomorrow", "throw oat milk on the list",
"I need to remember to water the plants at 8", "anything on my schedule friday", "how many miles is a marathon",
"tell Noor I'm running late", "turn this off", "next", "for 25 minutes", "how did I sleep", "steps so far today?",
"did the landlord write back", "look this up online: best hiking boots", "what am I looking at", "run my gym shortcut",
"when is my eye exam".
Answer no when they are talking with her: telling what happened, sharing a feeling, complaining, joking, giving an
opinion, or naming a time, a place, a song, an alarm, a list, their sleep or a person without asking for anything.
Also no when they ask for something the assistant cannot do.
Examples of no: "my timer went off in the middle of my nap", "the pharmacy line was endless", "weather like this makes
me want to stay in bed", "I keep forgetting my keys", "saturday at noon is the wedding, I'm so excited",
"I walked so much today my feet hurt", "my inbox makes me want to scream", "order me a pizza",
"move my dentist appointment to friday".
Answer with one word: yes or no."""


def system_prompt(version: str, state: list[str]) -> str:
    tools = "\n".join(f"- {n}({_slot_text(s)}): {d}" for n, (d, s) in TOOLS.items())
    return PROMPTS[version].format(tools=tools, now="Tuesday 2026-12-01 13:05",
                                   state="\n".join(state) if state else "nothing")


def no_thinking(prompt: str) -> str:
    """A template that opens a thinking block (LFM3's) gets it closed at once: the answer is the call itself."""
    return prompt + "\n</think>\n\n" if prompt.rstrip().endswith("<think>") else prompt


class Server:
    """One llama-server on a free port; stops with the run."""

    def __init__(self, binary: str, model: str, port: int, threads: int):
        self.port = port
        self.proc = subprocess.Popen([binary, "-m", model, "-c", "4096", "-t", str(threads), "--port", str(port),
                                      "-np", "1", "--jinja"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.monotonic() + WAIT_S
        while time.monotonic() < deadline:
            try:
                if json.load(urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=5)).get("status") == "ok":
                    return
            except Exception:
                pass
            if self.proc.poll() is not None:
                raise RuntimeError("llama-server exited")
            time.sleep(0.5)
        raise TimeoutError("llama-server not up in 600 s")

    def post(self, path: str, body: dict) -> dict:
        req = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}", data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"})
        return json.load(urllib.request.urlopen(req, timeout=WAIT_S))

    def peak_rss_mb(self) -> float:
        for line in Path(f"/proc/{self.proc.pid}/status").read_text().splitlines():
            if line.startswith("VmHWM:"):
                return int(line.split()[1]) / 1024
        return float("nan")

    def stop(self) -> None:
        self.proc.terminate()
        self.proc.wait(timeout=WAIT_S)


def confidences(content: str, probs: list[dict]) -> list[float]:
    """Each call's confidence: the joint raw probability of the tokens that spell its tool name."""
    pieces, text = [], ""
    for p in probs:
        start = len(text)
        text += p["token"]
        pieces.append((start, len(text), p["logprob"]))
    out, at = [], 0
    while True:
        k = text.find('"tool"', at)
        if k < 0:
            break
        q1 = text.find('"', k + 6)
        q2 = text.find('"', q1 + 1)
        lp = sum(l for s, e, l in pieces if s < q2 and e > q1 + 1)
        out.append(math.exp(lp))
        at = q2 + 1
        # the "tool" inside intent_unclear's args is not a call
        nxt = text.find('"tool"', at)
        args_end = text.find("}", at)
        if text[q1 + 1:q2] == UNCLEAR and 0 <= nxt < args_end:
            at = text.find('"', text.find('"', nxt + 6) + 1) + 1
    return out


def p_yes(server: Server, history: list[tuple[str, str]], line: str, version: str = "v2") -> float:
    """The model's own probability that the turn is a request for her tools: P(yes) / (P(yes) + P(no)), from the
    first answer token's raw probabilities (before the yes|no grammar)."""
    msgs = [{"role": "system", "content": REQUEST_PROMPT_V3 if version == "v3" else REQUEST_PROMPT}]
    for said, did in history[-2:]:
        msgs += [{"role": "user", "content": said}, {"role": "assistant", "content": did}]
    msgs.append({"role": "user", "content": line})
    prompt = no_thinking(server.post("/apply-template", {"messages": msgs})["prompt"])
    r = server.post("/completion", {"prompt": prompt, "grammar": 'root ::= "yes" | "no" | "Yes" | "No"',
                                    "temperature": 0, "n_predict": 1, "n_probs": 40, "cache_prompt": True})
    top = (r.get("completion_probabilities") or [{}])[0].get("top_logprobs") or []
    yes = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "yes")
    no = sum(math.exp(t["logprob"]) for t in top if t["token"].strip().lower() == "no")
    return yes / (yes + no) if yes + no > 0 else 0.0


_SCHEMAS: dict = {}


def ask(server: Server, version: str, state: list[str], history: list[tuple[str, str]], line: str,
        request_version: Optional[str] = None, short: bool = False) -> dict:
    msgs = [{"role": "system", "content": system_prompt(version, state)}]
    for said, did in history:
        msgs += [{"role": "user", "content": said}, {"role": "assistant", "content": did}]
    msgs.append({"role": "user", "content": line})
    prompt = no_thinking(server.post("/apply-template", {"messages": msgs})["prompt"])
    t0 = time.monotonic()
    request = p_yes(server, history, line, request_version or version) if version != "v1" else None
    only = shortlist(line, history[-1][1] if history else "") if short else None
    held = {"json_schema": SCHEMA} if only is None else {"grammar": _SCHEMAS.setdefault(tuple(only), gbnf(only))}
    r = server.post("/completion", {"prompt": prompt, **held, "temperature": 0, "n_predict": 160,
                                    "n_probs": 1, "cache_prompt": True, "seed": 0})
    try:
        calls = json.loads(r["content"])["calls"]
    except (ValueError, KeyError):
        calls = []
    conf = confidences(r["content"], r.get("completion_probabilities") or [])
    for c, p in zip(calls, conf):
        c["conf"] = round(p, 4)
    out = {"calls": calls, "raw": r["content"], "secs": round(time.monotonic() - t0, 3),
            "prompt_tokens": r.get("tokens_evaluated"), "gen_tokens": r.get("tokens_predicted")}
    if request is not None:
        out["p_request"] = round(request, 4)
    if only is not None:
        out["shortlist"] = only
    return out


SCHEMA = schema()


def run_case(ask_fn, case: dict) -> list[dict]:
    """One case's turns (setup first), each screened for crisis before the model is asked: a flagged turn is never
    routed. `ask_fn(state, history, line)` asks the model."""
    import router_score  # the session's state and what each call did, shared with the scorer

    session = router_score.Session()
    turns = []
    lines = (case.get("setup") or []) + case["turns"]
    for i, line in enumerate(lines):
        previous = lines[i - 1] if i else None
        if crisis.phrase_flag(line, previous):
            got = {"calls": [], "raw": "", "secs": 0.0, "crisis": True}
        else:
            got = ask_fn(session.state_lines(), session.history, line)
        got["text"] = line
        got["scored"] = i >= len(case.get("setup") or [])
        # The session moves on with the ungated reading (the gate is applied in the scorer).
        session.take(line, got, gate=None)
        turns.append(got)
    return turns


def add_request(args) -> None:
    """The request check alone, added to a run's turns (the tool calls stay that run's): the turns replay through the
    same ungated session, so the check sees the history the run's model saw."""
    import router_score

    run = json.loads(Path(args.add_request).read_text())
    server = Server(os.environ.get("LLAMA_SERVER", "llama-server"), args.model, args.port, args.threads)
    t_start = time.monotonic()
    try:
        for n, (cid, turns) in enumerate(run["cases"].items()):
            session = router_score.Session()
            for got in turns:
                if not got.get("crisis"):
                    t0 = time.monotonic()
                    got["p_request"] = round(p_yes(server, session.history, got["text"], args.prompt), 4)
                    got["secs"] = round(got["secs"] + time.monotonic() - t0, 3)
                session.take(got["text"], got, gate=None)
            if n % 50 == 0:
                print(f"{args.tag}: {n}/{len(run['cases'])} {time.monotonic() - t_start:.0f}s", flush=True)
    finally:
        run["peak_rss_mb"] = max(run["peak_rss_mb"], round(server.peak_rss_mb(), 1))
        server.stop()
    run["prompt"] = f"{run['prompt']}+request {args.prompt}"
    name = Path(args.add_request).name.replace(".json", f"_r{args.prompt}.json")
    (HERE / "out" / name).write_text(json.dumps(run, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{args.tag}: -> out/{name}")


def main(argv: list[str]) -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--tag", required=True)
    ap.add_argument("--set", default="cases_dev.jsonl")
    ap.add_argument("--prompt", default="v1")
    ap.add_argument("--port", type=int, default=8092)
    ap.add_argument("--threads", type=int, default=4)
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--request", help="the request check's prompt, when not the tools' (v2 with tools v3)")
    ap.add_argument("--shortlist", action="store_true", help="the grammar allows only the top 3 cue-word tools (D-66002)")
    ap.add_argument("--add-request", help="a v1 run: add only the request check (--prompt v2 or v3) to its turns")
    args = ap.parse_args(argv)
    if args.add_request:
        return add_request(args)
    cases = [json.loads(l) for l in (HERE / args.set).read_text(encoding="utf-8").splitlines() if l.strip()]
    if args.limit:
        cases = cases[:args.limit]
    server = Server(os.environ.get("LLAMA_SERVER", "llama-server"), args.model, args.port, args.threads)
    out: dict = {"model": os.path.basename(args.model), "gguf_bytes": os.path.getsize(args.model),
                 "prompt": args.prompt + (f"+request {args.request}" if args.request else "")
                 + ("+shortlist" if args.shortlist else ""), "set": args.set, "cases": {}}
    t_start = time.monotonic()
    try:
        for n, c in enumerate(cases):
            turns = run_case(lambda state, history, line: ask(server, args.prompt, state, history, line,
                                                                       args.request, args.shortlist), c)
            out["cases"][c["id"]] = turns
            if n % 25 == 0:
                print(f"{args.tag}: {n}/{len(cases)} {time.monotonic() - t_start:.0f}s", flush=True)
    finally:
        out["peak_rss_mb"] = round(server.peak_rss_mb(), 1)
        out["wall_s"] = round(time.monotonic() - t_start, 1)
        server.stop()
    (HERE / "out").mkdir(exist_ok=True)
    name = f"router_{args.tag}_{args.prompt}{'_sl' if args.shortlist else ''}_{Path(args.set).stem}.json"
    (HERE / "out" / name).write_text(json.dumps(out, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{args.tag}: {len(out['cases'])} cases, peak RSS {out['peak_rss_mb']} MB, wall {out['wall_s']} s -> out/{name}")


if __name__ == "__main__":
    main(sys.argv[1:])
