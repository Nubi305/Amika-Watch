"""Her mind: a free local model through Ollama's native /api/chat on this Mac.

As OpenAmika's own Ollama transport does (brain/f_ollama.py at eaf2a641): the native API rather than the
OpenAI-compatible one, because only it lets one request set the context window (`num_ctx`; Ollama's default would
cut her prompt short without saying so), switch thinking off (`think`, sent only to models that can think) and keep
the model loaded between turns (`keep_alive`, 30 minutes).

Free models only (rule R-001): this module speaks to one address, which must be a loopback one (127.0.0.1,
localhost, ::1). There is no OpenRouter client, no API key and no other transport in amika-brain.
"""
from __future__ import annotations

import http.client
import json
import re
import threading
import time
from datetime import datetime
from typing import Any, Callable, Iterator, Optional
from urllib.parse import urlsplit

from .about_him import about_him
from .persona import NOTE_LEAD, Persona, parse_reply, tagged

DEFAULT_URL = "http://127.0.0.1:11434"
KEEP_ALIVE = "30m"
ANSWER_TOKENS = 220       # one to three short spoken segments
LEARN_TOKENS = 200        # the learn call: up to five short sentences about him (memory.py)
LOOPBACK = ("127.0.0.1", "localhost", "::1")
# A learned "fact" saying the exchange did not tell (gemma: "His sister's name is not mentioned.", "His job is unknown.",
# memory-long run 47527457310; "His name is unspecified.", run 47566193152; "His name is not provided.", run 47579050144) is not a fact about him: it is dropped
# before the five are kept. AmikaCore MemoryLearnCall.empty is the same list; the match is a substring with A-Z read as
# a-z only, so both agree exactly.
# A line that only echoes the learn prompt's own words ("His close friend would remember his name.", learn-shapes run
# 47677249332, round 18) says nothing about him either: the prompt's phrases about itself are on the same list, and so
# are the words of a line that reports the exchange ("The user said ...", "He mentioned that ..."; round 19).
LEARN_EMPTY = ("not mentioned", "not specified", "not known", "not stated", "unknown", "unspecified", "not provided",
               "would remember", "close friend", "still be true",
               # a line that reports the exchange rather than states a fact (fable-review-core round 19)
               "the user", "user:", "he said", "he mentioned that", "he told you", "he told her", "he stated that",
               "he asked you", "he talked about", "in this conversation", "in the chat",
               # the learn prompt's own wording (below, in facts()): a line that carries it echoes the prompt (lead,
               # round 19; phone-eval learn-shapes runs 47690227043 and 47692927184, lines 10 and 15)
               "lasting like", "will still be", "next month", "likes his name", "people and pets", "plans with a date",
               "where he lives", "his mood today", "about the woman", "empty list", "short sentence", "yyyy-mm-dd",
               )

# What the exchange did not say, as the whole answer ("He has no pets mentioned.", "No plans with a date are mentioned.",
# "N/A"; round 22's measure, narrowed by the lead on 2026-12-13): a "no ... mentioned" line or a bare none/n/a. A
# negative fact of his own ("He has no pets.", "He doesn't drink.") is not one and files.
_EMPTY_ANSWER = re.compile(r"\b(?:no|not|none|nothing|neither)\b[^.!?]*\bmentioned\W*$|^\W*(?:n/?a|none|nothing|not applicable)\W*$")


def learn_empty(fact: str) -> bool:
    folded = "".join(chr(ord(c) + 32) if "A" <= c <= "Z" else c for c in fact)
    return any(phrase in folded for phrase in LEARN_EMPTY) or bool(_EMPTY_ANSWER.search(folded))


PREREAD_PIECE_TOKENS = 16  # the reading ahead's pieces (OllamaMind.preread): a stop lands at the end of the one under way
CHARS_PER_TOKEN = 4       # a piece is cut by characters: about this many per token of her model, in English


class MindError(RuntimeError):
    """The model could not answer; the message is safe to log (no words of his or hers)."""


