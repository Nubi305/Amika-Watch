"""uv (docs/REUSE.md section 1 item 9): pyproject.toml, requirements.txt and uv.lock list the same exact versions, so
`uv sync --locked` (install.sh, install.ps1) installs what CI tests with pip, and every locked package has a hash."""
import re
import tomllib
from pathlib import Path

BRIDGE = Path(__file__).resolve().parent.parent


def norm(name):
    return re.sub(r"[-_.]+", "-", name).lower()


def requirements():
    pins = {}
    for line in (BRIDGE / "requirements.txt").read_text().splitlines():
        line = line.split("#")[0].strip()
        if "==" in line:
            name, version = line.split("==")
            pins[norm(name)] = version.strip()
    return pins


def pyproject():
    deps = tomllib.loads((BRIDGE / "pyproject.toml").read_text())["project"]["dependencies"]
    return {norm(d.split("==")[0]): d.split("==")[1] for d in deps}


def lock():
    return tomllib.loads((BRIDGE / "uv.lock").read_text())


def test_pyproject_pins_are_requirements_txt_exactly():
    assert pyproject() == requirements()
    assert all("==" in d for d in tomllib.loads((BRIDGE / "pyproject.toml").read_text())["project"]["dependencies"])


def test_uv_lock_has_every_pin_at_that_version_with_hashes():
    packages = {norm(p["name"]): p for p in lock()["package"]}
    for name, version in requirements().items():
        assert name in packages, name
        assert packages[name]["version"] == version, name
    for name, package in packages.items():
        if package.get("source", {}).get("virtual"):
            continue  # the project itself
        files = package.get("wheels", []) + ([package["sdist"]] if "sdist" in package else [])
        assert files and all(f["hash"].startswith("sha256:") for f in files), name


def test_uv_lock_was_made_from_this_pyproject():
    data, project = lock(), tomllib.loads((BRIDGE / "pyproject.toml").read_text())["project"]
    assert data["requires-python"] == project["requires-python"]
    root = next(p for p in data["package"] if p["name"] == project["name"])
    locked = {norm(d["name"]): d["specifier"].removeprefix("==") for d in root["metadata"]["requires-dist"]}
    assert locked == pyproject()


def test_python_version_file_is_allowed_by_requires_python():
    pinned = (BRIDGE / ".python-version").read_text().strip()
    minimum = tomllib.loads((BRIDGE / "pyproject.toml").read_text())["project"]["requires-python"].removeprefix(">=")
    assert tuple(map(int, pinned.split("."))) >= tuple(map(int, minimum.split(".")))
