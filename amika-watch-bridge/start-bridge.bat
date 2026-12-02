@echo off
rem Starts the Amika Bridge when you log in to Windows (spec 17.3, option A).
rem
rem Setup, once: press Win+R, type  shell:startup  and press Enter. Right-drag this file into that folder and pick
rem "Create shortcuts here". (install.ps1 does this. Before login and restarted by Windows: install.ps1 -Service.)
rem
rem It runs main.py, which checks the port first and uses BRIDGE_PORT from .env. If the Bridge crashes it is started
rem again, at most 5 times. A configuration or port problem (exit code 2) is not retried: restarting cannot fix it.
rem Written for Windows 10/11; not run here (the build machine is Linux): not measured.
setlocal EnableExtensions
cd /d "%~dp0"
title Amika Bridge
set "PY=.venv\Scripts\python.exe"
rem No path is echoed inside a ( ... ) block: a ")" in it (C:\Program Files (x86)\...) would end the block early.
if exist "%PY%" goto venv_ok
echo No .venv in "%CD%". Set it up first: see README.md, "Run".
pause
exit /b 1
:venv_ok
set /a TRIES=0

:run
"%PY%" main.py
set "CODE=%ERRORLEVEL%"
if "%CODE%"=="2" (
    echo The Bridge could not start: read the message above, fix .env, then run this again.
    pause
    exit /b 2
)
set /a TRIES+=1
if %TRIES% geq 5 (
    echo The Bridge stopped %TRIES% times. Not restarting again: check bridge.log.
    pause
    exit /b 1
)
echo The Bridge stopped (exit code %CODE%). Restarting in 5 seconds...
timeout /t 5 /nobreak >nul
goto run