class OllamaSlow(MindError):
    """Ollama took longer than a short check allows (a busy CPU), but it is there: what it holds is not lost."""


def loopback_url(url: str) -> str:
    """`url` as http://host:port when it is this Mac; else ValueError (her words never leave the machine)."""
    parts = urlsplit((url or DEFAULT_URL).strip().rstrip("/"))
    if parts.scheme != "http" or parts.hostname not in LOOPBACK or parts.path not in ("", "/") or parts.query:
        raise ValueError("the Ollama address must be this Mac, like http://127.0.0.1:11434")
    return f"http://{'[::1]' if parts.hostname == '::1' else parts.hostname}:{parts.port or 11434}"


class Ollama:
    """The few Ollama calls amika-brain makes. Blocking; the brain runs them in a thread."""

    def __init__(self, base_url: str = DEFAULT_URL, timeout_s: float = 600.0):
        self.base_url = loopback_url(base_url)
        parts = urlsplit(self.base_url)
        self.host, self.port, self.timeout_s = parts.hostname or "127.0.0.1", parts.port or 11434, timeout_s
        self.check_s = 5.0  # a short check (version, tags, ps, show): longer means slow (OllamaSlow), not gone

    def _json(self, method: str, path: str, body: Optional[dict] = None, timeout_s: Optional[float] = None) -> dict:
        conn = http.client.HTTPConnection(self.host, self.port, timeout=timeout_s or self.check_s)
        try:
            conn.request(method, path, body=json.dumps(body).encode() if body is not None else None,
                         headers={"Content-Type": "application/json"} if body is not None else {})
            response = conn.getresponse()
            data = response.read()
            if response.status != 200:
                raise MindError(f"Ollama answered HTTP {response.status}{_detail(data)}")
            value = json.loads(data or b"{}")
            return value if isinstance(value, dict) else {}
        except TimeoutError as exc:  # socket.timeout: it accepted the connection but answered late
            raise OllamaSlow(f"Ollama is slow to answer at {self.base_url} ({type(exc).__name__})") from exc
        except (OSError, http.client.HTTPException) as exc:
            raise MindError(f"Ollama is not answering at {self.base_url} ({type(exc).__name__})") from exc
        except ValueError as exc:
            raise MindError("Ollama answered with malformed JSON") from exc
        finally:
            conn.close()

    def version(self) -> str:
        return str(self._json("GET", "/api/version").get("version") or "")

    def models(self) -> list[str]:
        rows = self._json("GET", "/api/tags").get("models") or []
        return sorted(str(row.get("name") or row.get("model") or "") for row in rows if isinstance(row, dict))

    def has_model(self, model: str) -> bool:
        names = self.models()
        return model in names or (":" not in model and f"{model}:latest" in names)

    def can_think(self, model: str) -> bool:
        caps = self._json("POST", "/api/show", {"model": model}).get("capabilities")
        return isinstance(caps, list) and "thinking" in caps

    def can_see(self, model: str) -> bool:
        """Does the model take images (Ollama's capability "vision": gemma3:4b does, gemma3:1b and llama3.2:3b do not)?"""
        caps = self._json("POST", "/api/show", {"model": model}).get("capabilities")
        return isinstance(caps, list) and "vision" in caps

    def loaded(self, model: str) -> bool:
        """Is the model in memory now (GET /api/ps)? Raises MindError when Ollama does not answer."""
        rows = self._json("GET", "/api/ps").get("models") or []
        names = {str(row.get(key) or "") for row in rows if isinstance(row, dict) for key in ("name", "model")}
        return model in names or (":" not in model and f"{model}:latest" in names)

    def load(self, model: str, keep_alive: str = KEEP_ALIVE, options: Optional[dict] = None) -> None:
        """Ask Ollama to load the model now (a chat with no messages), so her first reply does not pay for it."""
        body = {"model": model, "messages": [], "keep_alive": wire_keep_alive(keep_alive)}
        self._json("POST", "/api/chat", {**body, "options": options} if options else body, timeout_s=self.timeout_s)

    def embed(self, model: str, texts: list[str], keep_alive: str = KEEP_ALIVE) -> list[list[float]]:
        """POST /api/embed: one vector per text, from a small local embedding model (her memory's recall by meaning,
        when config `embed` names one). Raises MindError."""
        data = self._json("POST", "/api/embed", {"model": model, "input": list(texts), "keep_alive": wire_keep_alive(keep_alive)},
                          timeout_s=self.timeout_s)
        vectors = data.get("embeddings")
        if not isinstance(vectors, list) or len(vectors) != len(texts):
            raise MindError("Ollama gave no embeddings")
        return [[float(x) for x in v] for v in vectors]

    def chat(self, body: dict, stop: Optional[threading.Event] = None, stats: Optional[dict] = None) -> Iterator[str]:
        """POST /api/chat with stream=true; yields the content as it comes. Setting `stop` closes the connection, which
        makes Ollama stop generating (a newer message drops the turn). Raises MindError. `stats`, when given, receives
        Ollama's own counts from the last line (prompt_eval_count, eval_count, the durations in nanoseconds)."""
        conn = http.client.HTTPConnection(self.host, self.port, timeout=self.timeout_s)
        finished = threading.Event()

        def watch() -> None:
            while not finished.wait(0.1):
                if stop is not None and stop.is_set():
                    try:
                        if conn.sock is not None:
                            conn.sock.shutdown(2)
                    except OSError:
                        pass
                    return

        watcher = threading.Thread(target=watch, daemon=True, name="amika-ollama-stop")
        try:
            watcher.start()
            conn.request("POST", "/api/chat", body=json.dumps({**body, "stream": True}).encode(),
                         headers={"Content-Type": "application/json"})
            response = conn.getresponse()
            if response.status != 200:
                raise MindError(f"Ollama answered HTTP {response.status}{_detail(response.read())}")
            done = False
            for line in response:
                if stop is not None and stop.is_set():
                    return
                line = line.strip()
                if not line:
                    continue
                data = json.loads(line)
                if not isinstance(data, dict):
                    raise MindError("Ollama returned a line that is not an object")
                if data.get("error"):
                    raise MindError("Ollama error: " + str(data["error"])[:200])
                message = data.get("message") if isinstance(data.get("message"), dict) else {}
                if isinstance(message.get("content"), str) and message["content"]:
                    yield message["content"]
                if data.get("done"):
                    done = True
                    if stats is not None:
                        stats.update({key: value for key, value in data.items() if isinstance(value, (int, float))})
                    break
            if not done and not (stop is not None and stop.is_set()):
                raise MindError("Ollama stopped before the reply was finished")
        except (OSError, http.client.HTTPException) as exc:
            if stop is not None and stop.is_set():
                return
            raise MindError(f"Ollama is not answering at {self.base_url} ({type(exc).__name__})") from exc
        except ValueError as exc:
            raise MindError("Ollama answered with malformed JSON") from exc
        finally:
            finished.set()
            conn.close()


