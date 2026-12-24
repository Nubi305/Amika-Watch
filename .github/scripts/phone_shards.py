#!/usr/bin/env python3
"""The xcodebuild test picks for one shard of the iPhone UI tests (ci.yml, the apple job): phone_shards.py SHARD

  dynamic  the classes in $SLOW (DynamicTypeUITests and the like), plus what the packing below gives it
  rest     every class no other shard lists (it skips theirs, so a class this reader misses still runs here)
  late, more, extra, tail, plus, last, ninth  a share of the other classes (or tests), by their minutes

Why by minutes (ci-green): "rest" (every class but $SLOW) ran into its 115-minute step on every full run on the lead
from 2026-12-05 (job 145728385830) to 2026-12-18 (run 50387419750) and reached only the classes A-E. Split A-L/M-Z
in run 50428334251, "late" (M-Z) took 97 minutes of tests in its 115 and "rest" (A-L) ran out again in
EasySetupUITests: the classes differ in length by 100 times, so a split by name cannot be even. Packed by class in
run 50445764852, three shards took 48 to 55 minutes of tests and the fourth, EasySetupUITests alone, ran out at 115:
four of its tests fail and are tried twice (testNewScreensPassTheAuditLargestLightSetup 27 minutes a try). So a class
with minutes per test in MINUTES ("Class/test") is packed test by test.

Run 50462183383 (packed so) put every shard in its step but one, which ran out at 115: EasySetupUITests' audits took
up to four times as long as in the run before (testNewScreensPassTheAuditLight 33 minutes, twice past its budget).
So MINUTES holds the larger of two runs' minutes, and there are five shards.

The merge of the lead at 7704343e7 brought 16 classes MINUTES lacked: at DEFAULT they put every shard at 84 minutes,
measured they come to 108 (the largest one Compile apple job ran each in, retries included, from 2026-12-19 to
2026-12-22; ReleaseProbeUITests never ran there), so the five would hold 90 each. A sixth shard, "tail", keeps each
near 75 and under the bound of 80.

The merge of first-run (and first-day-qa's tests with it) brought six classes MINUTES lacked: ChatScrolledUp,
FirstDayChat, FirstDay, FirstRun, HerMindSettings and Working, about 150 minutes by their Compile probes, the
FirstDay walks and Working's four audits the most of it (both packed test by test, each over 20). Six shards would
hold 102 each and seven 88, so there are eight, "plus" and "last", near 77 and under the same bound of 80.

HandsProofUITests (her hands' rows, one refusal at a time and at twelve text sizes) took the eight past the bound, so
there is a ninth. Measured, its five tests come to about 47 minutes, and each shard holds about 76.

A class or test MINUTES lacks counts DEFAULT. Items are packed largest first into the shard with the fewest
minutes, $SLOW's minutes starting in "dynamic". With first-run's tests of 2026-12-22 the eight held about 77 minutes each;
the step's limit is 115, about 10 of it the build.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UI = ROOT / "AmikaPhoneUITests"
TARGET = "AmikaPhoneUITests"
CLASS = re.compile(r"^\s*(?:final\s+)?class\s+([A-Za-z0-9_]+)\s*:\s*XCTestCase\b", re.M)
SHARDS = ("dynamic", "rest", "late", "more", "extra", "tail", "plus", "last", "ninth")
DEFAULT = 5.0

# Minutes per class, or per test as "Class/test", in runs 50445764852 and 50462183383 (all shards), retries included:
# the larger of the two (a failing test's length varies by run; 0.1 for one that skipped itself).
MINUTES: dict[str, float] = {
    "AliveBlinkUITests": 2.3, "AliveBodyUITests": 2.2, "ArtProofUITests": 0.3, "AuditEvidenceUITests": 19.1,
    "CrisisUITests": 8.2, "DeleteAllUITests": 1.8, "DesignUITests": 4.2, "DeviceDayUITests": 2.5,
    "DiagnosticsUITests": 2.2, "DigestReplyUITests": 0.7, "DynamicTypeUITests": 14.6, "FirstEveningUITests": 0.1,
    "JournalUITests": 9.5, "KeepMemoryUITests": 6.1, "ListeningUITests": 0.9, "LiteChatUITests": 1.3,
    "LiteStateUITests": 1.1, "LookUITests": 1.4, "MemoryUITests": 15.5, "MindDownloadUITests": 12.9,
    "NeedsYouUITests": 0.9, "OnboardingUITests": 12.3, "PairingUITests": 2.0, "PhoneHandsUITests": 2.8,
    "PhoneHomeUITests": 9.9, "PhoneInteractionUITests": 0.4, "PhoneLabUITests": 3.0, "PhonePetUITests": 0.5,
    "PhoneWatchReplyUITests": 0.1, "PhoneWiringUITests": 10.8, "PocketUITests": 2.9, "ReduceMotionUITests": 0.1,
    "ResilienceUITests": 2.1, "SettingsGroupsUITests": 9.2, "SparksUITests": 0.7, "StreamingUITests": 1.2,
    "WaysInUITests": 4.5,
    # Measured in Compile apple jobs (job id): the classes the lead's 7704343e7 brought.
    "AbilitiesUITests": 12.4, "AliveJourneyUITests": 1.1, "ChatFollowsUITests": 1.9, "CheckupUITests": 11.4,
    "CrashShieldUITests": 4.0, "FloatUITests": 22.3, "HomeArtCardUITests": 2.7, "HomeAttentionUITests": 10.9,
    "HomeFullBodyUITests": 0.7, "HomeSettingsUITests": 15.9, "HomeTouchUITests": 12.2, "HomeWanderUITests": 5.2,
    "Live3DUITests": 2.1, "OpenGreetingUITests": 0.3, "SiriToolsUITests": 5.5,
    # Compile 51024203473 (three of its five tests failing, one of them after 11 minutes).
    "OneLookUITests": 13.8,
    # Measured in Compiles 51562499848, 51585095433 and 51605267470; the last is a guess (one of its three sizes took 2.8).
    "HandsProofUITests/testAGrantedEveryRowReadsBack": 7.0,
    "HandsProofUITests/testBRefusedForRealIsNamed": 2.3,
    "HandsProofUITests/testCEachRefusalInTurnIsNamed": 7.2,
    "HandsProofUITests/testDRowsAtEveryTextSize": 16.0,
    "HandsProofUITests/testERowsAtTheLargestTextSizes": 14.0,
    # The Stability workflow's own tests: each skips itself without STORM_RUN / STORM_SCREENS, which ci.yml never sets.
    **{f"Storm{name}UITests": 0.1 for name in ("Bar", "Download", "Lifecycle", "Monkey", "RealPath", "Screens", "Voice", "WatchLink")},
    # Skips itself without AMIKA_PROBE, which ci.yml never sets (Compile's release-probe job and bar-probe.yml do).
    "ReleaseProbeUITests": 0.1,
    "EasySetupUITests/testHomesSetupCardIsShortAtTheLargestSize": 2.9,
    "EasySetupUITests/testLaterRequestsNothingAndTheSetupCardOffersTheDownload": 0.7,
    "EasySetupUITests/testLaterWithNoMacIsLiveOnLiteNotDemo": 2.2,
    "EasySetupUITests/testNewScreensPassTheAuditDark": 8.8,
    "EasySetupUITests/testNewScreensPassTheAuditLargestDarkNotice": 5.0,
    "EasySetupUITests/testNewScreensPassTheAuditLargestDarkSetup": 23.1,
    "EasySetupUITests/testNewScreensPassTheAuditLargestLightNotice": 23.8,
    "EasySetupUITests/testNewScreensPassTheAuditLargestLightSetup": 55.2,
    "EasySetupUITests/testNewScreensPassTheAuditLight": 33.3,
    "EasySetupUITests/testNoMemoryReadingSaysNotMeasured": 0.2,
    "EasySetupUITests/testTheDefaultPathReachesHomeWithNoMacAndNoSettings": 2.4,
    "EasySetupUITests/testTooLittleMemoryWarnsAndSaysWhatSheDoesWithoutIt": 0.7,
    "EasySetupUITests/testTooLittleSpaceSaysHowMuchToFree": 10.2,
    # first-run's and first-day-qa's classes, in Compile probes from 2026-12-20 to 2026-12-21 (retries included):
    # the larger of the runs, but the last, passing one for the FirstDay tests that waited out 600 s until first-run
    # fixed what they found (test02, test03 and FirstDayChatUITests; test08 and test09 last ran failing). Not measured, so DEFAULT: FirstDayUITests' two
    # audits (test10, test11), ChatScrolledUpUITests and HerMindSettingsUITests.
    "FirstRunUITests": 18.8,
    "WorkingUITests/testEachStateShowsEveryLineGreenOrAmberWithItsFix": 4.6,
    "WorkingUITests/testTheFirstPartPassesTheAuditAtEverySizeLightAndDark": 10.1,
    "WorkingUITests/testTheSecondPartPassesTheAuditAtEverySizeLightAndDark": 10.1,
    "WorkingUITests/testTheThirdPartPassesTheAuditAtEverySizeLightAndDark": 11.9,
    "WorkingUITests/testTheFourthPartPassesTheAuditAtEverySizeLightAndDark": 8.1,
    "WorkingUITests/testTheSetupSheetAndTheWatchStepPassTheAuditInEveryLook": 5.8,
    "WorkingUITests/testSetupsLastStepLinksToTheScreen": 1.1,
    "FirstDayChatUITests/testAFlaggedTurnShowsTheNumbersFirstWithTheKeyboardAway": 0.5,
    "FirstDayChatUITests/testAFlaggedTurnShowsTheNumbersFirstAtTheLargestSize": 1.1,
    "FirstDayChatUITests/testChatFollowsNewLinesAndTheKeyboardCanBePutAway": 1.0,
    "FirstDayChatUITests/testAPullToRefreshWithNoMacSaysNothingAboutAMac": 0.4,
    "FirstDayUITests/test01AFreshInstallWalksSetupToHomeWithNoMac": 2.2,
    "FirstDayUITests/test02ATypedHiGetsAnAnswerOrOnePlainLineSayingWhatIsMissing": 0.7,
    "FirstDayUITests/test03ATypedCrisisLineGetsTheCardAndTheNumbersFirst": 0.6,
    "FirstDayUITests/test04EverydayAsksEachGetAnHonestLineAndPromptOnlyWhenNeeded": 1.3,
    "FirstDayUITests/test04bTheListCalendarAndPlaceAsksTypedOnHome": 1.9,
    "FirstDayUITests/test05ImportHerArtFromAFileReplacesTheStandIn": 2.6,
    "FirstDayUITests/test06EverySettingsSwitchFlipsAndStays": 19.6,
    "FirstDayUITests/test07EverySettingsRowOpens": 1.3,
    "FirstDayUITests/test08DeleteAllLeavesAFreshApp": 12.3,
    "FirstDayUITests/test09HerMindsDownloadStartsAndSaysHowFarItIs": 10.8,
}

TEST = re.compile(r"^\s*func\s+(test[A-Za-z0-9_]*)\s*\(", re.M)


def classes(folder: Path = UI) -> list[str]:
    found: set[str] = set()
    for f in folder.glob("*.swift"):
        found.update(CLASS.findall(f.read_text(encoding="utf-8")))
    return sorted(found)


def tests(name: str, folder: Path = UI) -> list[str]:
    """The test methods of class `name`, from the file that declares it (a split class keeps one class to its file)."""
    for f in sorted(folder.glob("*.swift")):
        text = f.read_text(encoding="utf-8")
        if name in CLASS.findall(text):
            return sorted(set(TEST.findall(text)))
    return []


def minutes(item: str) -> float:
    return MINUTES.get(item, DEFAULT)


def items(slow: list[str], every: list[str], folder: Path = UI) -> list[str]:
    """What gets packed: each class, or "Class/test" for each test of a class MINUTES times test by test."""
    out: list[str] = []
    for c in every:
        if c in slow:
            continue
        if any(k.startswith(c + "/") for k in MINUTES) and (names := tests(c, folder)):
            out += [f"{c}/{t}" for t in names]
        else:
            out.append(c)
    return out


def pack(slow: list[str], every: list[str], folder: Path = UI) -> dict[str, list[str]]:
    """Each shard's items. Ties go to the earlier shard and equal minutes by name, so the packing is the same on
    every runner."""
    bins: dict[str, list[str]] = {s: [] for s in SHARDS}
    load = {s: 0.0 for s in SHARDS}
    for c in slow:
        bins["dynamic"].append(c)
        load["dynamic"] += minutes(c)
    for c in sorted(items(slow, every, folder), key=lambda c: (-minutes(c), c)):
        shard = min(SHARDS, key=lambda s: (load[s], SHARDS.index(s)))
        bins[shard].append(c)
        load[shard] += minutes(c)
    return bins


def picks(shard: str, slow: list[str], every: list[str], folder: Path = UI) -> list[str]:
    if shard not in SHARDS:
        raise SystemExit(f"unknown shard {shard!r}: one of {', '.join(SHARDS)}")
    bins = pack(slow, every, folder)
    if shard == "rest":
        others = [c for s in SHARDS if s != "rest" for c in bins[s]]
        return [f"-skip-testing:{TARGET}/{c}" for c in sorted(others)]
    return [f"-only-testing:{TARGET}/{c}" for c in bins[shard]]


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    slow = os.environ.get("SLOW", "").split()
    if not slow:
        print("SLOW is empty", file=sys.stderr)
        return 2
    print(" ".join(picks(argv[1], slow, classes())))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
