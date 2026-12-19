# Every model and package the apps ship is named in THIRD_PARTY_NOTICES.md (the lead: a licence condition; a new
# dependency without an entry fails the gate). The app shows that file at Settings > About > Licenses.
import json
from pathlib import Path

import notices_coverage

ROOT = Path(__file__).resolve().parents[2]


def test_this_repos_notices_name_everything_that_ships():
    assert notices_coverage.missing(ROOT) == []


def test_what_it_looks_for_in_this_repo():
    wanted = notices_coverage.wanted(ROOT)
    screen = [m for m in json.loads((ROOT / "PhoneModels/phone_models.json").read_text())["models"]
              if m["role"] == "screen"][0]["version"]  # the routed file's version moves with crisis-reach's rounds
    for name in ("FluidInference/kokoro-82m-coreml", "FluidInference/silero-vad-coreml", "ggml-org/gemma-3-4b-it-GGUF",
                 screen, "swift-crypto 4.5.2", "swift-asn1 1.7.6", "FluidAudio 0.18.5",
                 "llama.cpp b13004", "given_names.txt", "soul_text.json", "Silero"):
        assert any(name == w.split(": ", 1)[1] for w in wanted), name
    # The crisis screen's version changes with every crisis round (round 7's routed file broke a pinned name here):
    # whatever phone_models.json ships must be looked for, by its family name.
    assert any(w.split(": ", 1)[1].startswith("crisis-screen-5c38ec7c-") for w in wanted), wanted


def tree(tmp_path: Path, notices: str) -> Path:
    """A made-up repository with one of each thing that ships."""
    (tmp_path / "PhoneModels").mkdir()
    (tmp_path / "PhoneModels/phone_models.json").write_text(json.dumps({"models": [
        {"id": "v", "version": "MadeUp/voice-model@0123abcd"}, {"id": "s", "version": "screen-0001"}]}))
    (tmp_path / "AmikaCore/MindLlama").mkdir(parents=True)
    (tmp_path / "AmikaCore/Package.resolved").write_text(json.dumps({"pins": [
        {"identity": "made-up-kit", "location": "https://example.invalid/made-up-kit.git", "state": {"version": "1.2.3"}}]}))
    (tmp_path / "AmikaCore/Package.swift").write_text('.package(url: "https://example.invalid/made-up-kit.git", exact: "1.2.3")')
    (tmp_path / "AmikaVoiceKit").mkdir()
    (tmp_path / "AmikaVoiceKit/Package.swift").write_text('.package(url: "https://example.invalid/VoiceThing.git", exact: "0.9.0", traits: ["TTS"])')
    (tmp_path / "tools/mind").mkdir(parents=True)
    (tmp_path / "tools/mind/fetch_llama_xcframework.sh").write_text("TAG=b42\n")
    (tmp_path / "AmikaCore/Sources/AmikaCore/Resources").mkdir(parents=True)
    (tmp_path / "AmikaCore/Sources/AmikaCore/Resources/given_names.txt").write_text("Made\n")
    (tmp_path / "AmikaCore/Sources/AmikaCore/Resources/soul_text.json").write_text("{}")
    (tmp_path / "AmikaWatch/Models").mkdir(parents=True)
    (tmp_path / "AmikaWatch/Models/LICENSE-silero-vad.txt").write_text("MIT")
    (tmp_path / "project.yml").write_text("packages:\n  AmikaCore:\n    path: AmikaCore\n")
    (tmp_path / "THIRD_PARTY_NOTICES.md").write_text(notices)
    return tmp_path


FULL = ("MadeUp/voice-model at 0123abcd; screen-0001; made-up-kit 1.2.3; VoiceThing 0.9.0; llama.cpp b42; "
        "given_names.txt; soul_text.json; Silero VAD")


def test_a_made_up_tree_with_every_entry_passes(tmp_path):
    assert notices_coverage.missing(tree(tmp_path, FULL)) == []


def test_a_new_package_without_an_entry_fails(tmp_path):
    missing = notices_coverage.missing(tree(tmp_path, FULL.replace("VoiceThing 0.9.0; ", "")))
    assert missing == ["AmikaVoiceKit/Package.swift: VoiceThing 0.9.0"]


def test_a_model_at_a_new_revision_without_an_entry_fails(tmp_path):
    missing = notices_coverage.missing(tree(tmp_path, FULL.replace("0123abcd", "0000")))
    assert missing == ["PhoneModels/phone_models.json: 0123abcd"]


def test_a_remote_package_in_project_yml_must_be_named(tmp_path):
    root = tree(tmp_path, FULL)
    (root / "project.yml").write_text("packages:\n  Shiny:\n    url: https://example.invalid/Shiny.git\n    exactVersion: 2.0.0\n")
    assert notices_coverage.missing(root) == ["project.yml: Shiny 2.0.0"]
