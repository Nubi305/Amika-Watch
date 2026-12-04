"""ci.yml's concurrency: only a push replaces the run in progress on its branch. The lead branch is the repository's
default branch, so the daily schedule runs there in the same group; with cancel-in-progress true it cancelled the
dispatched deciding run 47281281439 (apple and apple-watch cut off 18 and 21 minutes in, F-ci-66)."""
from pathlib import Path

import yaml

CI = Path(__file__).resolve().parents[2] / ".github" / "workflows" / "ci.yml"


def workflow():
    return yaml.safe_load(CI.read_text(encoding="utf-8"))


def test_one_group_per_branch():
    assert workflow()["concurrency"]["group"] == "ci-${{ github.ref }}"


def test_only_a_push_cancels_the_run_in_progress():
    assert workflow()["concurrency"]["cancel-in-progress"] == "${{ github.event_name == 'push' }}"


def test_the_schedule_and_dispatch_still_exist():
    triggers = workflow()[True]  # PyYAML reads the key `on` as True
    assert "schedule" in triggers and "workflow_dispatch" in triggers and "push" in triggers
