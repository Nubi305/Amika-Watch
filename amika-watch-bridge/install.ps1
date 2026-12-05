<#
.SYNOPSIS
  Amika Bridge installer for Windows 10/11. docs/INSTALL.md walks through it.

.DESCRIPTION
  .\install.ps1                 install, or check an existing install (a second run changes nothing)
  .\install.ps1 -Upgrade        backup first (backup.bat), git pull, uv sync --locked, restart
  .\install.ps1 -Yes            no questions (CI); the firewall is then left alone unless -Firewall yes
  .\install.ps1 -Firewall yes   add the inbound rule for Private networks only (needs an Administrator prompt)
  .\install.ps1 -Service        run the Bridge as a Windows service (WinSW 2.14.2, pinned and SHA-256 checked) under
                                your own Windows account, not LocalSystem: it asks for your Windows password once
                                (Administrator prompt). Default: a shortcut to start-bridge.bat in the Startup folder.
  .\install.ps1 -Tailscale      away from home (optional): tailscale serve over HTTPS + TAILSCALE_URL in .env.
                                It never installs Tailscale; without -Tailscale it only says whether it is there.
  .\install.ps1 -NoAutostart -NoStart -SkipChecks

  It downloads uv (one pinned release, SHA-256 checked, into .tools\), lets uv install Python and build .venv exactly
  as uv.lock says (every package hash-checked), writes .env from .env.example with a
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
    [switch]$Service,
    [string]$ServiceUser = "$env:USERDOMAIN\$env:USERNAME",
    [switch]$NoAutostart,
    [switch]$NoStart,
    [switch]$SkipChecks,
    [switch]$Tailscale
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
$Tools = Join-Path $Here '.tools'
$ServiceExe = Join-Path $Tools 'AmikaBridgeService.exe'
$ServiceXml = Join-Path $Tools 'AmikaBridgeService.xml'

# uv (docs/REUSE.md section 1 item 9) and WinSW: one pinned release each, SHA-256 checked before use. No "irm | iex".
$UvVersion = '0.13.10'
$UvAssets = @{
    'AMD64' = @('uv-x86_64-pc-windows-msvc.zip', '297b3881fe1adfb922becc2c1613202abb41dc83ea5ff43d472aa087ca1f8683')
    'ARM64' = @('uv-aarch64-pc-windows-msvc.zip', 'f223bcd3fa010174ffeeb885cc1d5334bb81388640c65baa5b8b42b47017337e')
}
$WinSwUrl = 'https://github.com/winsw/winsw/releases/download/v2.14.2/WinSW.NET462.exe'
$WinSwSha256 = '362b15af2f8914e56f79b47f464b3ed3b51e11c7aba13a3d33cb536e7e0cdb69'