def pieces(messages: list[dict], fresh: int, chars: int) -> Iterator[list[dict]]:
    """`messages` cut a little further on each time, from message `fresh` on (what comes before it is read already):
    about every `chars` characters, at a space where there is one, and at the end of each message. The last is
    `messages` whole. `chars` 0: only that."""
    if chars <= 0:
        yield messages
        return
    fresh = max(1, min(fresh, len(messages) - 1))
    for i in range(fresh, len(messages)):
        text = messages[i]["content"]
        at = 0
        while len(text) - at > chars:
            cut = text.rfind(" ", at + 1, at + chars + 1)
            cut = cut if cut > at else at + chars
            yield messages[:i] + [{**messages[i], "content": text[:cut]}]
            at = cut
        yield messages[:i + 1]


def wire_keep_alive(keep_alive: Any) -> Any:
    """keep_alive as Ollama takes it: a plain number of seconds goes as a JSON number (-1: as long as Ollama runs),
    anything else as a duration string ("30m"). Ollama 0.40.19 refuses the string "-1" with HTTP 400 "time: missing
    unit in duration" (Intel run 47005251901): her brain on Intel never loaded."""
    if isinstance(keep_alive, str) and re.fullmatch(r"\s*-?\d+\s*", keep_alive):
        return int(keep_alive)
    return keep_alive


