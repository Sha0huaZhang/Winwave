@echo off
rem Thin entry so install.ps1 can be launched by double-click / from cmd and
rem bypasses the PowerShell execution policy. All logic lives in install.ps1.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
exit /b %ERRORLEVEL%
