<#
.SYNOPSIS
  Removes what install.ps1 set up on Windows: stops the Bridge, removes the Startup shortcut (or the NSSM service)
  and the firewall rules.

.DESCRIPTION
  .\uninstall.ps1          keeps .env (your key), bridge.db (settings, chat history, mail tokens) and .venv
  .\uninstall.ps1 -Purge   also deletes .env, bridge.db (and its -wal/-shm files), .venv and logs\

  The NSSM service and the firewall rules need an Administrator prompt to remove; without one it prints the commands.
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

function Say([string]$Text) { Write-Host $Text }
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

# NSSM service
if (Get-Service $ServiceName -ErrorAction SilentlyContinue) {
    if ($admin -and (Get-Command nssm -ErrorAction SilentlyContinue)) {
        & nssm stop $ServiceName | Out-Null
        & nssm remove $ServiceName confirm | Out-Null
        Say "removed  service $ServiceName"
    } else {
        Say "not done service ${ServiceName}: in an Administrator prompt run  nssm stop $ServiceName  then  nssm remove $ServiceName confirm"
    }
}

# Running Bridge: the start-bridge.bat window with its process tree, then whatever python listens on BRIDGE_PORT.
$bat = Join-Path $Here 'start-bridge.bat'
$stopped = $false
Get-CimInstance Win32_Process -Filter "Name = 'cmd.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -and $_.CommandLine -like "*$bat*" } |
    ForEach-Object { & taskkill.exe /T /F /PID $_.ProcessId 2>$null | Out-Null; $stopped = $true }
$port = [int](Get-EnvValue 'BRIDGE_PORT' '8000')
Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | ForEach-Object {
    $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -like 'python*') { & taskkill.exe /T /F /PID $p.Id 2>$null | Out-Null; $stopped = $true }
}
if ($stopped) { Say 'stopped  the Bridge' }

# Firewall rules
foreach ($rule in $RuleNames) {
    if (Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue) {
        if ($admin) { Remove-NetFirewallRule -DisplayName $rule; Say "removed  firewall rule '$rule'" }
        else { Say "not done firewall rule '$rule': in an Administrator prompt run  Remove-NetFirewallRule -DisplayName '$rule'" }
    }
}

if ($Purge) {
    foreach ($item in '.env', 'bridge.db', 'bridge.db-wal', 'bridge.db-shm') {
        $path = Join-Path $Here $item
        if (Test-Path $path) { Remove-Item -Force $path; Say "deleted  $item" }
    }
    foreach ($dir in '.venv', 'logs') {
        $path = Join-Path $Here $dir
        if (Test-Path $path) { Remove-Item -Recurse -Force $path; Say "deleted  $dir\" }
    }
    Say 'Backups in BACKUP_DIR (default %USERPROFILE%\AmikaBackups) are kept: they hold your old key and snippets.'
} else {
    Say 'kept     .env and bridge.db (.\uninstall.ps1 -Purge deletes them)'
}
Say 'Done. To install again: .\install.ps1'
exit 0
