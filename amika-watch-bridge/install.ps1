<#
.SYNOPSIS
  Amika Bridge installer for Windows 10/11. docs/INSTALL.md walks through it.

.DESCRIPTION
  .\install.ps1                 install, or check an existing install (a second run changes nothing)
  .\install.ps1 -Upgrade        backup first (backup.bat), git pull, reinstall the requirements, restart
  .\install.ps1 -Yes            no questions (CI); the firewall is then left alone unless -Firewall yes
  .\install.ps1 -Firewall yes   add the inbound rule for Private networks only (needs an Administrator prompt)
  .\install.ps1 -UseNssm        run the Bridge as a Windows service with NSSM (only if nssm is already installed;
                                Administrator prompt). Default: a shortcut to start-bridge.bat in the Startup folder.
  .\install.ps1 -NoAutostart -NoStart -SkipChecks

  It checks Python 3.11+, makes .venv, installs the pinned requirements.txt, writes .env from .env.example with a
  fresh random BRIDGE_API_KEY (only your Windows user can read it; an existing .env or key is never overwritten),
  checks BRIDGE_PORT is free, registers autostart, starts the Bridge, reports OpenAmika and Ollama as
  ok / missing / not checked, and prints the pairing code. It never downloads a model.
  If Windows blocks the script: powershell -ExecutionPolicy Bypass -File .\install.ps1
  Remove everything with .\uninstall.ps1 (bridge.db and .env stay unless -Purge).
#>
[CmdletBinding()]
param(
    [switch]$Upgrade,
    [switch]$Yes,
    [ValidateSet('ask', 'yes', 'no')][string]$Firewall = 'ask',
    [switch]$UseNssm,
    [switch]$NoAutostart,
    [switch]$NoStart,
    [switch]$SkipChecks
)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$env:PYTHONIOENCODING = 'utf-8'

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$VenvPy = Join-Path $Here '.venv\Scripts\python.exe'
$Helper = Join-Path $Here 'install_helper.py'
$ShortcutName = 'Amika Bridge.lnk'
$ServiceName = 'AmikaBridge'
$RuleName = 'Amika Bridge'
$MdnsRuleName = 'Amika Bridge mDNS'

function Say([string]$Text) { Write-Host $Text }
function Step([string]$Text) { Write-Host ''; Write-Host "== $Text" }
function Fail([string]$Text, [int]$Code = 1) { Write-Host "PROBLEM  $Text" -ForegroundColor Red; exit $Code }
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-StartupShortcut { Join-Path ([Environment]::GetFolderPath('Startup')) $ShortcutName }
function Get-EnvValue([string]$Name, [string]$Default) {
    $file = Join-Path $Here '.env'
    $value = $null
    if (Test-Path $file) {
        foreach ($line in Get-Content $file) {
            if ($line -match "^\s*$Name\s*=\s*(.*)$") { $value = $Matches[1].Trim().Trim('"').Trim("'") }
        }
    }
    if ([string]::IsNullOrEmpty($value)) { return $Default } else { return $value }
}
function Invoke-Helper([string[]]$HelperArgs) {
    # Its lines go straight to the console, so the function's only output is the exit code.
    & $VenvPy $Helper @HelperArgs | Out-Host
    return $LASTEXITCODE
}
function Test-PythonOk([string]$Exe, [string[]]$Pre) {
    try {
        & $Exe @Pre -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}
function Find-Python {
    # The py launcher first (python.org installs it), then python on PATH (not the Microsoft Store stub: it fails the test).
    $candidates = @()
    if ($env:AMIKA_PYTHON) { $candidates += , @($env:AMIKA_PYTHON, @()) }
    if (Get-Command py -ErrorAction SilentlyContinue) {
        foreach ($v in '-3.13', '-3.12', '-3.11', '-3') { $candidates += , @('py', @($v)) }
    }
    foreach ($name in 'python', 'python3') {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { $candidates += , @($cmd.Source, @()) }
    }
    foreach ($c in $candidates) {
        if (Test-PythonOk $c[0] $c[1]) { return , $c }
    }
    return $null
}

# Stops a Bridge this folder started: the start-bridge.bat window (with its whole process tree, so it cannot restart
# python) and whatever python still listens on BRIDGE_PORT.
function Stop-Bridge {
    $bat = Join-Path $Here 'start-bridge.bat'
    Get-CimInstance Win32_Process -Filter "Name = 'cmd.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$bat*" } |
        ForEach-Object { & taskkill.exe /T /F /PID $_.ProcessId 2>$null | Out-Null }
    $port = [int](Get-EnvValue 'BRIDGE_PORT' '8000')
    Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | ForEach-Object {
        $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -like 'python*') { & taskkill.exe /T /F /PID $p.Id 2>$null | Out-Null }
    }
    if (Get-Service $ServiceName -ErrorAction SilentlyContinue) { Stop-Service $ServiceName -ErrorAction SilentlyContinue }
}

