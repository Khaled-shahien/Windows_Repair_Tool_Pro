@echo off
:: ====================================================
:: WinRTP - GUI & Arabic Edition launcher
:: Created By Eng / Khaled Shahien
:: ====================================================
title WinRTP GUI - Created By Eng / Khaled Shahien

:: See the first lines of WindowsRepairToolPro.bat
set "ComSpec=%SystemRoot%\System32\cmd.exe"
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
set "NoDefaultCurrentDirectoryInExePath=1"
set "WRTP_SELF=%~f0"
fltmc >nul 2>&1
if %errorLevel% neq 0 (
    echo Requesting Administrator Access...
    powershell -NoProfile -Command "Start-Process -FilePath $env:WRTP_SELF -Verb RunAs"
    exit /b
)

if not exist "%~dp0WinRTP-GUI.ps1" (
    echo [X] WinRTP-GUI.ps1 was not found next to this file.
    pause
    exit /b 1
)

start "" powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0WinRTP-GUI.ps1"
exit /b
