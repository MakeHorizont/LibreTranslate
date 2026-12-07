@echo off
setlocal
cd /d "%~dp0"

if not exist "%~dp0.venv\Scripts\python.exe" (
    echo [ERROR] Virtual environment .venv not found.
    pause
    exit /b 1
)

if /I "%~1"=="--console" (
    echo Starting LibreTranslate in console mode...
    "%~dp0.venv\Scripts\python.exe" -u "%~dp0tray\run_server.py" --host 127.0.0.1 --port 5000 --load-only en,ru
    if errorlevel 1 pause
    exit /b %errorlevel%
)

wscript.exe "%~dp0start_tray.vbs"
if errorlevel 1 (
    echo [ERROR] Failed to launch LibreTranslate Tray.
    pause
    exit /b 1
)
exit /b 0