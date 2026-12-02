@echo off
rem Amika Bridge backup for Windows (spec 16.14, 21.2). Run it weekly and before every Bridge update.
rem
rem   backup.bat [DEST]
rem
rem Writes DEST\<yyyyMMdd-HHmmss>\ with a copy of .env and of bridge.db (taken with SQLite's online backup, so it is
rem consistent even while the Bridge runs). DEST: the argument, else BACKUP_DIR in .env, else %USERPROFILE%\AmikaBackups.
rem The Bridge warns in its log when the newest backup there is older than 7 days.
rem
rem The backup holds the API key and recent message snippets, so the new folder is limited to your Windows user
rem (icacls, spec 20.1 threat 6). Settings -> Delete All deletes these backup folders too (D-29: "This deletes
rem everything Amika keeps, including backups. It cannot be undone."): only the stamped folders this makes.
rem
rem Options (set before running):
rem   set KEEP=8                  keep the newest 8 backup folders, remove older ones. 0 = keep all.
rem   set OPENAMIKA_DIR=C:\OpenAmika   also copy OpenAmika's memory (memory_f, brain\memories). Stop OpenAmika first.
rem
rem Written for Windows 10/11; not run here (the build machine is Linux): not measured.
setlocal EnableExtensions
set "HERE=%~dp0"
set "ENV_FILE=%HERE%.env"

set "DEST_ROOT=%~1"
if "%DEST_ROOT%"=="" if defined BACKUP_DIR set "DEST_ROOT=%BACKUP_DIR%"
if "%DEST_ROOT%"=="" if exist "%ENV_FILE%" for /f "usebackq eol=# tokens=1,* delims==" %%a in ("%ENV_FILE%") do if /i "%%a"=="BACKUP_DIR" set "DEST_ROOT=%%~b"
if "%DEST_ROOT%"=="" set "DEST_ROOT=%USERPROFILE%\AmikaBackups"

set "DB=%BRIDGE_DB_PATH%"
if "%DB%"=="" if exist "%ENV_FILE%" for /f "usebackq eol=# tokens=1,* delims==" %%a in ("%ENV_FILE%") do if /i "%%a"=="BRIDGE_DB_PATH" set "DB=%%~b"
if "%DB%"=="" set "DB=%HERE%bridge.db"
if not defined KEEP set "KEEP=8"

rem No path is echoed inside a ( ... ) block: a ")" in it (C:\Program Files (x86)\...) would end the block early.
if exist "%ENV_FILE%" goto have_input
if exist "%DB%" goto have_input
echo Nothing to back up: no .env and no bridge.db in "%HERE%" 1>&2
exit /b 1
:have_input

set "PY=%HERE%.venv\Scripts\python.exe"
if not exist "%PY%" set "PY=python"

rem A timestamp that does not depend on the regional date format.
for /f %%t in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "STAMP=%%t"
set "DEST=%DEST_ROOT%\%STAMP%"
if exist "%DEST%" set "DEST=%DEST%-1"
mkdir "%DEST%" || exit /b 1
rem Only this Windows user may open the folder (and the files copied into it inherit that).
icacls "%DEST%" /inheritance:r /grant:r "%USERNAME%:(OI)(CI)F" >nul || echo Warning: could not limit access to %DEST%

set "COPIED="
if exist "%ENV_FILE%" (
    copy /y "%ENV_FILE%" "%DEST%\.env" >nul && set "COPIED=%COPIED% .env"
)
if exist "%DB%" (
    "%PY%" -c "import sqlite3, sys; src, dst = sqlite3.connect(sys.argv[1]), sqlite3.connect(sys.argv[2]); src.backup(dst); dst.close(); src.close()" "%DB%" "%DEST%\bridge.db" && set "COPIED=%COPIED% bridge.db"
)
if defined OPENAMIKA_DIR (
    if exist "%OPENAMIKA_DIR%\memory_f" robocopy "%OPENAMIKA_DIR%\memory_f" "%DEST%\openamika\memory_f" /E /NFL /NDL /NJH /NJS >nul
    if exist "%OPENAMIKA_DIR%\brain\memories" robocopy "%OPENAMIKA_DIR%\brain\memories" "%DEST%\openamika\brain\memories" /E /NFL /NDL /NJH /NJS >nul
    set "COPIED=%COPIED% openamika"
)
echo Backed up to %DEST%:%COPIED%

if "%KEEP%"=="0" goto :eof
for /f "skip=%KEEP% delims=" %%d in ('dir /b /ad /o-n "%DEST_ROOT%" ^| findstr /r "^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]"') do (
    rmdir /s /q "%DEST_ROOT%\%%d"
    echo Removed old backup %%d ^(KEEP=%KEEP%^)
)
endlocal
