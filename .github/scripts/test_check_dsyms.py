"""check_dsyms: an archive must keep the iPhone's dSYM (arm64) apart from the Watch's (arm64_32) (crash-hunt)."""
import struct
from pathlib import Path

import yaml

import check_dsyms

ROOT = Path(__file__).resolve().parents[2]


def thin(cpu: int) -> bytes:
    return struct.pack("<II", 0xFEEDFACF if cpu == check_dsyms.CPU_ARM64 else 0xFEEDFACE, cpu) + b"\0" * 24


def fat(*cpus: int) -> bytes:
    head = struct.pack(">II", 0xCAFEBABE, len(cpus))
    return head + b"".join(struct.pack(">IIIII", cpu, 0, 0, 0, 0) for cpu in cpus)


def archive(tmp_path: Path, files: dict[str, bytes]) -> Path:
    root = tmp_path / "Amika.xcarchive"
    for dsym, data in files.items():
        dwarf = root / "dSYMs" / dsym / "Contents/Resources/DWARF"
        dwarf.mkdir(parents=True)
        (dwarf / "Amika").write_bytes(data)
    return root


def test_build_23s_archive_kept_only_the_watchs_dsym_and_fails(tmp_path):
    # Both apps' dSYMs were Amika.app.dSYM; the one the archive kept was the Watch's (lead's symbolication run).
    old = archive(tmp_path, {"Amika.app.dSYM": thin(check_dsyms.CPU_ARM64_32)})
    problems = check_dsyms.check(old)
    assert any("iPhone" in p for p in problems)
    assert check_dsyms.main(["x", str(old)]) == 1


def test_both_dsyms_under_their_own_names_pass(tmp_path):
    good = archive(tmp_path, {"Amika.app.dSYM": thin(check_dsyms.CPU_ARM64),
                              "AmikaWatch.app.dSYM": fat(check_dsyms.CPU_ARM64_32, 0x0000000C)})
    assert check_dsyms.check(good) == [] and check_dsyms.warnings(good) == []
    assert check_dsyms.dsyms(good)["AmikaWatch.app.dSYM"] >= {"arm64_32"}


def test_no_dsyms_folder_fails_for_the_iphone_and_warns_for_the_watch(tmp_path):
    empty = tmp_path / "Empty.xcarchive"
    assert len(check_dsyms.check(empty)) == 1 and len(check_dsyms.warnings(empty)) == 1


def test_a_missing_watch_dsym_only_warns_so_an_upload_is_not_stopped(tmp_path):
    phone_only = archive(tmp_path, {"Amika.app.dSYM": thin(check_dsyms.CPU_ARM64)})
    assert check_dsyms.check(phone_only) == [] and check_dsyms.main(["x", str(phone_only)]) == 0
    assert check_dsyms.warnings(phone_only)


def test_a_file_that_is_not_mach_o_has_no_architecture():
    assert check_dsyms.archs(b"not a mach-o file") == set()


def test_project_yml_names_the_watch_dsym_apart_from_the_iphones():
    targets = yaml.safe_load((ROOT / "project.yml").read_text(encoding="utf-8"))["targets"]
    watch = targets["AmikaWatch"]["settings"]["base"]
    phone = targets["AmikaPhone"]["settings"]["base"]
    assert watch["PRODUCT_NAME"] == phone["PRODUCT_NAME"] == "Amika"  # why the names clashed
    assert watch["DWARF_DSYM_FILE_NAME"] == "AmikaWatch.app.dSYM"
    assert "DWARF_DSYM_FILE_NAME" not in phone  # the iPhone keeps Xcode's default, Amika.app.dSYM


def test_testflight_checks_and_keeps_the_dsyms_on_every_archive():
    text = (ROOT / ".github/workflows/testflight.yml").read_text(encoding="utf-8")
    data = yaml.safe_load(text)
    for job in ("rehearsal", "upload"):
        steps = data["jobs"][job]["steps"]
        runs = "\n".join(step.get("run", "") for step in steps)
        assert "check_dsyms.py build/Amika.xcarchive" in runs, job
    kept = [step for step in data["jobs"]["upload"]["steps"] if "upload-artifact" in step.get("uses", "")]
    assert kept and kept[0]["with"]["path"] == "build/Amika.xcarchive/dSYMs"
    assert kept[0]["with"]["retention-days"] == 30
    assert kept[0].get("if") == "always()"