function Start-Bridge {
    if (Get-Service $ServiceName -ErrorAction SilentlyContinue) { Start-Service $ServiceName; return }
    Start-Process -FilePath (Join-Path $Here 'start-bridge.bat') -WorkingDirectory $Here -WindowStyle Minimized
}

# ------------------------------------------------------------------ 1. Python
Step 'Python'
if ((Test-Path $VenvPy) -and (Test-PythonOk $VenvPy @())) {
    Say ("ok       .venv already has " + (& $VenvPy -c 'import sys; print(''Python %d.%d.%d'' % sys.version_info[:3])'))
} else {
    $py = Find-Python
    if (-not $py) {
        Fail 'Python 3.11 or newer is needed. Install it from https://www.python.org/downloads/ (tick "Add python.exe to PATH"), then run .\install.ps1 again.'
    }
    if (Test-Path (Join-Path $Here '.venv')) {
        Fail "$Here\.venv exists but is not a working Python 3.11+ venv. Delete the .venv folder and run .\install.ps1 again."
    }
    $pyExe = $py[0]; $pyPre = $py[1]
    & $pyExe @pyPre -m venv (Join-Path $Here '.venv')
    if ($LASTEXITCODE -ne 0) { Fail 'Could not create .venv (see above).' }
    Say ("ok       .venv created with " + (& $VenvPy -c 'import sys; print(''Python %d.%d.%d'' % sys.version_info[:3])'))
}

