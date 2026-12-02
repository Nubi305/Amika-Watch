@echo off
rem Amika Studio (docs/STUDIO.md) on Windows: the studio venv when it exists, else the Bridge venv.
set HERE=%~dp0
pushd "%HERE%"
if exist "studio\.venv-motion\Scripts\python.exe" (
  "studio\.venv-motion\Scripts\python.exe" -m studio %*
) else (
  ".venv\Scripts\python.exe" -m studio %*
)
set RC=%ERRORLEVEL%
popd
exit /b %RC%
