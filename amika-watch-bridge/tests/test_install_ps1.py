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


def test_autostart_is_a_startup_shortcut_by_default_and_a_winsw_service_only_when_asked():
    body = code(INSTALL)
    assert "[Environment]::GetFolderPath('Startup')" in body and "'Amika Bridge.lnk'" in body
    assert "start-bridge.bat" in body
    service = body[body.index("} elseif ($Service) {"):body.index("$lnk = Get-StartupShortcut\n    $target")]
    assert "if (-not (Test-Admin)) { Fail" in service
    assert "Get-Pinned $WinSwUrl $WinSwSha256 $ServiceExe 'WinSW'" in service
    assert "Remove-Item -Force $lnk" in service  # one autostart, not two
    assert "nssm" not in service.lower().replace("(nssm)", "")  # NSSM is gone; only an old install is detected


def test_winsw_is_pinned_by_hash_and_the_service_runs_as_the_user_not_localsystem():
    body = code(INSTALL)
    assert "$WinSwUrl = 'https://github.com/winsw/winsw/releases/download/v2.14.2/WinSW.NET462.exe'" in body
    assert "$WinSwSha256 = '362b15af2f8914e56f79b47f464b3ed3b51e11c7aba13a3d33cb536e7e0cdb69'" in body
    assert "LocalSystem" not in body and "LocalService" not in body
    assert '[string]$ServiceUser = "$env:USERDOMAIN\\$env:USERNAME"' in body
    assert "<allowservicelogon>true</allowservicelogon>" in body
    # the password is in the XML only for `install`, and removed in a finally block whatever happens
    install = body[body.index("Write-ServiceXml $ServiceUser $password"):]
    assert install.index("& $ServiceExe install") < install.index("} finally {") < install.index("Write-ServiceXml  #")
    assert "if ($Yes) { Fail 'The service runs as your Windows account" in body  # never a silent LocalSystem fallback
    for line in ('<onfailure action="restart" delay="10 sec"/>', "<resetfailure>1 hour</resetfailure>",
                 '<log mode="roll-by-size">', "<startmode>Automatic</startmode>", "<arguments>main.py</arguments>"):
        assert line in body


def test_service_never_ends_up_as_a_system_account():
    # Review B1: a blank password meant no <serviceaccount>, so WinSW installed the service as LocalSystem, silently.
    body = code(INSTALL)
    xml = body[body.index("function Write-ServiceXml"):body.index("function Stop-Bridge")]
    assert "if ($Account) {" in xml and "if (-not $Password) { Fail" in xml  # an account always comes with its password
    step = body[body.index("$password = $env:AMIKA_SERVICE_PASSWORD"):body.index("$lnk = Get-StartupShortcut")]
    empty = step.index("if (-not $password) {\n            Fail 'The password was empty.")
    assert empty < step.index("Write-ServiceXml $ServiceUser $password")
    assert step.index("Test-BuiltinAccount $ServiceUser") < step.index("Write-ServiceXml $ServiceUser $password")
    # after install, what Windows stored is read back; a wrong account is uninstalled and fails
    after = step[step.index("& $ServiceExe install"):]
    assert after.index("Get-CimInstance Win32_Service") < after.index("& $ServiceExe uninstall") < after.index("Fail \"The service was installed as")
    assert "installed as $startName" in after and "installed as $ServiceUser (" not in after
    # an existing service is checked too, not accepted as "already installed"
    existing = body[body.index("if ($existing) {\n        $who = $existing.StartName"):body.index("already installed (runs as")]
    assert "Test-BuiltinAccount $who" in existing and "a Windows system account" in existing and "Get-AccountKey $who" in existing
    builtin = body[body.index("function Test-BuiltinAccount"):body.index("function Start-Bridge")]
    for name in ("'localsystem'", "'nt authority\\'", "'nt service\\'", "(-not $a)"):
        assert name in builtin
    # a new service takes over from a running Startup-shortcut Bridge
    assert "$serviceNew = $false" in body and "if ($running -and ($envChanged -or $serviceNew)) {" in body


def test_a_venv_not_made_by_uv_stops_the_bridge_before_uv_rebuilds_it():
    body = code(INSTALL)
    sync = body[body.index("$env:UV_PYTHON_PREFERENCE = 'only-managed'"):body.index("& $Uv sync --locked")]
    assert "pyvenv.cfg" in sync and "'^uv\\s*='" in sync and "Stop-Bridge" in sync


