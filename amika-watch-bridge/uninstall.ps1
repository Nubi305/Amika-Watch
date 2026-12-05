<#
.SYNOPSIS
  Removes what install.ps1 set up on Windows: stops the Bridge, removes the Startup shortcut (or the WinSW service,
  or an older NSSM one) and the firewall rules.

.DESCRIPTION
  .\uninstall.ps1          keeps .env (your key), bridge.db (settings, chat history, mail tokens) and .venv
  .\uninstall.ps1 -Purge   also deletes .env, bridge.db (and its -wal/-shm files), .venv, .tools and logs\

  The service and the firewall rules need an Administrator prompt to remove; without one it prints the commands.
  Backups in BACKUP_DIR (%USERPROFILE%\AmikaBackups by default) are never touched.
#>
[CmdletBinding()]
param([switch]$Purge)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$ShortcutName = 'Amika Bridge.lnk'
$ServiceName = 'AmikaBridge'
$RuleNames = @('Amika Bridge', 'Amika Bridge mDNS')
$ServiceExe = Join-Path $Here '.tools\AmikaBridgeService.exe'

function Say([string]$Text) { Write-Host $Text }
# taskkill /T fails on a process of the tree that is already exiting ("could not be terminated"). Windows PowerShell
# 5.1 turns a native command's stderr into an error, which 'Stop' makes fatal (install-windows, CI run 47505213291,
# F-build-76): a kill that finds the process gone is not the script's failure, so it is caught and LASTEXITCODE reset.
function Stop-ProcessTree([int]$Id) {
    $ErrorActionPreference = 'Continue'
    try { & taskkill.exe /T /F /PID $Id 2>$null | Out-Null } catch { Write-Verbose "taskkill $Id failed: $_" }
    $global:LASTEXITCODE = 0
}
function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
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
$admin = Test-Admin

# Startup shortcut
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) $ShortcutName
if (Test-Path $lnk) { Remove-Item -Force $lnk; Say "removed  Startup shortcut $lnk" } else { Say 'ok       no Startup shortcut' }

# The service: WinSW (install.ps1 -Service), or NSSM from an older install
$svc = Get-CimInstance Win32_Service -Filter "Name = '$ServiceName'" -ErrorAction SilentlyContinue
if ($svc) {
    $winsw = ($svc.PathName -like '*AmikaBridgeService.exe*') -and (Test-Path $ServiceExe)
    if (-not $admin) {
        Say "not done service ${ServiceName}: run .\uninstall.ps1 again in an Administrator prompt"
    } elseif ($winsw) {
        & $ServiceExe stop | Out-Null
        & $ServiceExe uninstall | Out-Null
        Say "removed  service $ServiceName"
    } elseif (Get-Command nssm -ErrorAction SilentlyContinue) {
        & nssm stop $ServiceName | Out-Null
        & nssm remove $ServiceName confirm | Out-Null
        Say "removed  service $ServiceName (NSSM)"
    } else {
        Stop-Service $ServiceName -ErrorAction SilentlyContinue
        & sc.exe delete $ServiceName | Out-Null
        Say "removed  service $ServiceName (sc.exe delete)"
    }
}

# Running Bridge: the start-bridge.bat window with its process tree, then whatever python listens on BRIDGE_PORT.
$bat = Join-Path $Here 'start-bridge.bat'
$stopped = $false
Get-CimInstance Win32_Process -Filter "Name = 'cmd.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -and $_.CommandLine -like "*$bat*" } |
    ForEach-Object { Stop-ProcessTree $_.ProcessId; $stopped = $true }
$port = [int](Get-EnvValue 'BRIDGE_PORT' '8000')
Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | ForEach-Object {
    $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -like 'python*') { Stop-ProcessTree $p.Id; $stopped = $true }
}
if ($stopped) { Say 'stopped  the Bridge' }

# Firewall rules
foreach ($rule in $RuleNames) {
    if (Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue) {
        if ($admin) { Remove-NetFirewallRule -DisplayName $rule; Say "removed  firewall rule '$rule'" }
        else { Say "not done firewall rule '$rule': in an Administrator prompt run  Remove-NetFirewallRule -DisplayName '$rule'" }
    }
}

# tailscale serve --bg keeps forwarding https://<pc>.ts.net to this port after the Bridge is gone. Turning it off is
# printed, not done: the same serve setting may be used for something else on this PC.
$tsUrl = Get-EnvValue 'TAILSCALE_URL' ''
if ($tsUrl) {
    Say "note     Tailscale still forwards $tsUrl to port $port. Turn it off: tailscale serve --https=443 off"
}

if ($Purge) {
    foreach ($item in '.env', 'bridge.db', 'bridge.db-wal', 'bridge.db-shm') {
        $path = Join-Path $Here $item
        if (Test-Path $path) { Remove-Item -Force $path; Say "deleted  $item" }
    }
    foreach ($dir in '.venv', '.tools', 'logs') {
        $path = Join-Path $Here $dir
        if (Test-Path $path) { Remove-Item -Recurse -Force $path; Say "deleted  $dir\" }
    }
    Say 'Backups in BACKUP_DIR (default %USERPROFILE%\AmikaBackups) are kept: they hold your old key and snippets.'
    Say "uv's Python and download cache stay (shared with other uv projects): to remove them, uv python dir and uv cache dir show where."
} else {
    Say 'kept     .env and bridge.db (.\uninstall.ps1 -Purge deletes them)'
}
Say 'Done. To install again: .\install.ps1'
exit 0
