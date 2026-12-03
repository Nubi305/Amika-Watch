"""swift_coverage: counts Sources/ only and fails under the gate."""
import json

import swift_coverage


def report(files):
    return {"data": [{"files": [{"filename": name, "summary": {"lines": {"covered": c, "count": n}}}
                                for name, c, n in files]}]}


FILES = [("/w/AmikaCore/Sources/AmikaCore/A.swift", 50, 100),
         ("/w/AmikaCore/Tests/AmikaCoreTests/ATests.swift", 0, 1000),
         ("/w/AmikaCore/.build/checkouts/x/Sources/X.swift", 0, 1000)]


def test_only_sources_are_counted():
    rows = swift_coverage.source_files(report(FILES))
    assert rows == [("Sources/AmikaCore/A.swift", 50, 100)]
    assert swift_coverage.total(rows) == 50.0


def test_under_the_gate_fails_and_over_passes(tmp_path):
    path = tmp_path / "cov.json"
    path.write_text(json.dumps(report(FILES)))
    assert swift_coverage.main([str(path), "--fail-under", "60"]) == 1
    assert swift_coverage.main([str(path), "--fail-under", "50", "--markdown", str(tmp_path / "s.md")]) == 0
    assert "50.0%" in (tmp_path / "s.md").read_text()


def test_an_empty_report_fails(tmp_path):
    path = tmp_path / "cov.json"
    path.write_text(json.dumps(report([])))
    assert swift_coverage.main([str(path)]) == 1