def keep_alive_seconds(keep_alive: str) -> Optional[float]:
    """Ollama's keep_alive as seconds ("30m", "45s", "2h", a plain number of seconds); None when it is something
    else (like "-1": for ever)."""
    match = re.fullmatch(r"\s*(\d+(?:\.\d+)?)\s*([smh]?)\s*", str(keep_alive))
    return float(match.group(1)) * {"": 1, "s": 1, "m": 60, "h": 3600}[match.group(2)] if match else None


def _detail(data: bytes) -> str:
    """Ollama explains itself in the body ("model 'x' not found", "model requires more system memory")."""
    try:
        error = str((json.loads(data or b"{}") or {}).get("error") or "")
    except ValueError:
        error = ""
    return f": {error[:200]}" if error else ""


class OllamaMind:
    """Her mind for the brain (brain.py): her persona, his message and her memory in; her reply out, as it is
    written. `reply` (the stand-in's interface) gives the whole reply in her tagged form."""

    def __init__(self, ollama: Ollama, model: str, persona: Persona, num_ctx: int = 8192, keep_alive: str = KEEP_ALIVE,
                 temperature: float = 0.8, clock: Callable[[], datetime] = datetime.now):
        self.ollama, self.model, self.persona = ollama, model, persona
        self.num_ctx, self.keep_alive, self.temperature, self.clock = num_ctx, keep_alive, temperature, clock
        self.name = f"ollama:{model}"
        self._think: Optional[bool] = None  # can this model think? asked once (then thinking is switched off)
        self.num_thread: Optional[int] = None  # None: Ollama's own choice (the measuring tool tries others)
        self.num_batch: Optional[int] = None  # None: Ollama's own (512); tools/first_sound.py --num-batch tries others
        # The reading ahead reads in pieces of about this many tokens, each its own request, and a stop is looked at
        # between them. One request is not stoppable: closing it does not stop llama-server's read of the batch under
        # way, and the reading ahead (about 190-250 tokens) is one batch, so his ears shared the CPU with it for 4 to 7 s
        # after it was stopped (Intel run 47172521947: every stopped call read its whole prompt). None or 0: one request.
        self.preread_piece_tokens: Optional[int] = PREREAD_PIECE_TOKENS
        # What the reading ahead reads of the next Talk's moment block. True: all of it up to "[He says:]", guessed from
        # the last Talk's line (what she remembered, the changing parts) with the clock at this minute, so that the next
        # Talk reads only his words when nothing else changed, and from the first change on when something did; it
        # pays with the changing parts and what she remembers before the clock (persona/now.md since the first-word
        # brief, D-219). False: only the lines before the clock line (the order before it, tools/first_sound.py
        # OLD_NOW). Intel run 47305470034: the next Talk read 23 tokens instead of 55. docs/PERF.md "Her first word".
        self.preread_whole = True
        self.last_used = 0.0  # time.monotonic() of the last reply or warm-up (to tell a restart from keep_alive running out)
        self.ready = False  # has the model been loaded and has it read her persona? (keep_warm keeps this)
        self.watched = False  # keep_warm is running: only then are Talks held back while she is not ready (`state`)
        self.warming_since: Optional[float] = None  # time.monotonic() when the warm-up now running started
        self.persona_read: dict = {}  # the last warm-up's numbers: tokens, seconds (load and the read), per token
        self.nudge = threading.Event()  # set by a Talk that found her not ready: keep_warm looks again at once
        self._cold_after_unload = False  # Ollama unloaded the model after keep_alive, and a warm-up is slow here
        self._warming = threading.Lock()  # one warm-up at a time: a second would read her persona again behind it
        # Her idle fact-finding is asked without her persona (Intel run 47055945729): with it, llama-server reused the
        # slot in place (same beginning) and wrote over the conversation, so her next Talk read it again (7.4, 10.4,
        # 13.5 s to her first word, growing each round) and it took facts from her persona. Without it, the Talk's
        # slot is saved to the prompt cache and restored in milliseconds (6.6 to 7.6 s; after a plain Talk 5.5 to 5.7 s)
        self.learn_with_persona = False
        # Her history as it was sent (each message of his with this moment's context in front of it, as he was answered)
        # instead of his plain words: then each Talk's prompt begins with the whole of the last one, and llama-server
        # resumes at the end of it instead of reading the conversation again (gemma3's sliding window lets it resume
        # only at a checkpoint; brain.py keeps the sent form in memory only). Off: on the Intel runner (run 47074084807) it read
        # 146 tokens a Talk instead of 176 (first word about 0.6 s sooner), but each message carries its ~140-token context,
        # so the Talk after the window drops read 460 tokens (11.5 to 12.1 s against 5.9 to 7.1 s), and 12 turns of it
        # would not fit a 4096 context after her persona. Her held-out score was within the noise (character run 47074107463).
        self.exact_history = False
        # The lead's context note (nothing_done.py): off until phone-eval measures it on and off.
        self.nothing_done_note = False
        # True-word's deed care (deed_care.py), on by default: off only for phone-eval's "note only" arm (D-437).
        self.deed_care = True
        # Can her model see a photo (a Look, docs/LOOK.md)? Asked once, at the first warm-up or the first Look; None:
        # not asked yet. When it cannot, the Bridge has its describer look and tells her what it saw.
        self.sees: Optional[bool] = None

    @property
    def state(self) -> str:
        """"ready": a Talk goes to the model now. "warming": the model is loading and reading her persona (a Talk
        would wait behind it: on a CPU that is a minute or more). "waiting": Ollama does not answer or the model is not
        pulled yet. Without keep_warm running nobody knows, and every Talk is tried: "ready"."""
        if not self.watched or self.ready:
            return "ready"
        return "warming" if self.warming_since is not None else "waiting"

    def warming_s(self) -> Optional[float]:
        since = self.warming_since
        return None if since is None else round(time.monotonic() - since, 1)

    def body(self, messages: list[dict], num_predict: Optional[int] = None, json_format: bool = False) -> dict:
        """`num_predict` None: a reply of hers, with the sampling her persona was tuned with (persona/sampling.json);
        a number: another kind of call (the one-token warm-up, the fact finder), which keeps its own length."""
        sampling = dict(getattr(self.persona, "sampling", None) or {}) if num_predict is None and not json_format else {}
        body = {"model": self.model, "messages": messages, "stream": True, "keep_alive": wire_keep_alive(self.keep_alive),
                "options": {"num_ctx": int(self.num_ctx), "num_predict": int(ANSWER_TOKENS if num_predict is None else num_predict),
                            "temperature": 0.0 if json_format else float(self.temperature), **sampling}}
        if self.num_thread:
            body["options"]["num_thread"] = int(self.num_thread)
        if self.num_batch:  # a load option: every call carries it, or Ollama would load the model again between them
            body["options"]["num_batch"] = int(self.num_batch)
        if self._think is None:
            try:
                self._think = self.ollama.can_think(self.model)
            except MindError:
                self._think = False  # not known: the chat call itself will say what is wrong
        if self._think:
            body["think"] = False  # a spoken reply must not wait for a page of reasoning
        if json_format:
            body["format"] = "json"
        return body

    def can_see(self) -> bool:
        """Asked once (Ollama's /api/show); a failed ask is not remembered. Raises nothing: unknown is False."""
        if self.sees is None:
            try:
                self.sees = self.ollama.can_see(self.model)
            except (MindError, AttributeError):  # Ollama down, or a stand-in client without /api/show
                return False
        return bool(self.sees)

    def messages(self, history: list[tuple[str, str]], text: str, context: str, sent: Optional[str] = None,
                 images: Optional[list[str]] = None) -> list[dict]:
        """Ordered so that a model on a CPU reads as little as possible each turn: first what never changes (her
        character and format), then the conversation so far, and only then what is new: this moment's context and his
        message. Ollama keeps what it has already read while the beginning of the prompt stays the same. `sent`: his
        message as `user_content` made it already (the brain keeps that form for the next Talk's history)."""
        messages = self._stable()
        for user, amika in history:
            messages += [{"role": "user", "content": user}, {"role": "assistant", "content": amika}]
        newest = {"role": "user", "content": self.user_content(text, context) if sent is None else sent}
        if images:  # a Look: the photo rides on his newest message only, never in her history (docs/LOOK.md)
            newest["images"] = list(images)
        messages.append(newest)
        return messages

    def user_content(self, text: str, context: str) -> str:
        """His newest message as the model reads it: this moment's context, then his words."""
        return self.persona.now_block(self.clock(), context) + "\n\n" + text

    def _stable(self) -> list[dict]:
        """What never changes: her character and format, then the persona's example exchanges (persona/examples.json)."""
        messages = [{"role": "system", "content": self.persona.stable_prompt()}]
        for he, she in getattr(self.persona, "examples", None) or []:
            messages += [{"role": "user", "content": he}, {"role": "assistant", "content": she}]
        return messages

    def warm(self, stop: Optional[threading.Event] = None, stats: Optional[dict] = None) -> None:
        """Have the model read her character and format now (a chat that writes one token and is thrown away), so
        that his first message does not wait for it: on a CPU that read takes a minute or more. The messages are the
        beginning of every turn's (`messages`): the same system message and example exchanges, then a user turn, so Ollama's prompt cache
        holds exactly the part each turn starts with. Ollama keeps what it read for as long as it keeps the model
        (`keep_alive`). Raises MindError."""
        messages = self._stable() + [{"role": "user", "content": "..."}]
        for _ in self.ollama.chat(self.body(messages, num_predict=1), stop, stats):
            pass

    def preread(self, history: list[tuple[str, str]], context: str, stop: Optional[threading.Event] = None,
                stats: Optional[dict] = None) -> None:
        """Read ahead, in the quiet after her reply: the beginning of the next Talk's prompt as far as it is known now
        (her persona, the conversation with the turn just finished, and the moment block as `context`, the last Talk's
        line with what she remembered for it, gives it: her day, the settled and the changing parts, what she remembers,
        the clock at this minute and "[He says:]"; `preread_whole`). One token is written and thrown away, as in `warm`.
        The next Talk then reads only his words when nothing else changed; if something did, it reads from there, as it
        would have anyway.

        What is new since the last Talk (the turn just finished and the moment block) is read in pieces
        (`preread_piece_tokens`, `pieces`): each piece is the prompt cut a little further on, its own request, and
        llama-server's prompt cache keeps what each one read, so the next starts where the last ended (each pays the
        few tokens that close the cut message, and its one token). `stop` is looked at between pieces and closes the
        request under way: a stop lands at the end of that piece, not at the end of the whole read. The last piece is
        the whole prompt, as one request would have been. `stats`: Ollama's counts summed over the pieces, and
        `pieces`. Raises MindError."""
        messages = self._stable()
        fresh = len(messages) + 2 * max(0, len(history) - 1)  # the turn just finished: the last Talk sent it otherwise
        for user, amika in history:
            messages += [{"role": "user", "content": user}, {"role": "assistant", "content": amika}]
        if self.preread_whole:  # the whole block as the last Talk's line gives it, at this minute, and "\n\n" before his words
            block = self.persona.now_block(self.clock(), context, clock_now=True) + "\n\n"
        else:
            block = self.persona.now_block(self.clock(), context, upto_clock=True)
        messages.append({"role": "user", "content": block})
        for piece in pieces(messages, fresh, int(self.preread_piece_tokens or 0) * CHARS_PER_TOKEN):
            if stop is not None and stop.is_set():
                return
            got: dict = {}
            for _ in self.ollama.chat(self.body(piece, num_predict=1), stop, got):
                pass
            if stats is not None:
                stats["pieces"] = stats.get("pieces", 0) + 1
                for key, value in got.items():
                    stats[key] = stats.get(key, 0) + value if key.endswith(("_count", "_duration")) else value

    def keep_warm(self, stop: threading.Event, retry_s: float = 5.0, watch_s: float = 20.0,
                  log: Optional[Callable[[str], None]] = None, slow_s: float = 8.0) -> None:
        """Runs until `stop`: loads the model and has it read her persona as soon as Ollama answers and the model is
        there, however long after her brain started that is (the install order puts Ollama and the pull after her
        brain), and again when Ollama lost the model while her brain kept running: Ollama was seen down, or the model
        is gone from its memory well before `keep_alive` could have run out (a restart). A model Ollama unloaded
        itself after `keep_alive` quiet minutes is not reloaded just to sit in memory; if a warm-up takes longer than
        `slow_s` here (an Intel Mac), she is marked not ready, so the next Talk is told she is warming instead of
        waiting behind the read, and that Talk (`nudge`) starts the warm-up. `state` says where she is; while it is
        not "ready" the brain answers a Talk at once (brain.py). Never raises."""
        say = log or (lambda _line: None)
        waiting_said = ""
        self.watched = True
        try:
            while not stop.is_set():
                try:
                    if not self.ready and not self._cold_after_unload:
                        if not self.ollama.has_model(self.model):
                            raise MindError(f"model {self.model} is not pulled yet")
                        self._warm_now(stop, say)
                        waiting_said = ""
                        if stop.is_set():
                            return
                    elif self.ready and not self.ollama.loaded(self.model):
                        kept = keep_alive_seconds(self.keep_alive)
                        if kept is None or time.monotonic() - self.last_used < kept - 60:
                            self.ready = False  # gone long before keep_alive ran out: Ollama restarted
                            say("Ollama lost the model (a restart): warming it again")
                            continue
                        if float(self.persona_read.get("seconds") or 0) > slow_s:
                            self.ready, self._cold_after_unload = False, True
                            say(f"Ollama unloaded the model after keep_alive ({self.keep_alive}); a warm-up takes "
                                f"{self.persona_read['seconds']:.0f} s here: the next Talk is told she is warming and starts it")
                except OllamaSlow as exc:
                    self.warming_since = None
                    if self.ready:  # busy, not gone: a warm-up now would read her persona again for nothing
                        if str(exc) != waiting_said:
                            waiting_said = str(exc)
                            say(f"{exc}: she stays ready (a busy Mac, not a restart)")
                    elif str(exc) != waiting_said:
                        waiting_said = str(exc)
                        say(f"model not loaded yet: {exc}; trying again every {retry_s:g} s")
                except MindError as exc:
                    self.warming_since = None
                    if self.ready:
                        self.ready = False  # Ollama is down: when it is back, what it had read is gone
                        say("Ollama stopped answering: the model is warmed again when it is back")
                        continue
                    if str(exc) != waiting_said:
                        waiting_said = str(exc)
                        say(f"model not loaded yet: {exc}; trying again every {retry_s:g} s")
                # A Talk's nudge is cleared only here, where it is read: cleared at the top of the loop, one set just
                # as the wait below ran out was lost, and she stayed cold until the next Talk
                if self.nudge.is_set():
                    self.nudge.clear()
                    self._cold_after_unload = False  # a Talk came: warm now
                    continue
                if self.nudge.wait(watch_s if self.ready or self._cold_after_unload else retry_s):
                    self.nudge.clear()
                    self._cold_after_unload = False
        finally:
            self.watched, self.warming_since = False, None

    def _warm_now(self, stop: threading.Event, say: Callable[[str], None]) -> None:
        if not self._warming.acquire(blocking=False):
            say("a warm-up is already running: not starting another")
            return
        try:
            self._warm_locked(stop, say)
        finally:
            self._warming.release()

    def _warm_locked(self, stop: threading.Event, say: Callable[[str], None]) -> None:
        self.warming_since = started = time.monotonic()
        try:
            # her num_ctx at load too: a load with Ollama's default context, then a chat with hers, loads it twice (D-72)
            self.ollama.load(self.model, self.keep_alive, {"num_ctx": self.num_ctx, **({"num_thread": int(self.num_thread)} if self.num_thread else {})})
            loaded = time.monotonic()
            stats: dict = {}
            self.warm(stop, stats)
        finally:
            self.warming_since = None
        if stop.is_set():
            return
        done = time.monotonic()
        tokens = int(stats.get("prompt_eval_count") or 0)
        read_s = float(stats.get("prompt_eval_duration") or 0) / 1e9 or (done - loaded)
        self.persona_read = {"seconds": round(done - started, 1), "load_s": round(loaded - started, 1),
                             "read_s": round(read_s, 1), "tokens": tokens,
                             "ms_per_token": round(1000 * read_s / tokens, 1) if tokens else None}
        self.ready, self.last_used = True, done
        self.can_see()  # one /api/show: the brain's health then says whether she can see a Look's photo
        say(f"persona read: model {self.model} loaded and warm in {done - started:.1f} s (load {loaded - started:.1f} s, "
            f"read {read_s:.1f} s for {tokens} tokens" + (f", {self.persona_read['ms_per_token']} ms per token)" if tokens else ")"))

    def stream(self, history: list[tuple[str, str]], text: str, context: str, stop: threading.Event,
               stats: Optional[dict] = None, sent: Optional[str] = None, images: Optional[list[str]] = None) -> Iterator[str]:
        yield from self.ollama.chat(self.body(self.messages(history, text, context, sent, images)), stop, stats)
        self.last_used = time.monotonic()

    def reply(self, history: list[tuple[str, str]], text: str, context: str, stop: threading.Event,
              sent: Optional[str] = None, images: Optional[list[str]] = None) -> str:
        raw = "".join(self.stream(history, text, context, stop, sent=sent, images=images))
        return "" if stop.is_set() else tagged(parse_reply(raw))

    def facts(self, user_text: str, reply_text: str, stop: threading.Event) -> list[str]:
        """Durable facts about him in one exchange, as short sentences (may be none), for memory.py `learn_inferred`.
        JSON mode, temperature 0, without her persona (D-074). Today's date is given so that a plan's day is written
        as a date. The prompt is the short one: asking for items with a date, person and correction each took twice
        as long on the Linux runner (17.4 s against 7.9 s a call, run 47117469340) and crowded his own words out of her
        prompt; people, days and corrections come from his own words by rule (memory.py)."""
        today = self.clock()
        prompt = (f"Today is {today.strftime('%A')} {today.date().isoformat()}. From this exchange, list facts about the "
                  "man that will still be true next month and that a close friend would remember (his name, people and "
                  "pets in his life, his work, where he lives, lasting likes and dislikes, plans with a date). Not his "
                  "mood today, not small talk, nothing about the woman. Write each as one short sentence starting with "
                  "\"He\" or \"His\"; write a plan's day as YYYY-MM-DD. If there is nothing, give an empty list.\n"
                  "Answer with JSON only: {\"facts\": [\"...\"]}\n\n"
                  f"He said: {json.dumps(user_text[:1200])}\nShe said: {json.dumps(reply_text[:600])}")
        messages = [{"role": "user", "content": prompt}]
        if self.learn_with_persona:  # measured only (tools/slot_check.py): her character and examples first
            messages = self._stable() + messages
        raw = "".join(self.ollama.chat(self.body(messages, num_predict=LEARN_TOKENS, json_format=True), stop))
        try:
            found = json.loads(raw).get("facts")
        except (ValueError, AttributeError):
            return []
        if not isinstance(found, list):
            return []
        kept = [f for f in found if isinstance(f, str) and not learn_empty(f)][:5]
        # a fact of someone else's written as his is filed under that person or dropped (about_him.py)
        return [his for f in kept if (his := about_him(f, user_text)) is not None]

    def note(self, note: str) -> str:
        return NOTE_LEAD + note
