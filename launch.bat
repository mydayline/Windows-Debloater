@echo off
setlocal EnableExtensions
title Win11DebloatMinimal - Launcher

:: Self-elevate to Administrator
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

set "PS_SCRIPT=%~dp0Win11DebloatPortable.ps1"
if not exist "%PS_SCRIPT%" (
    echo [ERR] Missing Win11DebloatPortable.ps1 next to launch.bat
    pause
    exit /b 1
)

powershell -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "%PS_SCRIPT%"
exit /b %errorLevel%