def test_uninstallers_say_how_to_turn_tailscale_serve_off_and_what_uv_leaves():
    for name in ("uninstall.ps1", "uninstall.sh"):
        text = (BRIDGE / name).read_text()
        assert "TAILSCALE_URL" in text and "tailscale serve --https=443 off" in text, name
        assert "uv python dir" in text and "uv cache dir" in text, name
    assert "for dir in .venv .tools logs; do" in (BRIDGE / "uninstall.sh").read_text()


def test_downloads_are_hash_checked_before_use_and_never_piped_into_iex():
    body = code(INSTALL)
    pinned = body[body.index("function Get-Pinned"):body.index("function Get-Uv")]
    assert pinned.index("Invoke-WebRequest") < pinned.index("Get-FileHash -Algorithm SHA256") < pinned.index("Move-Item")
    assert "does not match its pinned SHA-256" in pinned
    assert not re.search(r"\b(iex|Invoke-Expression)\b[^\n]*(irm|Invoke-RestMethod|Invoke-WebRequest|DownloadString)", body)
    assert not re.search(r"(irm|Invoke-RestMethod|DownloadString)[^\n]*\|\s*(iex|Invoke-Expression)", body)
    assert "$UvVersion = '0.13.10'" in body
    assert len(re.findall(r"'uv-[\w-]+\.zip', '[0-9a-f]{64}'", body)) == 2
    assert "$env:UV_PYTHON_PREFERENCE = 'only-managed'" in body and "& $Uv sync --locked --no-dev --quiet" in body


def test_uninstall_removes_autostart_rules_and_keeps_data_unless_purge():
    body = code(UNINSTALL)
    assert "Remove-Item -Force $lnk" in body
    assert "& $ServiceExe uninstall" in body and "nssm remove $ServiceName confirm" in body  # WinSW, or an old NSSM
    assert "Remove-NetFirewallRule -DisplayName $rule" in body
    assert "@('Amika Bridge', 'Amika Bridge mDNS')" in body
    purge = body[body.index("if ($Purge) {"):]
    assert "'.env', 'bridge.db', 'bridge.db-wal', 'bridge.db-shm'" in purge and "'.venv', '.tools', 'logs'" in purge
    assert body.index("if ($Purge) {") > body.index("Remove-NetFirewallRule")


@pytest.mark.parametrize("text", [INSTALL, UNINSTALL], ids=["install", "uninstall"])
def test_a_process_already_gone_does_not_fail_the_script(text):
    # F-build-76: taskkill /T on a tree with a child already exiting writes "could not be terminated" to stderr, which
    # Windows PowerShell 5.1 under 'Stop' made fatal (uninstall.ps1 exited 1, CI run 47505213291).
    body = code(text)
    assert body.count("& taskkill.exe") == 1, "every kill goes through Stop-ProcessTree"
    helper = body[body.index("function Stop-ProcessTree"):]
    helper = helper[:helper.index("\n}") + 2]
    assert "$ErrorActionPreference = 'Continue'" in helper
    assert "try { & taskkill.exe /T /F /PID $Id 2>$null | Out-Null } catch {" in helper
    assert "$global:LASTEXITCODE = 0" in helper
    assert body.index("function Stop-ProcessTree") < body.index("Stop-ProcessTree $")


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
    windows = windows[:windows.index("\n  install-macos:")]
    assert "runs-on: windows-latest" in windows and "install.ps1" in windows and "uninstall.ps1" in windows
    assert "-Service -ServiceUser" in windows and "StartName" in windows and "Stop-Process -Id $before -Force" in windows
    mac = ci[ci.index("\n  install-macos:"):]
    assert "runs-on: macos-latest" in mac and "install.sh" in mac and "launchctl" in mac and "resideload.sh --dry-run" in mac
    assert "resideload.sh --install-agent" in mac
    for job in (windows, mac):
        assert "uses: actions/setup-python" not in job and "AMIKA_PYTHON" not in job  # uv installs Python itself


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
        # a $Variable inside a message matches any one word in the doc ("Could not download $What" ~ "... uv ...")
        head = re.sub(r"\s*\$\{?\w+\}?\s*$", "", head)  # a trailing variable (a path) is left out
        parts = re.split(r"\$\{?\w+\}?", head)
        pattern = r"\S+".join(re.escape(part) for part in parts).strip()
        if head.strip() and not re.search(pattern.strip(), doc):
            missing.append(head)
    assert not missing, missing


