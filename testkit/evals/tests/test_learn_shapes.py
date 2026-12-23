"""learn_shapes: ollama.py `facts`' own steps kept one by one, and the step that dropped each fact named. A fake Ollama
(no model): the learn call's JSON answer is given per line; her reply is a fixed made-up line."""
import json
from pathlib import Path

from amika_brain.about_him import about_him
from amika_brain.memory import MemoryStore
from amika_brain.ollama import learn_empty

from amika_evals.character import harness, learn_shapes

SHAPES = Path(harness.EVALS) / "character" / "learn-shapes.json"


def test_each_step_of_the_learn_call_is_kept_and_names_what_it_dropped(tmp_path):
    raw = json.dumps({"facts": ["He lives in Leeds.", "His job is unknown.", "a", "b", "c", "d", "e"]})
    got = learn_shapes.stages(raw, "i live in leeds", learn_empty, about_him)
    assert got["parsed"] and got["written"][0] == "He lives in Leeds."
    assert ("His job is unknown.", "empty") in got["dropped"] and ("e", "five") in got["dropped"]
    store = MemoryStore(tmp_path / "m.sqlite3")
    held, floor = learn_shapes.filed_and_floor(["He lives in Leeds.", "He lives in York."], "i live in leeds", store)
    store.close()
    assert held == ["They live in Leeds."] and floor == [("He lives in York.", "unsaid/floor")]
    assert learn_shapes.stages("not json", "x", learn_empty, about_him) == {"parsed": False, "written": [], "his": [], "dropped": []}


class FakeOllama:
    """Answers her reply with a fixed line and the learn call (format json) from `answers`, in order."""
    def __init__(self, answers):
        self.answers = list(answers)

    def can_think(self, model):
        return False

    def chat(self, body, stop=None, stats=None):
        if body.get("format") == "json":
            yield self.answers.pop(0)
        else:
            yield "[casual_neutral]\"Oh nice, how is it there?\""


def test_a_run_prints_one_line_per_shape_and_the_rules_count(monkeypatch):
    cases = json.loads(SHAPES.read_text(encoding="utf-8"))
    assert [c["n"] for c in cases] == list(range(1, 17))
    fake = FakeOllama([json.dumps({"facts": ["He lives in Leeds."]}), json.dumps({"facts": ["He is from New York."]})])
    monkeypatch.setattr("amika_brain.ollama.Ollama", lambda url: fake)
    printed = []
    got = learn_shapes.run(cases[1:3], "gemma3:4b", "http://127.0.0.1:11434", out=printed.append)
    rows = [json.loads(p[len("LEARN "):]) for p in printed if p.startswith("LEARN ")]
    assert [r["n"] for r in rows] == [2, 3] and rows[0]["filed"] == ["They live in Leeds."] and rows[0]["rule_match"]
    assert got["rule_filed"] == sum(r["rule_match"] for r in rows)
    assert printed[-1].startswith("learn-shapes: gemma3:4b")


def test_the_learn_path_is_read_from_the_folder_asked_for_or_refused(tmp_path):
    import subprocess
    import sys

    brain = tmp_path / "amika-brain" / "amika_brain"
    brain.mkdir(parents=True)
    (brain / "__init__.py").write_text("")
    code = ("from pathlib import Path; from amika_evals.character import learn_shapes; "
            f"print(learn_shapes.use_brain(Path({str(tmp_path / 'amika-brain')!r})))")
    got = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, cwd=harness.EVALS, check=True)
    assert got.stdout.strip() == str((tmp_path / "amika-brain").resolve())
    import amika_brain  # this checkout's, already read here: asking for another is refused
    try:
        learn_shapes.use_brain(tmp_path / "amika-brain")
    except RuntimeError as e:
        assert "already read" in str(e)
    else:
        raise AssertionError("a second amika_brain was not refused")


class FakePipe:
    """The Swift brain's channel, faked: her reply fixed, one learn call answering `answer`, the store filing `filed`."""
    def __init__(self, answer, filed):
        self.answer, self.filed, self.ops = answer, filed, []

    def call(self, op, **args):
        self.ops.append(op)
        return {"start": {}, "turn": {"segments": [{"text": "Oh nice.", "tone": "casual_neutral"}], "raw": "r", "error": ""},
                "archive": {"learning": True}, "wait_learning": {"calls": 1, "kept": len(self.filed), "raw": [self.answer]},
                "facts": {"facts": [{"kind": "learned", "text": t} for t in self.filed] + [{"kind": "said", "text": "x"}]},
                "close_store": {}}[op]

    def close(self):
        self.ops.append("closed")


def test_the_swift_path_reads_its_own_store_and_marks_where_pythons_steps_differ(monkeypatch):
    from amika_evals.character import brains

    cases = json.loads(SHAPES.read_text(encoding="utf-8"))[1:3]
    pipes = [FakePipe(json.dumps({"facts": ["He lives in Leeds."]}), ["They live in Leeds."]),
             FakePipe(json.dumps({"facts": ["He comes from New York."]}), [])]
    opened = []

    def fake_open(choice, ollama, model, variant, num_ctx, store_path, store_clock=None):
        assert choice.kind == "swift" and not store_path.exists()
        got = brains.Opened("swift", brains.PipeMind(), None, pipe=pipes[len(opened)])
        opened.append(got)
        return got

    monkeypatch.setattr(brains, "open_brain", fake_open)
    printed = []
    got = learn_shapes.run_swift(cases, "gemma3:4b", brains.Choice("swift", "x"), out=printed.append)
    rows = [json.loads(p[len("LEARN "):]) for p in printed if p.startswith("LEARN ")]
    assert rows[0]["filed"] == ["They live in Leeds."] and rows[0]["parity"] and rows[0]["reply"] == "Oh nice."
    assert rows[1]["filed"] == [] and not rows[1]["parity"]  # Python's steps would file what the Swift store did not
    assert pipes[0].ops == ["start", "turn", "archive", "wait_learning", "facts", "close_store", "closed"]
    assert got["rule_filed"] == 1 and "Swift brain" in printed[-1]
