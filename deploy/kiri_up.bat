@echo off
setlocal
cd /d "%~dp0"

where kiri >nul 2>nul
if errorlevel 1 (
    echo [ERROR] kiri CLI not found in PATH.
    pause
    exit /b 1
)

echo Starting LibreTranslate container via Kiri...
kiri compose -f "%~dp0compose.kiri.yml" up -d --build
if errorlevel 1 (
    echo [ERROR] Kiri compose failed. Make sure Kiri daemon is running: kiri daemon
    pause
    exit /b 1
)
echo LibreTranslate container is running on http://127.0.0.1:5000
exit /b 0