@echo off
title PrediVit Launcher
cd /d "%~dp0app"

set "FLUTTER_CMD=flutter"
if exist "C:\src\flutter\bin\flutter.bat" set "FLUTTER_CMD=C:\src\flutter\bin\flutter.bat"

echo ============================================
echo   PrediVit - Starting Application
echo   Local Database (Sembast/IndexedDB) is built-in.
echo   App URL: http://127.0.0.1:5050
echo   ESP32 AP: http://192.168.4.1/telemetry
echo   ESP32 Router: http://192.168.1.200/telemetry
echo ============================================

REM Free port 5050 if an earlier PrediVit instance is still running
for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":5050 " ^| findstr "LISTENING"') do (
    taskkill /F /PID %%a >nul 2>&1
)

if /i "%~1"=="mock" (
    echo Starting Mock ESP32 server on http://127.0.0.1:8090/telemetry ...
    start "PrediVit Mock ESP32" cmd /k "cd /d "%~dp0app" && python tools\mock_esp32.py"
)

call "%FLUTTER_CMD%" run -d chrome --web-hostname=127.0.0.1 --web-port=5050
pause
