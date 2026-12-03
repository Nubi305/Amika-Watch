"""CI tooling pins (docs/REUSE.md "Fix first" 3): XcodeGen comes from a pinned release with a checked SHA-256."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CI = (ROOT / ".github" / "workflows" / "ci.yml").read_text()
INSTALL = (ROOT / ".github" / "scripts" / "install_xcodegen.sh").read_text()


def test_no_unpinned_xcodegen_install():
    assert "brew install xcodegen" not in CI
    # Every job that runs xcodegen installs it through the pinned script: apple (iPhone), apple-watch, wc-pair.
    jobs = re.split(r"\n  (?=[a-z][a-z0-9-]*:\n)", CI)
    users = sorted(j.split(":", 1)[0].strip() for j in jobs if re.search(r"(?:^\s*(?:run:\s*)?|/)xcodegen\s*$", j, re.M))
    installers = sorted(j.split(":", 1)[0].strip() for j in jobs if ".github/scripts/install_xcodegen.sh" in j)
    assert users and users == installers


def test_the_install_script_pins_a_version_and_checks_its_hash():
    version = re.search(r'^XCODEGEN_VERSION="(\d+\.\d+\.\d+)"$', INSTALL, re.M)
    digest = re.search(r'^XCODEGEN_SHA256="([0-9a-f]{64})"$', INSTALL, re.M)
    assert version and digest
    assert "releases/download/${XCODEGEN_VERSION}/xcodegen.zip" in INSTALL
    assert 'shasum -a 256 -c -' in INSTALL and "set -euo pipefail" in INSTALL


def test_swift_format_config_is_four_spaces_and_130_columns():
    import json
    config = json.loads((ROOT / ".swift-format").read_text())
    assert config["indentation"] == {"spaces": 4} and config["lineLength"] == 130
