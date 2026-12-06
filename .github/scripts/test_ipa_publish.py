"""ipa.yml's public download (easy-install item 3) is the user's decision: until the repository variable
AMIKA_PUBLISH_IPA is 1 it must do nothing, and only its own job may write to the repository."""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]


def load() -> dict:
    data = yaml.safe_load((ROOT / ".github/workflows/ipa.yml").read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))
    return data


def test_the_publish_job_is_off_unless_the_variable_is_1_and_only_on_main_or_the_lead():
    job = load()["jobs"]["publish"]
    assert job["if"] == ("vars.AMIKA_PUBLISH_IPA == '1' && (github.ref == 'refs/heads/main' || "
                         "github.ref == 'refs/heads/claude/epic-brown-wgr4lg')")
    assert job["needs"] == "ipa" and job["runs-on"] == "ubuntu-latest"


def test_only_the_publish_job_writes_and_the_build_stays_read_only():
    data = load()
    assert data["permissions"] == {"contents": "read"}
    assert "permissions" not in data["jobs"]["ipa"]
    assert data["jobs"]["publish"]["permissions"] == {"contents": "write"}


def test_it_publishes_the_ipa_and_its_sha256_on_one_rolling_prerelease_that_install_amika_reads():
    run = load()["jobs"]["publish"]["steps"][1]["run"]
    assert "sha256sum Amika-unsigned.ipa > Amika-unsigned.ipa.sha256" in run
    assert "gh release create amika-latest Amika-unsigned.ipa Amika-unsigned.ipa.sha256 --prerelease" in run
    script = (ROOT / "install-amika.sh").read_text()
    assert 'PUBLIC_TAG="amika-latest"' in script and 'IPA_NAME="Amika-unsigned.ipa"' in script


def test_the_triggers_are_unchanged():
    assert set(load()["on"]) == {"workflow_dispatch", "push"}
    assert load()["on"]["push"] == {"branches": ["main"]}
