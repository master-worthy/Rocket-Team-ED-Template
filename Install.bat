@echo off
setlocal
title Rocket Team ED template

if not exist "%~dp0scripts\install.ps1" goto incomplete
if not exist "%~dp0scripts\solidworks.ps1" goto incomplete

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" %*
set "result=%errorlevel%"
echo.
pause
exit /b %result%

:incomplete
echo.
echo   Some files are missing, so nothing was installed.
echo.
echo   If you opened this from inside the ZIP: close this window, right-click the ZIP,
echo   choose "Extract All", then run Install.bat from the extracted folder.
echo.
pause
exit /b 1
