"""compile_legs.py: the apple job's Xcode legs (ship-27)."""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parent))
import compile_legs  # noqa: E402


def test_a_push_gets_26_alone_while_no_image_has_xcode_27():
    assert compile_legs.legs("", "") == [{"xcode": "26", "runner": "macos-15", "blocking": True}]
    assert compile_legs.legs(None, None) == compile_legs.legs("26", "none")


def test_a_dispatch_with_its_defaults_gets_27_beside_26():
    assert compile_legs.legs("26", "27") == [
        {"xcode": "26", "runner": "macos-15", "blocking": True},
        {"xcode": "27", "runner": "macos-26", "blocking": False}]


def test_none_or_the_same_version_drops_the_second_leg():
    assert compile_legs.legs("26.3", "none") == [{"xcode": "26.3", "runner": "macos-15", "blocking": True}]
    assert compile_legs.legs("27", "27") == [{"xcode": "27", "runner": "macos-26", "blocking": True}]


def test_xcode_27_and_later_run_on_macos_26():
    assert compile_legs.runner("26.4") == "macos-15"
    assert compile_legs.runner("27.1") == "macos-26" and compile_legs.runner("28") == "macos-26"


@pytest.mark.parametrize("xcode,after", [("26; rm -rf /", ""), ("$(id)", ""), ("26", "27 && x"), ("v26", "")])
def test_anything_but_a_version_is_refused(xcode, after):
    with pytest.raises(ValueError):
        compile_legs.legs(xcode, after)
    assert compile_legs.main([xcode, after]) == 2
