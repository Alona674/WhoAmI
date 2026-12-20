@echo off
setlocal
cd /d "%~dp0" || exit /b 1
if not exist ".venv\Scripts\python.exe" (
    call start-windows.cmd
    exit /b
)
".venv\Scripts\python.exe" server.py
if errorlevel 1 pause