function Say([string]$Text) { Write-Host $Text }
# taskkill /T fails on a process of the tree that is already exiting ("could not be terminated"). Windows PowerShell
# 5.1 turns a native command's stderr into an error, which 'Stop' makes fatal (install-windows, CI run 47505213291,
# F-build-76): a kill that finds the process gone is not the script's failure, so it is caught and LASTEXITCODE reset.
function Stop-ProcessTree([int]$Id) {
    $ErrorActionPreference = 'Continue'
    try { & taskkill.exe /T /F /PID $Id 2>$null | Out-Null } catch { Write-Verbose "taskkill $Id failed: $_" }
    $global:LASTEXITCODE = 0
}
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
function Get-Pinned([string]$Url, [string]$Sha256, [string]$OutFile, [string]$What) {
    # Downloads to a temp file, checks the SHA-256, and only then moves it into place.
    $tmp = "$OutFile.download"
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $Url -OutFile $tmp -UseBasicParsing
    } catch {
        Remove-Item -Force $tmp -ErrorAction SilentlyContinue
        Fail "Could not download $What from github.com (network?). Run .\install.ps1 again when online."
    }
    $got = (Get-FileHash -Algorithm SHA256 $tmp).Hash.ToLowerInvariant()
    if ($got -ne $Sha256) {
        Remove-Item -Force $tmp
        Fail "The downloaded $What does not match its pinned SHA-256 (got $got). Nothing was installed. Try again later; if it repeats, report it."
    }
    Move-Item -Force $tmp $OutFile
}
function Get-Uv {
    if ($env:AMIKA_UV) { return $env:AMIKA_UV }  # tests and CI may bring their own
    $dir = Join-Path $Tools "uv-$UvVersion"
    $exe = Join-Path $dir 'uv.exe'
    if (Test-Path $exe) { Say "ok       uv $UvVersion already in .tools\"; return $exe }
    $arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    if (-not $UvAssets.ContainsKey($arch)) { Fail "No uv build for this system (Windows $arch). Install uv $UvVersion yourself and set AMIKA_UV to its uv.exe." }
    $asset = $UvAssets[$arch]
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $zip = Join-Path $dir $asset[0]
    Get-Pinned "https://github.com/astral-sh/uv/releases/download/$UvVersion/$($asset[0])" $asset[1] $zip 'uv'
    Expand-Archive -Force -Path $zip -DestinationPath $dir
    Remove-Item -Force $zip
    $found = Get-ChildItem -Recurse -Path $dir -Filter 'uv.exe' | Select-Object -First 1
    if (-not $found) { Fail 'The uv archive had no uv.exe in it.' }
    if ($found.FullName -ne $exe) { Move-Item -Force $found.FullName $exe }
    Say "ok       uv $UvVersion downloaded to .tools\ (SHA-256 checked)"
    return $exe
}
function Get-PythonVersion { & $VenvPy -c 'import sys; print(''Python %d.%d.%d'' % sys.version_info[:3])' }

# The WinSW service definition. With -Account it holds the account and password for `install` only (always: without
# <serviceaccount> WinSW installs as LocalSystem); it is rewritten without them right after, so the password never
# stays on disk (Windows keeps it, as for any service).
function Write-ServiceXml([string]$Account = '', [string]$Password = '') {
    $x = { param($v) [Security.SecurityElement]::Escape($v) }
    $lines = @(
        '<service>',
        "  <id>$ServiceName</id>",
        '  <name>Amika Bridge</name>',
        '  <description>Amika Watch Bridge (amika-watch-bridge, docs/INSTALL.md)</description>',
        "  <executable>$(& $x $VenvPy)</executable>",
        '  <arguments>main.py</arguments>',
        "  <workingdirectory>$(& $x $Here)</workingdirectory>",
        '  <startmode>Automatic</startmode>',
        '  <delayedAutoStart>true</delayedAutoStart>',
        '  <onfailure action="restart" delay="10 sec"/>',
        '  <onfailure action="restart" delay="30 sec"/>',
        '  <onfailure action="restart" delay="60 sec"/>',
        '  <resetfailure>1 hour</resetfailure>',
        "  <logpath>$(& $x (Join-Path $Here 'logs'))</logpath>",
        '  <log mode="roll-by-size"><sizeThreshold>10240</sizeThreshold><keepFiles>3</keepFiles></log>',
        '  <env name="PYTHONIOENCODING" value="utf-8"/>',
        "  <env name=`"APPDATA`" value=`"$(& $x $env:APPDATA)`"/>"
    )
    if ($Account) {
        if (-not $Password) { Fail 'No password for the service account, so no service was installed.' }
        $parts = $Account -split '\\', 2
        $domain = if ($parts.Count -eq 2) { $parts[0] } else { '.' }
        $user = $parts[-1]
        $lines += @(
            '  <serviceaccount>',
            "    <domain>$(& $x $domain)</domain>",
            "    <user>$(& $x $user)</user>",
            "    <password>$(& $x $Password)</password>",
            '    <allowservicelogon>true</allowservicelogon>',
            '  </serviceaccount>'
        )
    }
    $lines += '</service>'
    [IO.File]::WriteAllLines($ServiceXml, $lines)
}

# Stops a Bridge this folder started: the start-bridge.bat window (with its whole process tree, so it cannot restart
# python) and whatever python still listens on BRIDGE_PORT.
function Stop-Bridge {
    $bat = Join-Path $Here 'start-bridge.bat'
    Get-CimInstance Win32_Process -Filter "Name = 'cmd.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$bat*" } |
        ForEach-Object { Stop-ProcessTree $_.ProcessId }
    $port = [int](Get-EnvValue 'BRIDGE_PORT' '8000')
    Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | ForEach-Object {
        $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -like 'python*') { Stop-ProcessTree $p.Id }
    }
    if (Get-Service $ServiceName -ErrorAction SilentlyContinue) { Stop-Service $ServiceName -ErrorAction SilentlyContinue }
}

