@echo off
:: ====================================================
:: WinRTP - GUI & Arabic Edition launcher
:: Created By Eng / Khaled Shahien
:: ====================================================
title WinRTP GUI - Created By Eng / Khaled Shahien

net session >nul 2>&1
if %errorLevel% neq 0 (
    echo Requesting Administrator Access...
    powershell -NoProfile -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

if not exist "%~dp0WinRTP-GUI.ps1" (
    echo [X] WinRTP-GUI.ps1 was not found next to this file.
    pause
    exit /b 1
)

start "" powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0WinRTP-GUI.ps1"
exit /b
