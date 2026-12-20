@echo off
setlocal
set USE_TF=0
cd /d "%~dp0"
if not exist ".venv\Scripts\python.exe" python -m venv --system-site-packages .venv
if errorlevel 1 goto failed
if not exist ".venv\.gdignore" type nul > ".venv\.gdignore"
".venv\Scripts\python.exe" -m pip install -r requirements.txt -r requirements-images.txt
if errorlevel 1 goto failed
".venv\Scripts\python.exe" server.py
if not errorlevel 1 exit /b 0
:failed
pause
exit /b 1
