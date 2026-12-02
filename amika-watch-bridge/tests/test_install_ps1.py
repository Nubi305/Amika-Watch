"""install.ps1 / uninstall.ps1 cannot run here (Linux, no PowerShell): their key lines are checked, and the CI job
install-windows runs them for real on windows-latest. Also: shellcheck on the shell scripts when it is installed
(CI installs it), and the CI jobs that judge the installers exist."""
import re
import shutil
import subprocess
from pathlib import Path

import pytest

BRIDGE = Path(__file__).resolve().parent.parent
ROOT = BRIDGE.parent
INSTALL = (BRIDGE / "install.ps1").read_text(encoding="utf-8")
UNINSTALL = (BRIDGE / "uninstall.ps1").read_text(encoding="utf-8")


def code(text):
    """The script without comments and the <# ... #> help block."""
    text = re.sub(r"<#.*?#>", "", text, flags=re.S)
    return "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("#"))


def test_firewall_rule_is_private_only_and_needs_consent():
    body = code(INSTALL)
    rules = re.findall(r"New-NetFirewallRule[^\n\"]*", body)
    assert len(rules) == 2 and all("-Profile Private" in r for r in rules)
    assert "Public" not in " ".join(rules) and "-Profile Any" not in body and "Domain" not in " ".join(rules)
    assert "[ValidateSet('ask', 'yes', 'no')][string]$Firewall = 'ask'" in body
    assert "if ($Yes) { $answer = 'no' }" in body  # non-interactive never changes the firewall unless -Firewall yes
    assert "Read-Host" in body and "[y/N]" in body
    assert body.index("Test-Admin") < body.index("Invoke-Expression $addCmd")


def test_autostart_is_a_startup_shortcut_by_default_and_nssm_only_when_installed():
    body = code(INSTALL)
    assert "[Environment]::GetFolderPath('Startup')" in body and "'Amika Bridge.lnk'" in body
    assert "start-bridge.bat" in body
    nssm_block = body[body.index("} elseif ($UseNssm) {"):body.index("$lnk = Get-StartupShortcut")]
    assert "if (-not $nssm) { Fail" in nssm_block and "Test-Admin" in nssm_block
    assert "AppExit 2 Exit" in nssm_block  # same as README: a bad .env is not restarted forever


def test_install_uses_the_shared_helper_for_env_port_checks_and_pairing():
    body = code(INSTALL)
    for step in ("@('env', $Here)", "@('port', $Here)", "'checks', $Here", "@('pair', $Here)", "@('stamp', $Here, 'check')"):
        assert step in body
    assert "if ((Invoke-Helper @('port', $Here)) -ne 0) { exit 2 }" in body
    assert "& $VenvPy $Helper @HelperArgs | Out-Host" in body  # helper output never pollutes the return value
    assert "3, 11" in body  # Python 3.11+


def test_upgrade_backs_up_before_pulling_and_stops_on_failure():
    body = code(INSTALL)
    up = body[body.index("if ($Upgrade) {"):body.index("Step 'Requirements'")]
    assert up.index("backup.bat") < up.index("pull --ff-only")
    assert "The backup failed, so nothing was updated" in up and "git pull failed" in up
    assert "Stop-Bridge" in up  # Windows locks files in .venv while python runs


def test_uninstall_removes_autostart_rules_and_keeps_data_unless_purge():
    body = code(UNINSTALL)
    assert "Remove-Item -Force $lnk" in body and "nssm remove $ServiceName confirm" in body
    assert "Remove-NetFirewallRule -DisplayName $rule" in body
    assert "@('Amika Bridge', 'Amika Bridge mDNS')" in body
    purge = body[body.index("if ($Purge) {"):]
    assert "'.env', 'bridge.db', 'bridge.db-wal', 'bridge.db-shm'" in purge and "'.venv', 'logs'" in purge
    assert body.index("if ($Purge) {") > body.index("Remove-NetFirewallRule")


@pytest.mark.parametrize("text", [INSTALL, UNINSTALL], ids=["install", "uninstall"])
def test_powershell_pitfalls(text):
    body = code(text)
    # "$Name:" inside a string is read as a scope-qualified variable and breaks the script: use "${Name}:".
    assert not re.search(r'"[^"\n]*\$(?!env:)[A-Za-z]+:[^\\]', body), re.search(r'"[^"\n]*\$(?!env:)[A-Za-z]+:[^\\]', body)
    assert body.count("{") == body.count("}") and body.count("(") == body.count(")")
    assert "Set-StrictMode -Version 2" in body and "$ErrorActionPreference = 'Stop'" in body
    assert text.isascii()
    # Windows PowerShell 5.1 drops the double quotes inside a native command's argument: python -c '...print("x")'
    # arrives as print(x). Use doubled single quotes there instead.
    assert not re.search(r"-c '[^'\n]*\"", body)  # Windows PowerShell 5.1 reads a BOM-less file as ANSI


def test_shell_scripts_pass_shellcheck():
    shellcheck = shutil.which("shellcheck")
    if shellcheck is None:
        pytest.skip("shellcheck not installed here (CI installs it)")
    result = subprocess.run([shellcheck, str(BRIDGE / "install.sh"), str(BRIDGE / "uninstall.sh"), str(ROOT / "resideload.sh")],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stdout


def test_scripts_are_executable_and_lf_only():
    for path in (BRIDGE / "install.sh", BRIDGE / "uninstall.sh", ROOT / "resideload.sh"):
        assert b"\r\n" not in path.read_bytes(), path
        assert path.stat().st_mode & 0o111, path


def test_ci_has_jobs_that_really_run_the_installers():
    ci = (ROOT / ".github/workflows/ci.yml").read_text()
    for job in ("install-windows:", "install-macos:", "install-lint:"):
        assert f"\n  {job}" in ci
    windows = ci[ci.index("\n  install-windows:"):]
    assert "runs-on: windows-latest" in windows and "install.ps1" in windows and "uninstall.ps1" in windows
    mac = ci[ci.index("\n  install-macos:"):]
    assert "runs-on: macos-latest" in mac and "install.sh" in mac and "launchctl" in mac and "resideload.sh --dry-run" in mac


def test_every_failure_message_is_explained_in_install_md():
    doc = (ROOT / "docs/INSTALL.md").read_text(encoding="utf-8")
    sources = [(BRIDGE / n).read_text(encoding="utf-8") for n in ("install.sh", "install.ps1")]
    sources.append((ROOT / "resideload.sh").read_text(encoding="utf-8"))
    messages = []
    for text in sources:
        messages += re.findall(r'''(?:\bfail|\bFail|\bproblem) ["']([^"'\n]+)''', text)
    assert len(messages) >= 20
    missing = []
    for message in messages:
        head = re.sub(r"^\$\S+ ", "", message)  # "$HERE/.venv exists ..." -> ".venv exists ..."
        head = re.split(r"[.:(;,]", head.replace("./install.sh", "install.sh"))[0].strip()
        head = re.sub(r"\$\{?\w+\}?", "", head).strip()
        if head and head not in doc:
            missing.append(head)
    assert not missing, missing