def test_install_md_does_not_recommend_altstore_which_cannot_install_watch_apps():
    # altstoreio/AltStore#229: AltStore and SideStore cannot install an Apple Watch app. Every paragraph that names
    # them must say so; none may tell the user to use them.
    doc = (ROOT / "docs/INSTALL.md").read_text(encoding="utf-8")
    paragraphs = [p for p in re.split(r"\n\s*\n", doc) if re.search(r"altstore|sidestore", p, re.I)]
    assert paragraphs, "INSTALL.md should warn that AltStore does not work"
    for paragraph in paragraphs:
        assert "cannot install" in paragraph and "Watch app" in paragraph, paragraph
        assert not re.search(r"(install|open|use)\s+(AltServer|AltStore|SideStore)\b", paragraph), paragraph
    assert not re.search(r"^#+ .*AltStore", doc, re.M | re.I)  # no section offering it
    assert "altstore" not in (ROOT / "resideload.sh").read_text().lower()


def test_install_md_is_mac_first_and_keeps_no_mac_with_watchbridge_as_an_untested_candidate():
    doc = (ROOT / "docs/INSTALL.md").read_text(encoding="utf-8")
    headings = re.findall(r"^## (.+)$", doc, re.M)
    # The user has a Mac laptop and no Windows PC (D-52): the Mac path comes first, in five numbered steps.
    assert [h[:2] for h in headings[:5]] == ["1.", "2.", "3.", "4.", "5."] and "setup-mac.sh" in headings[0] + doc[:1500]
    assert headings[-1].startswith("Alternatives")  # the Windows and no-Mac paths moved to the end, kept whole
    assert doc.index("## Alternatives") < doc.index("### No Mac (Windows)") < doc.index("### Windows PC: the path, in steps")
    mac = doc[:doc.index("## Upkeep")]
    for said in ("./setup-mac.sh", "never types it for you", "https://ollama.com/download/mac", "--keep-awake on",
                 "--keep-awake off", "fall back to\nLite Amika", "**Not measured: any run of `setup-mac.sh` on a real Mac**",
                 "resideload.sh --install-agent", "claude/v15-desktop", "D-009", "Pair Bridge", "without `--cpu`",
                 "no\nOpenRouter key"):
        assert said in mac, said
    section = doc[doc.index("### No Mac (Windows)"):doc.index("### Windows PC: the path, in steps")]
    assert "Amika-unsigned-ipa" in section and "Run workflow" in section and "7 days" in section
    assert "https://github.com/AdminZachary/WatchBridge" in section and "MIT, v0.1.8" in section
    assert "a candidate, not tested with Amika" in section and "**not measured**" in section
    assert "separate Apple ID" in section and "asks for that Apple ID's" in section and "password" in section
    assert "third-party" in section and "not signed" in section
    assert "**It is public:**" in section and "no API key" in section and "no private art (D-009)" in section
    assert "the CI-built app shows a soft glow instead of her" in section and "ART_PACK_DIR" in section
    assert "ALIVE.md#art-from-your-pc" in section
    assert section.count("- [ ]") >= 7
    for item in ("your own", "SmartScreen", "free Apple ID", "complication", "App Group", "One Watch"):
        assert item in section, item
    resign = doc[doc.index("## Re-signing every 7 days"):doc.index("## When something fails")]
    assert "**Windows:** WatchBridge" in resign and "--install-agent" in resign  # both ways, Mac kept as the alternative


def test_tailscale_step_is_opt_in_and_restarts_a_running_bridge_when_env_changed():
    body = code(INSTALL)
    assert "[switch]$Tailscale" in body
    step = body[body.index("Step 'Tailscale"):body.index("Step 'Start at login'")]
    assert "if ($Tailscale) {" in step and "@('tailscale', $Here, '--setup')" in step and "@('tailscale', $Here)" in step
    assert "winget" not in body.lower() and "tailscale-setup" not in body.lower()  # never installs it
    start = body[body.index("Step 'Start'"):]
    assert start.index("if ($running -and ($envChanged -or $serviceNew)) {") < start.index("Stop-Bridge")
    sh = (BRIDGE / "install.sh").read_text()
    assert "--tailscale) TAILSCALE=1 ;;" in sh and '"$HELPER" tailscale "$HERE" --setup' in sh
    doc = (ROOT / "docs/INSTALL.md").read_text(encoding="utf-8")
    assert "## Away from home: Tailscale (optional)" in doc and "never installs Tailscale" in doc
    assert "100.64.0.0/10" in doc and "**Not measured**" in doc
