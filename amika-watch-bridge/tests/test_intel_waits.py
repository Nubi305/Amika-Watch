"""intel-waits (docs/briefs/intel-waits.md): the apps never give up on her turn before the Bridge does."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _swift_seconds(name: str) -> float:
    text = (ROOT / "AmikaCore/Sources/AmikaCore/BridgeClient.swift").read_text()
    return float(re.search(rf"public static let {name}: TimeInterval = ([0-9.]+)", text).group(1))


def test_the_apps_wait_longer_than_any_talk_timeout_setup_mac_sets():
    script = (ROOT / "setup-mac.sh").read_text()
    intel = float(re.search(r'^TALK_TIMEOUT_INTEL="([0-9.]+)"', script, re.M).group(1))
    example = float(re.search(r'^BRIDGE_EXAMPLE_TALK_TIMEOUT="([0-9.]+)"', script, re.M).group(1))
    longest = _swift_seconds("longestBridgeTalkTimeout")
    assert max(intel, example) <= longest
    # turnTimeout = longestBridgeTalkTimeout + 5 (the Swift side tests the sum).
    assert "turnTimeout: TimeInterval = longestBridgeTalkTimeout + 5" in (ROOT / "AmikaCore/Sources/AmikaCore/BridgeClient.swift").read_text()


def test_the_bridges_default_talk_timeout_is_within_the_apps_wait():
    from bridge.config import load_settings

    assert load_settings({"BRIDGE_API_KEY": "k" * 32}).talk_timeout_s + 5 <= _swift_seconds("longestBridgeTalkTimeout") + 5