# ------------------------------------------------------------------ upgrade: backup + pull
if ($Upgrade) {
    Step 'Upgrade: backup, then git pull'
    if ((Test-Path (Join-Path $Here '.env')) -or (Test-Path (Join-Path $Here 'bridge.db'))) {
        & cmd.exe /c "`"$(Join-Path $Here 'backup.bat')`""
        if ($LASTEXITCODE -ne 0) { Fail 'The backup failed, so nothing was updated. Fix the backup (see above) first.' }
    } else {
        Say 'ok       nothing to back up yet (no .env, no bridge.db)'
    }
    & git -C $Here pull --ff-only
    if ($LASTEXITCODE -ne 0) { Fail 'git pull failed (local changes or no network). Nothing else was changed; your backup is above.' }
    Stop-Bridge
}

# ------------------------------------------------------------------ 2. requirements
Step 'Requirements'
$stampOk = $false
if (-not $Upgrade) { $stampOk = ((Invoke-Helper @('stamp', $Here, 'check')) -eq 0) }
if ($stampOk) {
    Say 'ok       requirements.txt already installed in .venv'
} else {
    & $VenvPy -m pip install --disable-pip-version-check -q -r (Join-Path $Here 'requirements.txt')
    if ($LASTEXITCODE -ne 0) { Fail 'pip could not install requirements.txt (network? see the lines above). Run .\install.ps1 again when fixed.' }
    Invoke-Helper @('stamp', $Here, 'write') | Out-Null
    Say 'ok       requirements.txt installed'
}

# ------------------------------------------------------------------ 3. .env
Step '.env'
if ((Invoke-Helper @('env', $Here)) -ne 0) { Fail 'Could not write .env (see above).' }

# ------------------------------------------------------------------ 4. port
Step 'Port'
if ((Invoke-Helper @('port', $Here)) -ne 0) { exit 2 }

# ------------------------------------------------------------------ 5. autostart
Step 'Start at login'
$nssm = Get-Command nssm -ErrorAction SilentlyContinue
if ($NoAutostart) {
    Say 'skipped  (-NoAutostart)'
} elseif ($UseNssm) {
    if (-not $nssm) { Fail 'NSSM is not installed (nssm.cc). Install it first, or run without -UseNssm for the Startup-folder shortcut.' }
    if (-not (Test-Admin)) { Fail 'A Windows service needs an Administrator prompt: right-click PowerShell > Run as administrator, then run .\install.ps1 -UseNssm again.' }
    if (Get-Service $ServiceName -ErrorAction SilentlyContinue) {
        Say "ok       service $ServiceName already installed"
    } else {
        $logDir = Join-Path $Here 'logs'
        New-Item -ItemType Directory -Force -Path $logDir | Out-Null
        & nssm install $ServiceName $VenvPy main.py | Out-Null
        & nssm set $ServiceName AppDirectory $Here | Out-Null
        & nssm set $ServiceName AppExit Default Restart | Out-Null
        & nssm set $ServiceName AppExit 2 Exit | Out-Null
        & nssm set $ServiceName AppRestartDelay 5000 | Out-Null
        & nssm set $ServiceName AppStdout (Join-Path $logDir 'service.log') | Out-Null
        & nssm set $ServiceName AppStderr (Join-Path $logDir 'service.log') | Out-Null
        & nssm set $ServiceName Start SERVICE_AUTO_START | Out-Null
        Say "ok       service $ServiceName installed (starts at boot, restarted after a crash)"
        Say '         It runs as LocalSystem: set BRIDGE_LOG_DIR in .env to find bridge.log (README.md, "Start at login").'
    }
} else {
    $lnk = Get-StartupShortcut
    $target = Join-Path $Here 'start-bridge.bat'
    $shell = New-Object -ComObject WScript.Shell
    $same = $false
    if (Test-Path $lnk) { $same = ($shell.CreateShortcut($lnk).TargetPath -eq $target) }
    if ($same) {
        Say "ok       Startup shortcut already in place: $lnk"
    } else {
        $s = $shell.CreateShortcut($lnk)
        $s.TargetPath = $target
        $s.WorkingDirectory = $Here
        $s.WindowStyle = 7  # minimized
        $s.Description = 'Starts the Amika Bridge at login'
        $s.Save()
        Say "ok       Startup shortcut written: $lnk"
    }
    if ($nssm) { Say '         NSSM is installed: .\install.ps1 -UseNssm (as Administrator) runs the Bridge as a service instead.' }
}

# ------------------------------------------------------------------ 6. start
if (-not $NoStart) {
    Step 'Start'
    if ((Invoke-Helper @('wait', $Here, '0')) -eq 0) {
        Say 'ok       the Bridge is already running'
    } else {
        Start-Bridge
        Say 'ok       Bridge started (a minimized "Amika Bridge" window)'
    }
    $wait = if ($env:AMIKA_INSTALL_WAIT) { $env:AMIKA_INSTALL_WAIT } else { '90' }  # first start compiles numpy/scipy
    if ((Invoke-Helper @('wait', $Here, $wait)) -ne 0) {
        # The window may already be gone: show the end of bridge.log here.
        $logDir = Get-EnvValue 'BRIDGE_LOG_DIR' (Join-Path $env:APPDATA 'AmikaBridge\logs')
        $log = Join-Path $logDir 'bridge.log'
        if (Test-Path $log) { Say "Last lines of ${log}:"; Get-Content $log -Tail 15 | ForEach-Object { Say "  $_" } }
        Fail 'The Bridge did not answer on /health. Open the "Amika Bridge" window (or bridge.log in %APPDATA%\AmikaBridge\logs) for why; docs\INSTALL.md, "When something fails".'
    }
    Say 'ok       /health answers'
}

# ------------------------------------------------------------------ 7. checks
Step 'OpenAmika and Ollama on this PC'
$checkArgs = @('checks', $Here)
if ($SkipChecks) { $checkArgs += '--skip-checks' }
Invoke-Helper $checkArgs | Out-Null

# ------------------------------------------------------------------ 8. firewall (consent, Private only)
Step 'Firewall (Private networks only)'
$port = Get-EnvValue 'BRIDGE_PORT' '8000'
$existing = Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue
$addCmd = "New-NetFirewallRule -DisplayName '$RuleName' -Direction Inbound -Action Allow -Protocol TCP -LocalPort $port -Profile Private"
$mdnsCmd = "New-NetFirewallRule -DisplayName '$MdnsRuleName' -Direction Inbound -Action Allow -Protocol UDP -LocalPort 5353 -Profile Private"
if ($existing) {
    Say "ok       rule '$RuleName' already exists"
} else {
    $answer = $Firewall
    if ($answer -eq 'ask') {
        if ($Yes) { $answer = 'no' }
        else {
            $reply = Read-Host "Allow the Bridge (TCP $port, and Bonjour UDP 5353) on Private networks only? Never Public. [y/N]"
            $answer = if ($reply -match '^(y|yes)$') { 'yes' } else { 'no' }
        }
    }
    if ($answer -eq 'yes') {
        if (Test-Admin) {
            Invoke-Expression $addCmd | Out-Null
            Invoke-Expression $mdnsCmd | Out-Null
            Say "ok       firewall rules '$RuleName' and '$MdnsRuleName' added (Private profile only)"
        } else {
            Say 'not set  adding a firewall rule needs an Administrator prompt. Run these there:'
            Say "         $addCmd"
            Say "         $mdnsCmd"
        }
    } else {
        Say 'not set  firewall left alone. If the iPhone cannot reach the Bridge, run in an Administrator prompt:'
        Say "         $addCmd"
        Say '         and make sure your home Wi-Fi is a Private network in Windows.'
    }
}
Say 'Never forward this port on your router. Away from home, use Tailscale.'

# ------------------------------------------------------------------ 9. pairing, how to stop
if (-not $NoStart) {
    Step 'Pair the iPhone'
    Invoke-Helper @('pair', $Here) | Out-Null
}

Step 'Stop or remove'
Say 'Stop:    close the minimized "Amika Bridge" window (or: .\uninstall.ps1, which also removes the autostart)'
Say 'Remove:  .\uninstall.ps1   (keeps .env and bridge.db; .\uninstall.ps1 -Purge deletes them too)'
Say 'Update:  .\install.ps1 -Upgrade'
Say ''
Say 'Done.'
exit 0
