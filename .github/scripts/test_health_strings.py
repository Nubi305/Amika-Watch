"""The iPhone's Health permission string says exactly what the iPhone reads, and that it stays on the iPhone.

PhoneHealth.swift is the only iPhone code that reads Health: sleep, steps and heart rate, when the person asks. Nothing it
reads leaves the iPhone (no Bridge upload, no filing), so the string must not name other types or "your PC".
"""
from __future__ import annotations

import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SWIFT_NAMES = {"sleepAnalysis": "sleep", "stepCount": "steps", "heartRate": "heart rate",
               "activeEnergyBurned": "active energy", "workoutType": "workout"}


def phone_reads() -> set[str]:
    found: set[str] = set()
    for f in [*(ROOT / "AmikaPhone").rglob("*.swift"), *(ROOT / "Shared").rglob("*.swift")]:
        text = f.read_text()
        for name, words in SWIFT_NAMES.items():
            if re.search(rf"\.{name}\b", text) and ("HKQuantityType" in text or "HKCategoryType" in text
                                                     or "HKObjectType" in text):
                found.add(words)
    return found


def phone_string() -> str:
    with open(ROOT / "AmikaPhone/Info.plist", "rb") as f:
        return plistlib.load(f)["NSHealthShareUsageDescription"]


def test_the_iphone_reads_sleep_steps_and_heart_rate_only():
    assert phone_reads() == {"sleep", "steps", "heart rate"}, "update the Health string to what the iPhone now reads"


def test_the_string_names_what_is_read_and_nothing_else():
    text = phone_string().lower()
    for words in phone_reads():
        assert words in text, words
    for words in set(SWIFT_NAMES.values()) - phone_reads():
        assert words not in text, f"the iPhone doesn't read {words}"
    assert "breathing" not in text


def test_the_string_says_it_stays_on_the_iphone_not_the_pc():
    text = phone_string().lower()
    assert "stays on this iphone" in text
    assert "pc" not in re.findall(r"[a-z]+", text) and "mac" not in re.findall(r"[a-z]+", text)
    assert "not medical advice" in text