# A service account is fine only when it is the user's own account: never LocalSystem, LocalService or NetworkService
# (the Bridge reads untrusted mail, web and camera text). Accounts compare without ".\" or "PCNAME\".
function Get-AccountKey([string]$Account) {
    $a = "$Account".Trim().ToLowerInvariant()
    foreach ($prefix in @('.\', "$($env:COMPUTERNAME)\".ToLowerInvariant())) {
        if ($a.StartsWith($prefix)) { return $a.Substring($prefix.Length) }
    }
    return $a
}
function Test-BuiltinAccount([string]$Account) {
    $a = "$Account".Trim().ToLowerInvariant()
    return (-not $a) -or ($a -eq 'localsystem') -or $a.StartsWith('nt authority\') -or $a.StartsWith('nt service\')
}

function Start-Bridge {
    if (Get-Service $ServiceName -ErrorAction SilentlyContinue) { Start-Service $ServiceName; return }
    Start-Process -FilePath (Join-Path $Here 'start-bridge.bat') -WorkingDirectory $Here -WindowStyle Minimized
}

# ------------------------------------------------------------------ 1. upgrade: backup + pull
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
    Stop-Bridge  # Windows locks files in .venv while python runs
}

# ------------------------------------------------------------------ 2. uv, Python and packages
Step 'uv'
$Uv = Get-Uv
Step 'Python and packages (uv sync --locked)'
# only-managed: uv's own Python (the version in .python-version), never whatever python is on this PC.
$env:UV_PYTHON_PREFERENCE = 'only-managed'
# A .venv made by an older installer (python -m venv) is deleted and rebuilt by uv; Windows locks its files while that
# Bridge runs, so stop it first. uv writes a "uv = ..." line in the pyvenv.cfg it makes.
$cfg = Join-Path $Here '.venv\pyvenv.cfg'
if ((Test-Path $cfg) -and -not (Select-String -Quiet -Path $cfg -Pattern '^uv\s*=')) {
    Say '         .venv was not made by uv: stopping the Bridge so uv can rebuild it'
    Stop-Bridge
}
Push-Location $Here
try { & $Uv sync --locked --no-dev --quiet; $code = $LASTEXITCODE } finally { Pop-Location }
if ($code -ne 0) { Fail 'uv sync failed (network, or uv.lock does not match pyproject.toml: see the lines above). Run .\install.ps1 again when fixed.' }
if (-not (Test-Path $VenvPy)) { Fail 'uv sync finished but there is no .venv\Scripts\python.exe. Delete the .venv folder and run .\install.ps1 again.' }
Say ("ok       .venv matches uv.lock (" + (Get-PythonVersion) + ")")

# ------------------------------------------------------------------ 3. .env
Step '.env'
if ((Invoke-Helper @('env', $Here)) -ne 0) { Fail 'Could not write .env (see above).' }

# ------------------------------------------------------------------ 4. port
Step 'Port'
if ((Invoke-Helper @('port', $Here)) -ne 0) { exit 2 }

# ------------------------------------------------------------------ 4b. Tailscale (optional, D-34; never installed by us)
Step 'Tailscale (optional: Amika away from home)'
$envBefore = (Get-FileHash (Join-Path $Here '.env')).Hash
if ($Tailscale) {
    if ((Invoke-Helper @('tailscale', $Here, '--setup')) -ne 0) {
        Fail 'Tailscale was not set up (see above). The Bridge still works at home; run .\install.ps1 -Tailscale again when fixed.'
    }
} else {
    Invoke-Helper @('tailscale', $Here) | Out-Null
}
$envChanged = ((Get-FileHash (Join-Path $Here '.env')).Hash -ne $envBefore)
$serviceNew = $false  # set when this run installs the service

# ------------------------------------------------------------------ 5. autostart
Step 'Start at login'
if ($NoAutostart) {
    Say 'skipped  (-NoAutostart)'
} elseif ($Service) {
    if (-not (Test-Admin)) { Fail 'A Windows service needs an Administrator prompt: right-click PowerShell > Run as administrator, then run .\install.ps1 -Service again.' }
    $existing = Get-CimInstance Win32_Service -Filter "Name = '$ServiceName'" -ErrorAction SilentlyContinue
    if ($existing -and ($existing.PathName -notlike "*AmikaBridgeService.exe*")) {
        Fail "An older $ServiceName service (NSSM) is installed. Run .\uninstall.ps1 in this Administrator prompt first, then .\install.ps1 -Service."
    }
    if ($existing) {
        $who = $existing.StartName
        if (Test-BuiltinAccount $who) {
            Fail "The $ServiceName service runs as $who, a Windows system account. Run .\uninstall.ps1 in this Administrator prompt, then .\install.ps1 -Service again."
        }
        if ((Get-AccountKey $who) -ne (Get-AccountKey $ServiceUser)) {
            Fail "The $ServiceName service runs as $who, not $ServiceUser. Pass -ServiceUser $who, or run .\uninstall.ps1 and then .\install.ps1 -Service again."
        }
        Say "ok       service $ServiceName already installed (runs as $($existing.StartName))"
    } else {
        New-Item -ItemType Directory -Force -Path $Tools, (Join-Path $Here 'logs') | Out-Null
        if (-not (Test-Path $ServiceExe)) {
            Get-Pinned $WinSwUrl $WinSwSha256 $ServiceExe 'WinSW'
            Say 'ok       WinSW 2.14.2 downloaded to .tools\ (SHA-256 checked)'
        }
        # Your own account, so the service reads the same .env, uv's Python and %APPDATA% as you do.
        $password = $env:AMIKA_SERVICE_PASSWORD
        if (-not $password) {
            if ($Yes) { Fail 'The service runs as your Windows account and needs its password: run without -Yes to be asked, or set AMIKA_SERVICE_PASSWORD.' }
            $cred = Get-Credential -UserName $ServiceUser -Message 'Your Windows password, so the Amika Bridge service can run as you (Windows stores it; Amika does not).'
            if (-not $cred) { Fail 'No password given, so no service was installed. The Startup shortcut (run without -Service) needs none.' }
            $ServiceUser = $cred.UserName
            $password = $cred.GetNetworkCredential().Password
        }
        if (-not $password) {
            Fail 'The password was empty. Windows cannot run a service as an account without a password (it would fall back to the system account, which Amika refuses). Give your account a password, or use the Startup shortcut: .\install.ps1 without -Service.'
        }
        if (Test-BuiltinAccount $ServiceUser) { Fail "-ServiceUser $ServiceUser is a Windows system account. Use your own account." }
        Write-ServiceXml $ServiceUser $password
        try {
            & $ServiceExe install | Out-Host
            $code = $LASTEXITCODE
        } finally {
            Write-ServiceXml  # the account and password leave the file at once, success or not
            $password = $null
        }
        if ($code -ne 0) { Fail "WinSW could not install the service (exit $code; wrong password, or the account may not log on as a service). Nothing else was changed." }
        # Check what Windows actually stored, not what was asked for.
        $made = Get-CimInstance Win32_Service -Filter "Name = '$ServiceName'" -ErrorAction SilentlyContinue
        $startName = if ($made) { $made.StartName } else { '' }
        if ((Test-BuiltinAccount $startName) -or ((Get-AccountKey $startName) -ne (Get-AccountKey $ServiceUser))) {
            & $ServiceExe uninstall | Out-Null
            Fail "The service was installed as '$startName', not $ServiceUser, so it was removed again. Nothing else was changed."
        }
        $serviceNew = $true
        Say "ok       service $ServiceName installed as $startName (starts at boot, restarted after a crash or a stall)"
    }
    $lnk = Get-StartupShortcut
    if (Test-Path $lnk) { Remove-Item -Force $lnk; Say "removed  Startup shortcut $lnk (the service starts the Bridge now)" }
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
    Say '         Or, to start before login and restart by itself: .\install.ps1 -Service (as Administrator).'
}

# ------------------------------------------------------------------ 6. start
if (-not $NoStart) {
    Step 'Start'
    $running = ((Invoke-Helper @('wait', $Here, '0')) -eq 0)
    if ($running -and ($envChanged -or $serviceNew)) {
        # .env changed (TAILSCALE_URL), or a new service must take over from the Startup shortcut's Bridge
        Stop-Bridge
        $running = $false
    }
    if ($running) {
        Say 'ok       the Bridge is already running'
    } else {
        Start-Bridge
        if (Get-Service $ServiceName -ErrorAction SilentlyContinue) { Say "ok       service $ServiceName started" }
        else { Say 'ok       Bridge started (a minimized "Amika Bridge" window)' }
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
