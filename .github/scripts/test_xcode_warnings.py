"""xcode_warnings.py: each Xcode leg's warning count (ship-27), one per file:line:text."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import xcode_warnings  # noqa: E402

LOG = """\
/Users/runner/work/A/AmikaPhone/Views/Home.swift:12:5: warning: 'foo()' was deprecated in iOS 27.0: use bar()
/Users/runner/work/A/AmikaPhone/Views/Home.swift:12:5: warning: 'foo()' was deprecated in iOS 27.0: use bar()
/Users/runner/work/A/AmikaPhone/Model.swift:40: warning: capture of 'self' with non-Sendable type in a `@Sendable` closure
/Users/runner/work/A/Shared/Pet.swift:3:1: warning: variable 'x' was never used
ld: warning: object file was built for newer iOS version
warning: unable to find a destination matching
** BUILD SUCCEEDED **
"""


def test_each_warning_counted_once_and_sorted_deprecations_first(tmp_path):
    log = tmp_path / "phone.log"
    log.write_text(LOG + LOG)
    out = xcode_warnings.report("xcode-27 phone", [str(log)])
    assert out[0] == "WARNINGS xcode-27 phone total=4 deprecated=1 swift6=1 other=2"
    assert out[1] == "WARNING Home.swift:12: 'foo()' was deprecated in iOS 27.0: use bar()"
    assert out[2].startswith("WARNING Model.swift:40: capture of 'self'")
    assert len(out) == 5


def test_a_missing_log_counts_zero_and_list_limits_the_lines(tmp_path):
    assert xcode_warnings.report("x", [str(tmp_path / "none.log")]) == [
        "WARNINGS x total=0 deprecated=0 swift6=0 other=0"]
    log = tmp_path / "a.log"
    log.write_text(LOG)
    assert len(xcode_warnings.report("x", [str(log)], limit=0)) == 1
    assert xcode_warnings.main(["x", str(log), "--list", "1"]) == 0
