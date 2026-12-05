"""amika-brain.yml: a test the tests job (amika-brain's own packages) leaves out runs in with-the-bridge.

phone-mind's run 47519931852 failed test_context_vectors_are_current in the tests job with "No module named
'pydantic'": amika-brain/tools/record_context.py records the Bridge's own context lines for the Swift port and imports
the Bridge's modules (bridge.schemas: pydantic; bridge.moments: fastapi). The Bridge's requirements cannot be installed
beside amika-brain's (python-socketio pins conflict), so that test runs in with-the-bridge, which installs the Bridge's
set and runs amika-brain/tests whole.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = (ROOT / ".github" / "workflows" / "amika-brain.yml").read_text(encoding="utf-8")


def job(name: str) -> str:
    match = re.search(rf"\n  {re.escape(name)}:\n(.*?)(?=\n  [A-Za-z0-9_-]+:\n|\Z)", WORKFLOW, re.S)
    assert match, f"amika-brain.yml has no {name} job"
    return match.group(1)


def pytest_lines(text: str) -> list[str]:
    return [line for line in text.splitlines() if "python -m pytest amika-brain/tests" in line]


def test_every_test_the_tests_job_leaves_out_runs_with_the_bridge():
    left_out = [d for line in pytest_lines(job("tests")) for d in re.findall(r"--deselect (\S+)", line)]
    assert left_out, "the tests job deselects nothing: drop this test or the comment that names it"
    with_bridge = pytest_lines(job("with-the-bridge"))
    assert with_bridge, "with-the-bridge no longer runs amika-brain/tests"
    for line in with_bridge:
        assert "--deselect" not in line and "-k " not in line, line
    assert "amika-watch-bridge/requirements" in job("with-the-bridge")
    for test in left_out:
        path, name = test.split("::")
        assert (ROOT / path).exists() and f"def {name}(" in (ROOT / path).read_text(encoding="utf-8"), test


def test_only_tests_that_need_the_bridge_are_left_out():
    # The deselected test is left out for its Bridge imports; a test without them has no reason to be left out.
    tool = (ROOT / "amika-brain" / "tools" / "record_context.py").read_text(encoding="utf-8")
    assert re.search(r"^\s*from bridge(\.\w+)? import", tool, re.M)
    left_out = [d for line in pytest_lines(job("tests")) for d in re.findall(r"--deselect (\S+)", line)]
    assert left_out == ["amika-brain/tests/test_brain_swift.py::test_context_vectors_are_current"], left_out
