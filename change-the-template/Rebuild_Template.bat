@echo off
setlocal
title Rocket Team ED template: rebuild

if not exist "%~dp0rebuild_template.ps1" goto incomplete
if not exist "%~dp0layout.psd1" goto incomplete
if not exist "%~dp0..\scripts\solidworks.ps1" goto incomplete

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0rebuild_template.ps1" %*
set "result=%errorlevel%"
echo.
pause
exit /b %result%

:incomplete
echo.
echo   Some files are missing. Run this from the change-the-template folder inside the
echo   complete, extracted Rocket Team ED template folder.
echo.
pause
exit /b 1
