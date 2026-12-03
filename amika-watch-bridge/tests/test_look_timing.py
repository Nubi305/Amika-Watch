"""The Watch's Look deadline (AmikaCore LookTiming, docs/LOOK.md) against the Bridge's VISION_TIMEOUT_S as each tier
sets it: the .env.example default (a Mac with Apple silicon, a PC) and setup-mac.sh's Intel value. The Watch must
wait longer than the Bridge for every tier, or it says "is it locked?" while she is still looking."""
import re
from pathlib import Path

from bridge.config import Settings

REPO = Path(__file__).resolve().parents[2]
SWIFT = (REPO / "AmikaCore/Sources/AmikaCore/LookTurn.swift").read_text()


def swift_seconds(case: str) -> float:
    return float(re.search(rf"case \.{case}: (\d+)", SWIFT).group(1))


def test_each_tier_in_swift_is_the_bridges_own_value():
    example = (REPO / "amika-watch-bridge/.env.example").read_text()
    assert f"\nVISION_TIMEOUT_S={int(swift_seconds('fast'))}\n" in example
    assert Settings(api_key="k" * 32).vision_timeout_s == swift_seconds("fast")
    intel = re.search(r'^VISION_TIMEOUT_INTEL="(\d+)"', (REPO / "setup-mac.sh").read_text(), re.M).group(1)
    assert swift_seconds("intelMac") == float(intel)


def test_the_watch_waits_longer_than_every_tier():
    margin = float(re.search(r"public static let margin: TimeInterval = (\d+)", SWIFT).group(1))
    assert margin >= 5
    assert "(Tier.allCases.map(bridgeTimeout).max() ?? 10) + margin" in SWIFT  # past the longest Bridge wait


def test_her_still_looking_line_is_the_same_on_both_sides():
    from bridge.look_words import STILL_LOOKING
    assert f'public static let stillLooking = "{STILL_LOOKING}"' in SWIFT
    from bridge.look_turn import LOOK_TOO_SLOW
    assert f'public static let tooSlow = "{LOOK_TOO_SLOW}"' in SWIFT
